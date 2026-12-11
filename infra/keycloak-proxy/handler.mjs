import https from 'node:https';
import { isIP } from 'node:net';
import { checkServerIdentity } from 'node:tls';

const hopByHop = new Set([
    'connection', 'keep-alive', 'proxy-authenticate', 'proxy-authorization',
    'te', 'trailer', 'transfer-encoding', 'upgrade',
]);
const maxBodyBytes = 3 * 1024 * 1024;
const methods = new Set(['GET', 'HEAD', 'POST', 'OPTIONS']);

function endpoint(value, name) {
    const url = new URL(value);
    if (url.protocol !== 'https:' || url.username || url.password ||
        url.pathname !== '/' || url.search || url.hash) {
        throw new Error(`${name} must be an HTTPS origin without credentials or a path`);
    }
    return url;
}

function publicPath(path) {
    if (typeof path !== 'string' || path.includes('%') || path.includes('\\') ||
        path.includes('//') || path.split('/').some(part => part === '.' || part === '..')) {
        return false;
    }
    return /^\/(?:realms\/omnisync(?:\/[A-Za-z0-9._~!$&'()*+,=:@-]+)*\/?|resources(?:\/[A-Za-z0-9._~!$&'()*+,=:@-]+)+\/?|robots\.txt)$/.test(path);
}

function reply(statusCode, message) {
    return { statusCode, headers: { 'content-type': 'text/plain; charset=utf-8' }, body: message };
}

function headersForUpstream(event, publicOrigin, body) {
    const original = Object.fromEntries(Object.entries(event.headers || {}).map(([key, value]) => [key.toLowerCase(), value]));
    const connectionHeaders = new Set((original.connection || '').toLowerCase().split(',').map(value => value.trim()));
    const headers = {};
    for (const [key, value] of Object.entries(original)) {
        if (typeof value !== 'string' || hopByHop.has(key) || connectionHeaders.has(key) ||
            key === 'host' || key === 'content-length' || key === 'cookie' ||
            key === 'forwarded' || key === 'x-real-ip' || key.startsWith('x-forwarded-')) continue;
        headers[key] = value;
    }
    if (event.cookies?.length) headers.cookie = event.cookies.join('; ');
    else if (original.cookie) headers.cookie = original.cookie;
    headers.host = publicOrigin.host;
    headers['x-forwarded-host'] = publicOrigin.host;
    headers['x-forwarded-proto'] = 'https';
    headers['x-forwarded-port'] = '443';
    headers['x-forwarded-for'] = event.requestContext.http.sourceIp;
    if (body.length || event.body != null) headers['content-length'] = String(body.length);
    return headers;
}

function forward(event, upstream, publicOrigin, ca, body) {
    return new Promise((resolve, reject) => {
        const request = https.request({
            hostname: upstream.hostname,
            port: upstream.port || 443,
            method: event.requestContext.http.method,
            path: event.rawPath + (event.rawQueryString ? `?${event.rawQueryString}` : ''),
            headers: headersForUpstream(event, publicOrigin, body),
            ca,
            rejectUnauthorized: true,
            servername: isIP(upstream.hostname) ? '' : upstream.hostname,
            checkServerIdentity: (_hostname, certificate) => checkServerIdentity(upstream.hostname, certificate),
            timeout: 10000,
        }, response => {
            const chunks = [];
            let size = 0;
            response.on('data', chunk => {
                size += chunk.length;
                if (size > maxBodyBytes) {
                    response.destroy(new Error('Upstream response exceeds the size limit'));
                    return;
                }
                chunks.push(chunk);
            });
            response.on('error', reject);
            response.on('end', () => {
                const headers = {};
                const connectionHeaders = new Set((response.headers.connection || '').toLowerCase().split(',').map(value => value.trim()));
                for (const [key, value] of Object.entries(response.headers)) {
                    if (key !== 'set-cookie' && key !== 'content-length' && !hopByHop.has(key) &&
                        !connectionHeaders.has(key) && value !== undefined) {
                        headers[key] = Array.isArray(value) ? value.join(', ') : value;
                    }
                }
                resolve({
                    statusCode: response.statusCode,
                    headers,
                    cookies: response.headers['set-cookie'] || [],
                    isBase64Encoded: true,
                    body: Buffer.concat(chunks).toString('base64'),
                });
            });
        });
        request.on('timeout', () => request.destroy(new Error('Upstream request timed out')));
        request.on('error', reject);
        request.end(body);
    });
}

export async function handleRequest(event, config) {
    const upstream = endpoint(config.upstreamOrigin, 'KEYCLOAK_UPSTREAM_ORIGIN');
    const publicOrigin = endpoint(config.publicOrigin, 'KEYCLOAK_PUBLIC_ORIGIN');
    if (typeof config.ca !== 'string' || !config.ca.includes('-----BEGIN CERTIFICATE-----')) {
        throw new Error('KEYCLOAK_CA_PEM must contain the trusted private CA certificate');
    }
    if (event.version !== '2.0' || !methods.has(event.requestContext?.http?.method) ||
        !isIP(event.requestContext.http.sourceIp) ||
        typeof event.rawQueryString !== 'string' || /[\r\n#]/.test(event.rawQueryString) ||
        (event.cookies !== undefined && (!Array.isArray(event.cookies) || event.cookies.some(cookie => typeof cookie !== 'string')))) {
        console.warn('Rejected invalid API Gateway request');
        return reply(400, 'Invalid request');
    }
    if (!publicPath(event.rawPath)) {
        console.warn('Rejected request outside Keycloak public paths');
        return reply(404, 'Not found');
    }
    if (event.body != null && typeof event.body !== 'string') {
        console.warn('Rejected invalid request body');
        return reply(400, 'Invalid body');
    }
    if (event.isBase64Encoded && event.body && !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(event.body)) {
        console.warn('Rejected invalid request body encoding');
        return reply(400, 'Invalid body encoding');
    }
    const body = Buffer.from(event.body || '', event.isBase64Encoded ? 'base64' : 'utf8');
    if (body.length > maxBodyBytes) {
        console.warn('Rejected oversized request body');
        return reply(413, 'Request too large');
    }
    try {
        return await forward(event, upstream, publicOrigin, config.ca, body);
    } catch (error) {
        console.error('Keycloak upstream request failed:', error.code || error.message);
        return reply(502, 'Keycloak unavailable');
    }
}

export function handler(event) {
    return handleRequest(event, {
        upstreamOrigin: process.env.KEYCLOAK_UPSTREAM_ORIGIN,
        publicOrigin: process.env.KEYCLOAK_PUBLIC_ORIGIN,
        ca: process.env.KEYCLOAK_CA_PEM,
    });
}
