import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { createServer } from 'node:http';
import { readdirSync } from 'node:fs';
import { join } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { test } from 'node:test';

const issuer = 'http://localhost:18080/realms/omnisync';
const secrets = {
    'identity-service': {
        DB_HOST: process.env.TEST_POSTGRES_HOST ?? '127.0.0.1',
        DB_PORT: process.env.TEST_POSTGRES_PORT ?? '5435',
        DB_USERNAME: 'identity',
        DB_PASSWORD: 'identity',
        KEYCLOAK_ISSUER_URI: issuer,
        IDENTITY_JWT_AUDIENCE: 'omnisync-identity',
        KEYCLOAK_SERVER_URL: 'http://localhost:18080',
        KEYCLOAK_ADMIN_CLIENT_SECRET: 'test-secret',
        INTERNAL_API_KEY: 'test-internal-key',
    },
    'catalog-service': {
        MONGODB_ATLAS_URI: process.env.TEST_MONGODB_URI ?? 'mongodb://root:password@localhost:27017/catalog_db?authSource=admin',
        KEYCLOAK_ISSUER_URI: issuer,
        CATALOG_JWT_AUDIENCE: 'omnisync-catalog',
        IDENTITY_SERVICE_BASE_URL: 'http://localhost:8083',
        INTERNAL_API_KEY: 'test-internal-key',
    },
};

function bootJar(service) {
    const libs = join('apps', service, 'build', 'libs');
    const jars = readdirSync(libs).filter(name => name.endsWith('.jar') && !name.endsWith('-plain.jar'));
    assert.equal(jars.length, 1, `Expected one boot JAR in ${libs}`);
    return join(libs, jars[0]);
}

function isolatedEnvironment() {
    const env = { ...process.env };
    for (const key of Object.keys(env)) {
        if (/^(SPRING_|AWS_|OMNISYNC_|DB_|KEYCLOAK_|MONGODB_|IDENTITY_|CATALOG_|INTERNAL_API_|OTEL_)/i.test(key) ||
            ['JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS', '_JAVA_OPTIONS'].includes(key)) {
            delete env[key];
        }
    }
    return env;
}

async function listen(server) {
    await new Promise((resolve, reject) => {
        server.once('error', reject);
        server.listen(0, '127.0.0.1', resolve);
    });
    return server.address().port;
}

for (const service of Object.keys(secrets)) {
    test(`${service} loads its configured Secrets Manager ARN`, { timeout: 120000 }, async t => {
        const arn = `arn:aws:secretsmanager:us-east-1:123456789012:secret:qa-${service}-example`;
        const requests = [];
        const server = createServer((request, response) => {
            let body = '';
            request.setEncoding('utf8');
            request.on('data', chunk => { body += chunk; });
            request.on('end', () => {
                const { SecretId } = JSON.parse(body);
                requests.push(SecretId);
                response.setHeader('content-type', 'application/x-amz-json-1.1');
                if (SecretId !== arn) {
                    response.writeHead(400).end(JSON.stringify({ __type: 'ResourceNotFoundException', message: 'Unknown test secret' }));
                    return;
                }
                response.end(JSON.stringify({ ARN: arn, Name: `qa-${service}`, SecretString: JSON.stringify(secrets[service]) }));
            });
        });
        const endpointPort = await listen(server);
        let child;
        t.after(() => {
            if (child && child.exitCode === null && child.signalCode === null) child.kill();
            server.closeAllConnections();
            server.close();
        });

        const portProbe = createServer();
        const servicePort = await listen(portProbe);
        await new Promise(resolve => portProbe.close(resolve));

        const env = isolatedEnvironment();
        Object.assign(env, {
            SPRING_PROFILES_ACTIVE: 'prod',
            SPRING_CLOUD_AWS_SECRETSMANAGER_ENDPOINT: `http://127.0.0.1:${endpointPort}`,
            AWS_ACCESS_KEY_ID: 'test',
            AWS_SECRET_ACCESS_KEY: 'test',
            AWS_REGION: 'us-east-1',
            AWS_EC2_METADATA_DISABLED: 'true',
            [service === 'identity-service' ? 'IDENTITY_SECRET_ARN' : 'CATALOG_SECRET_ARN']: arn,
        });

        if (service === 'identity-service') {
            const tlsChild = spawn('java', ['-Duser.language=en', '-Duser.country=US', '-jar', bootJar(service), `--server.port=${servicePort}`], { env });
            let tlsOutput = '';
            tlsChild.stdout.on('data', data => { tlsOutput += data; });
            tlsChild.stderr.on('data', data => { tlsOutput += data; });
            const exitCode = await new Promise((resolve, reject) => {
                const timeout = setTimeout(() => {
                    tlsChild.kill();
                    reject(new Error(`Identity did not reject plaintext PostgreSQL:\n${tlsOutput}`));
                }, 60000);
                tlsChild.once('error', error => { clearTimeout(timeout); reject(error); });
                tlsChild.once('close', code => { clearTimeout(timeout); resolve(code); });
            });
            assert.notEqual(exitCode, 0, 'Identity must reject a PostgreSQL server without TLS');
            assert.match(tlsOutput, /server does not support SSL/i);
            assert.deepEqual(requests, [arn]);
            requests.length = 0;
            env.SPRING_DATASOURCE_URL = `jdbc:postgresql://${secrets[service].DB_HOST}:${secrets[service].DB_PORT}/identity_db`;
        }

        let output = '';
        child = spawn('java', ['-jar', bootJar(service), `--server.port=${servicePort}`], { env });
        child.on('error', error => { output += error.message; });
        child.stdout.on('data', data => { output += data; });
        child.stderr.on('data', data => { output += data; });

        let ready = false;
        for (let attempt = 0; attempt < 90; attempt++) {
            if (child.exitCode !== null || child.signalCode !== null) break;
            try {
                const response = await fetch(`http://127.0.0.1:${servicePort}/actuator/health`, { signal: AbortSignal.timeout(1000) });
                if (response.ok && (await response.json()).status === 'UP') {
                    ready = true;
                    break;
                }
            } catch {
                // The application may still be starting.
            }
            await sleep(1000);
        }
        assert.ok(ready, `Application failed to become healthy:\n${output}`);
        assert.deepEqual(requests, [arn]);
    });

    test(`${service} fails when its secret ARN is missing`, { timeout: 40000 }, () => {
        const key = service === 'identity-service' ? 'IDENTITY_SECRET_ARN' : 'CATALOG_SECRET_ARN';
        const env = isolatedEnvironment();
        Object.assign(env, {
            SPRING_PROFILES_ACTIVE: 'prod',
            SPRING_CLOUD_AWS_SECRETSMANAGER_ENDPOINT: 'http://127.0.0.1:9',
            AWS_ACCESS_KEY_ID: 'test',
            AWS_SECRET_ACCESS_KEY: 'test',
            AWS_REGION: 'us-east-1',
            AWS_EC2_METADATA_DISABLED: 'true',
        });
        const result = spawnSync('java', ['-jar', bootJar(service)], { env, encoding: 'utf8', timeout: 30000 });
        assert.ifError(result.error);
        assert.notEqual(result.status, 0);
        assert.match(`${result.stdout}\n${result.stderr}`, new RegExp(key));
    });
}
