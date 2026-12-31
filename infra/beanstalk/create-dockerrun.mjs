import { cpSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ports = {
    'identity-service': 8083,
    'catalog-service': 8084,
    'config-service': 8085,
    'inventory-service': 8086,
    'order-service': 8087,
};

function main(args) {
    const withPlatform = args[3] !== '--no-platform';
    if (![3, 4].includes(args.length) || (args.length === 4 && withPlatform) || !Object.hasOwn(ports, args[0])) {
        throw new Error('Usage: node create-dockerrun.mjs <identity-service|catalog-service|config-service|inventory-service|order-service> <ECR-image-digest> <output-directory> [--no-platform]');
    }

    const [service, image, outputDirectory] = args;
    const match = /^([0-9]{12})\.dkr\.ecr\.([a-z0-9-]+)\.amazonaws\.com\/([a-z0-9]+(?:[._-][a-z0-9]+)*)\/(identity-service|catalog-service|config-service|inventory-service|order-service)@sha256:([a-f0-9]{64})$/.exec(image);
    if (!match || match[4] !== service || match[3].length > 230) {
        throw new Error('Image must be a private ECR URI for the selected service, pinned to a SHA-256 digest.');
    }
    if (readdirSync(outputDirectory).length !== 0) {
        throw new Error('Output directory must be empty.');
    }

    const dockerrun = {
        AWSEBDockerrunVersion: '1',
        Image: { Name: image, Update: 'true' },
        Ports: [{ ContainerPort: ports[service] }],
    };
    const output = join(outputDirectory, 'Dockerrun.aws.json');
    writeFileSync(output, `${JSON.stringify(dockerrun, null, 2)}\n`, { encoding: 'utf8', flag: 'wx' });
    if (withPlatform) {
        cpSync(fileURLToPath(new URL('./platform', import.meta.url)), join(outputDirectory, '.platform'), {
            recursive: true,
            errorOnExist: true,
            force: false,
        });
    }
    console.log(`Created ${output}`);
}

try {
    main(process.argv.slice(2));
} catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
}
