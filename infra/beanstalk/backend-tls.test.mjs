import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const createBundle = fileURLToPath(new URL('./create-dockerrun.mjs', import.meta.url));
const backend = fileURLToPath(new URL('./tests/nginx-backend.conf', import.meta.url));

function docker(...args) {
    const result = spawnSync('docker', args, { encoding: 'utf8' });
    assert.ifError(result.error);
    assert.equal(result.status, 0, `docker ${args.join(' ')} failed:\n${result.stderr}`);
    return result.stdout.trim();
}

test('backend certificate and nginx configuration serve HTTPS through the local proxy', { timeout: 120000 }, t => {
    const id = randomUUID();
    const volume = `omnisync-tls-${id}`;
    const generator = `omnisync-cert-${id}`;
    const nginx = `omnisync-nginx-${id}`;
    const created = [];
    let volumeCreated = false;
    const directory = mkdtempSync(join(tmpdir(), 'omnisync-tls-'));
    t.after(() => {
        for (const container of created) docker('rm', '-f', container);
        if (volumeCreated) docker('volume', 'rm', volume);
        rmSync(directory, { recursive: true, force: true });
    });

    const image = `123456789012.dkr.ecr.us-east-1.amazonaws.com/omnisync-qa/identity-service@sha256:${'a'.repeat(64)}`;
    const bundle = spawnSync(process.execPath, [createBundle, 'identity-service', image, directory], { encoding: 'utf8' });
    assert.ifError(bundle.error);
    assert.equal(bundle.status, 0, bundle.stderr);

    docker('volume', 'create', volume);
    volumeCreated = true;
    docker('create', '--name', generator, '-v', `${volume}:/etc/pki/tls`, '--entrypoint', 'sleep',
        'eclipse-temurin:21-jdk', '300');
    created.push(generator);
    docker('cp', join(directory, '.platform'), `${generator}:/tmp/.platform`);
    docker('start', generator);
    for (const hook of ['hooks', 'confighooks']) {
        docker('exec', '--workdir', '/tmp', generator, 'bash', `.platform/${hook}/prebuild/10-backend-tls.sh`);
    }
    assert.equal(docker('exec', generator, 'stat', '-c', '%a', '/etc/pki/tls/private/omnisync-instance.key'), '600');

    docker('create', '--name', nginx, '-v', `${volume}:/etc/pki/tls:ro`, 'nginx:alpine');
    created.push(nginx);
    docker('cp', join(directory, '.platform', 'nginx', 'conf.d', 'omnisync-https.conf'), `${nginx}:/etc/nginx/conf.d/omnisync-https.conf`);
    docker('cp', backend, `${nginx}:/etc/nginx/conf.d/default.conf`);
    docker('start', nginx);
    docker('exec', nginx, 'nginx', '-t');
    // nginx may still be starting when the container has just been started.
    const response = docker('exec', nginx, 'curl', '--insecure', '--fail', '--silent',
        '--retry', '10', '--retry-delay', '1', '--retry-connrefused', 'https://127.0.0.1/actuator/health');
    assert.equal(JSON.parse(response).status, 'UP');
});
