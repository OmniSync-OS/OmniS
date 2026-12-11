import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { setDefaultResultOrder } from 'node:dns';
import { chmodSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import https from 'node:https';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, test } from 'node:test';
import { handleRequest } from './handler.mjs';

let server;
let directory;
let config;
let received;
let otherCa;

const request = (path = '/realms/omnisync/protocol/openid-connect/token') => ({
    version: '2.0',
    rawPath: path,
    rawQueryString: 'one=1&one=2',
    requestContext: { http: { method: 'POST', sourceIp: '192.0.2.1' } },
    headers: {
        host: 'attacker.example',
        'x-forwarded-host': 'attacker.example',
        'x-forwarded-for': '203.0.113.1',
        connection: 'x-hop',
        'x-hop': 'must-not-forward',
        'content-type': 'application/x-www-form-urlencoded',
    },
    cookies: ['first=one', 'second=two'],
    body: 'grant_type=client_credentials',
    isBase64Encoded: false,
});

before(async () => {
    setDefaultResultOrder('ipv4first');
    directory = mkdtempSync(join(tmpdir(), 'omnisync-keycloak-proxy-'));
    const key = join(directory, 'server.key');
    const cert = join(directory, 'server.crt');
    execFileSync(process.env.OPENSSL || 'openssl', [
        'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1',
        '-keyout', key, '-out', cert, '-subj', '/CN=localhost',
        '-addext', 'subjectAltName=DNS:localhost',
    ], { stdio: 'pipe' });
    // The disposable Keycloak container runs as a different UID on Linux.
    chmodSync(directory, 0o755);
    chmodSync(key, 0o644);
    const otherCert = join(directory, 'other.crt');
    execFileSync(process.env.OPENSSL || 'openssl', [
        'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1',
        '-keyout', join(directory, 'other.key'), '-out', otherCert,
        '-subj', '/CN=other', '-addext', 'subjectAltName=DNS:other',
    ], { stdio: 'pipe' });
    otherCa = readFileSync(otherCert, 'utf8');
    server = https.createServer({ key: readFileSync(key), cert: readFileSync(cert) }, (req, res) => {
        const chunks = [];
        req.on('data', chunk => chunks.push(chunk));
        req.on('end', () => {
            received = { path: req.url, headers: req.headers, body: Buffer.concat(chunks).toString() };
            res.writeHead(302, {
                location: 'https://public.example/realms/omnisync/login',
                'set-cookie': ['one=1; HttpOnly', 'two=2; Secure'],
                'content-type': 'text/plain',
                connection: 'x-hop',
                'x-hop': 'must-not-forward',
            });
            res.end('response');
        });
    });
    await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
    config = {
        upstreamOrigin: `https://localhost:${server.address().port}`,
        publicOrigin: 'https://public.example',
        ca: readFileSync(cert, 'utf8'),
    };
});

after(async () => {
    if (server) await new Promise(resolve => server.close(resolve));
    if (directory) rmSync(directory, { recursive: true, force: true });
});

test('forwards OIDC requests over verified TLS and preserves cookies and query', async () => {
    const result = await handleRequest(request(), config);
    assert.equal(result.statusCode, 302);
    assert.equal(Buffer.from(result.body, 'base64').toString(), 'response');
    assert.deepEqual(result.cookies, ['one=1; HttpOnly', 'two=2; Secure']);
    assert.equal(result.headers.location, 'https://public.example/realms/omnisync/login');
    assert.equal(result.headers['x-hop'], undefined);
    assert.equal(received.path, '/realms/omnisync/protocol/openid-connect/token?one=1&one=2');
    assert.equal(received.body, 'grant_type=client_credentials');
    assert.equal(received.headers.cookie, 'first=one; second=two');
    assert.equal(received.headers.host, 'public.example');
    assert.equal(received.headers['x-forwarded-host'], 'public.example');
    assert.equal(received.headers['x-forwarded-for'], '192.0.2.1');
    assert.equal(received.headers['x-forwarded-proto'], 'https');
    assert.equal(received.headers['x-hop'], undefined);
});

test('blocks administration, other realms and encoded or normalized path bypasses', async () => {
    for (const path of [
        '/admin/realms/omnisync', '/realms/master/protocol/openid-connect/token',
        '/realms/omnisync/../master', '/realms/omnisync/%2e%2e/master',
        '/realms/omnisync//admin', '/realms/omnisync\\..\\admin',
    ]) {
        assert.equal((await handleRequest(request(path), config)).statusCode, 404, path);
    }
});

test('rejects a TLS certificate whose hostname does not match', async () => {
    const result = await handleRequest(request(), {
        ...config,
        upstreamOrigin: config.upstreamOrigin.replace('localhost', '127.0.0.1'),
    });
    assert.equal(result.statusCode, 502);
});

