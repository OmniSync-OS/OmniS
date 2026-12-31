import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const script = fileURLToPath(new URL('./create-dockerrun.mjs', import.meta.url));
const digest = 'a'.repeat(64);
const image = service => `123456789012.dkr.ecr.us-east-1.amazonaws.com/omnisync-qa/${service}@sha256:${digest}`;
const run = (...args) => spawnSync(process.execPath, [script, ...args], { encoding: 'utf8' });

test('creates a digest-pinned Dockerrun file with the service port', t => {
    const directory = mkdtempSync(join(tmpdir(), 'omnisync-dockerrun-'));
    t.after(() => rmSync(directory, { recursive: true, force: true }));

    for (const [service, port] of [['identity-service', 8083], ['catalog-service', 8084], ['config-service', 8085], ['inventory-service', 8086], ['order-service', 8087]]) {
        const destination = join(directory, service);
        mkdirSync(destination);
        const result = run(service, image(service), destination);
        assert.equal(result.status, 0, result.stderr);
        const json = JSON.parse(readFileSync(join(destination, 'Dockerrun.aws.json'), 'utf8'));
        assert.deepEqual(json, {
            AWSEBDockerrunVersion: '1',
            Image: { Name: image(service), Update: 'true' },
            Ports: [{ ContainerPort: port }],
        });
        for (const file of [
            '.platform/nginx/conf.d/omnisync-https.conf',
            '.platform/scripts/backend-tls.sh',
            '.platform/hooks/prebuild/10-backend-tls.sh',
            '.platform/confighooks/prebuild/10-backend-tls.sh',
        ]) {
            assert.ok(existsSync(join(destination, file)), `Missing ${file}`);
            if (file.endsWith('.sh')) {
                assert.doesNotMatch(readFileSync(join(destination, file), 'utf8'), /\r/);
            }
        }
    }
});

test('rejects mutable tags, invalid digests and another service repository', t => {
    const directory = mkdtempSync(join(tmpdir(), 'omnisync-dockerrun-'));
    t.after(() => rmSync(directory, { recursive: true, force: true }));

    for (const invalid of [
        image('identity-service').replace(`@sha256:${digest}`, ':latest'),
        image('identity-service').replace(digest, 'abc'),
        image('catalog-service'),
        image('identity-service').replace('123456789012.dkr.ecr.us-east-1.amazonaws.com', 'example.com'),
    ]) {
        const result = run('identity-service', invalid, directory);
        assert.notEqual(result.status, 0);
        assert.match(result.stderr, /private ECR URI/);
    }
});

test('JDK creates a bundle with Dockerrun and platform hooks at the root', t => {
    const directory = mkdtempSync(join(tmpdir(), 'omnisync-dockerrun-'));
    t.after(() => rmSync(directory, { recursive: true, force: true }));
    const source = join(directory, 'source');
    const bundle = join(directory, 'bundle.zip');
    mkdirSync(source);
    const result = run('identity-service', image('identity-service'), source);
    assert.equal(result.status, 0, result.stderr);

    const create = spawnSync('jar', ['--create', '--no-manifest', '--file', bundle, '-C', source, '.'], { encoding: 'utf8' });
    assert.ifError(create.error);
    assert.equal(create.status, 0, create.stderr);
    const list = spawnSync('jar', ['--list', '--file', bundle], { encoding: 'utf8' });
    assert.ifError(list.error);
    assert.equal(list.status, 0, list.stderr);
    const entries = list.stdout.split(/\r?\n/);
    for (const entry of [
        'Dockerrun.aws.json',
        '.platform/nginx/conf.d/omnisync-https.conf',
        '.platform/scripts/backend-tls.sh',
        '.platform/hooks/prebuild/10-backend-tls.sh',
        '.platform/confighooks/prebuild/10-backend-tls.sh',
    ]) {
        assert.ok(entries.includes(entry), `Missing ZIP entry: ${entry}`);
    }
});

test('refuses to overwrite an existing deployment file', t => {
    const directory = mkdtempSync(join(tmpdir(), 'omnisync-dockerrun-'));
    t.after(() => rmSync(directory, { recursive: true, force: true }));
    const output = join(directory, 'Dockerrun.aws.json');
    writeFileSync(output, 'existing content');

    const result = run('identity-service', image('identity-service'), directory);
    assert.notEqual(result.status, 0);
    assert.equal(readFileSync(output, 'utf8'), 'existing content');
});

test('--no-platform creates only the Dockerrun file for the HTTP QA listener', t => {
    const directory = mkdtempSync(join(tmpdir(), 'omnisync-dockerrun-'));
    t.after(() => rmSync(directory, { recursive: true, force: true }));

    const result = run('identity-service', image('identity-service'), directory, '--no-platform');
    assert.equal(result.status, 0, result.stderr);
    assert.ok(existsSync(join(directory, 'Dockerrun.aws.json')));
    assert.ok(!existsSync(join(directory, '.platform')));
    assert.notEqual(run('identity-service', image('identity-service'), directory, '--other').status, 0);
});
