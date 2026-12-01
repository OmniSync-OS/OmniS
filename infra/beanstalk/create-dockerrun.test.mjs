import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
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

    for (const [service, port] of [['identity-service', 8083], ['catalog-service', 8084]]) {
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

test('refuses to overwrite an existing deployment file', t => {
    const directory = mkdtempSync(join(tmpdir(), 'omnisync-dockerrun-'));
    t.after(() => rmSync(directory, { recursive: true, force: true }));
    const output = join(directory, 'Dockerrun.aws.json');
    writeFileSync(output, 'existing content');

    const result = run('identity-service', image('identity-service'), directory);
    assert.notEqual(result.status, 0);
    assert.equal(readFileSync(output, 'utf8'), 'existing content');
});