test('rejects an upstream certificate issued by an untrusted CA', async () => {
    assert.equal((await handleRequest(request(), { ...config, ca: otherCa })).statusCode, 502);
});

test('rejects insecure upstream configuration and oversized requests', async () => {
    await assert.rejects(() => handleRequest(request(), { ...config, upstreamOrigin: 'http://localhost' }), /HTTPS origin/);
    const large = request();
    large.body = 'x'.repeat(3 * 1024 * 1024 + 1);
    assert.equal((await handleRequest(large, config)).statusCode, 413);
});

test('routes discovery and token issuance through a real Keycloak', { timeout: 180000 }, async t => {
    const adminPassword = randomBytes(24).toString('hex');
    const clientSecret = randomBytes(24).toString('hex');
    const platformPassword = randomBytes(24).toString('hex');
    const env = { ...process.env, KC_BOOTSTRAP_ADMIN_PASSWORD: adminPassword };
    const run = spawnSync('docker', [
        'run', '-d', '-p', '127.0.0.1::8080', '-p', '127.0.0.1::8443',
        '--mount', `type=bind,source=${directory},target=/certs,readonly`,
        '-e', 'KC_BOOTSTRAP_ADMIN_USERNAME=e2e-admin', '-e', 'KC_BOOTSTRAP_ADMIN_PASSWORD',
        '-e', 'KC_HTTP_ENABLED=true', '-e', 'KC_HOSTNAME=https://public.example',
        '-e', 'KC_PROXY_HEADERS=xforwarded', 'quay.io/keycloak/keycloak:26.0.7',
        'start-dev', '--https-certificate-file=/certs/server.crt', '--https-certificate-key-file=/certs/server.key',
    ], { env, encoding: 'utf8' });
    assert.ifError(run.error);
    assert.equal(run.status, 0, run.stderr);
    const container = run.stdout.trim();
    t.after(() => execFileSync('docker', ['rm', '-f', container], { stdio: 'ignore' }));
    const port = containerPort => execFileSync('docker', ['port', container, `${containerPort}/tcp`], { encoding: 'utf8' }).trim().split(':').pop();
    const httpUrl = `http://127.0.0.1:${port(8080)}`;
    const upstreamOrigin = `https://localhost:${port(8443)}`;
    let ready = false;
    for (let i = 0; i < 45; i++) {
        try {
            const response = await fetch(`${httpUrl}/realms/master/.well-known/openid-configuration`, {
                signal: AbortSignal.timeout(1500),
            });
            if (response.ok) { ready = true; break; }
        } catch {
            // Keycloak may still be starting.
        }
        const running = execFileSync('docker', ['inspect', '-f', '{{.State.Running}}', container], { encoding: 'utf8' }).trim();
        if (running !== 'true') {
            const logs = execFileSync('docker', ['logs', container], { encoding: 'utf8' });
            throw new Error(`Keycloak exited during startup:\n${logs.replaceAll(adminPassword, '[redacted]')}`);
        }
        await new Promise(resolve => setTimeout(resolve, 1000));
    }
    assert.ok(ready, 'Keycloak did not become ready');
    const setup = spawnSync(process.execPath, ['e2e/playwright/setup-keycloak.mjs'], {
        encoding: 'utf8',
        timeout: 60000,
        env: {
            ...process.env,
            KEYCLOAK_TEST_URL: httpUrl,
            KEYCLOAK_TEST_ADMIN_USER: 'e2e-admin',
            KEYCLOAK_TEST_ADMIN_PASSWORD: adminPassword,
            KEYCLOAK_TEST_IDENTITY_SECRET: clientSecret,
            KEYCLOAK_TEST_PLATFORM_PASSWORD: platformPassword,
        },
    });
    assert.ifError(setup.error);
    assert.equal(setup.status, 0, setup.stderr);
    const realConfig = { ...config, upstreamOrigin };
    const discovery = request('/realms/omnisync/.well-known/openid-configuration');
    discovery.requestContext.http.method = 'GET';
    discovery.rawQueryString = '';
    delete discovery.body;
    const metadata = await handleRequest(discovery, realConfig);
    assert.equal(metadata.statusCode, 200);
    assert.equal(JSON.parse(Buffer.from(metadata.body, 'base64').toString()).issuer, 'https://public.example/realms/omnisync');
    const tokenRequest = request();
    tokenRequest.rawQueryString = '';
    tokenRequest.body = new URLSearchParams({
        grant_type: 'password', client_id: 'omnisync-e2e',
        username: 'test-platform-admin', password: platformPassword,
    }).toString();
    const response = await handleRequest(tokenRequest, realConfig);
    assert.equal(response.statusCode, 200);
    const token = JSON.parse(Buffer.from(response.body, 'base64').toString()).access_token;
    const claims = JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString());
    assert.equal(claims.iss, 'https://public.example/realms/omnisync');
    assert.ok(claims.aud.includes('omnisync-identity'));
});
