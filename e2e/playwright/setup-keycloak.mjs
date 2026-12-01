const url = process.env.KEYCLOAK_TEST_URL;
const adminUser = process.env.KEYCLOAK_TEST_ADMIN_USER;
const adminPassword = process.env.KEYCLOAK_TEST_ADMIN_PASSWORD;
const clientSecret = process.env.KEYCLOAK_TEST_IDENTITY_SECRET;
const platformPassword = process.env.KEYCLOAK_TEST_PLATFORM_PASSWORD;

if (!url || !adminUser || !adminPassword || !clientSecret || !platformPassword) {
    throw new Error('Missing disposable Keycloak test configuration');
}

async function request(path, options = {}) {
    const response = await fetch(`${url}${path}`, options);
    if (!response.ok) {
        throw new Error(`Keycloak setup failed: ${options.method || 'GET'} ${path} (HTTP ${response.status})`);
    }
    return response;
}

const tokenResponse = await request('/realms/master/protocol/openid-connect/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
        client_id: 'admin-cli',
        grant_type: 'password',
        username: adminUser,
        password: adminPassword,
    }),
});
const { access_token: adminToken } = await tokenResponse.json();
const headers = { Authorization: `Bearer ${adminToken}`, 'Content-Type': 'application/json' };

function testClient(clientId, audiences) {
    return {
        clientId,
        enabled: true,
        protocol: 'openid-connect',
        publicClient: true,
        directAccessGrantsEnabled: true,
        protocolMappers: [
            {
                name: 'tenant-groups',
                protocol: 'openid-connect',
                protocolMapper: 'oidc-group-membership-mapper',
                config: {
                    'full.path': 'true',
                    'claim.name': 'groups',
                    'access.token.claim': 'true',
                    'id.token.claim': 'false',
                    'userinfo.token.claim': 'false',
                },
            },
            ...audiences.map(audience => ({
                name: `audience-${audience}`,
                protocol: 'openid-connect',
                protocolMapper: 'oidc-audience-mapper',
                config: {
                    'included.custom.audience': audience,
                    'access.token.claim': 'true',
                    'id.token.claim': 'false',
                },
            })),
        ],
    };
}

await request('/admin/realms', {
    method: 'POST',
    headers,
    body: JSON.stringify({
        realm: 'omnisync',
        enabled: true,
        roles: { realm: [{ name: 'PLATFORM_ADMIN' }, { name: 'CATALOG_MANAGER' }] },
        clients: [
            {
                clientId: 'identity-service',
                enabled: true,
                protocol: 'openid-connect',
                publicClient: false,
                serviceAccountsEnabled: true,
                standardFlowEnabled: false,
                directAccessGrantsEnabled: false,
                secret: clientSecret,
            },
            testClient('omnisync-e2e', ['omnisync-identity', 'omnisync-catalog']),
            testClient('omnisync-identity-only', ['omnisync-identity']),
            testClient('omnisync-catalog-only', ['omnisync-catalog']),
            testClient('omnisync-wrong-audience', []),
        ],
        users: [{
            username: 'test-platform-admin',
            enabled: true,
            email: 'platform-admin@example.test',
            firstName: 'Platform',
            lastName: 'Admin',
            emailVerified: true,
            credentials: [{ type: 'password', value: platformPassword, temporary: false }],
            realmRoles: ['PLATFORM_ADMIN'],
        }],
    }),
});

async function clientId(name) {
    const response = await request(`/admin/realms/omnisync/clients?clientId=${encodeURIComponent(name)}`, { headers });
    const clients = await response.json();
    if (clients.length !== 1) {
        throw new Error(`Expected exactly one test client: ${name}`);
    }
    return clients[0].id;
}

const identityClient = await clientId('identity-service');
const managementClient = await clientId('realm-management');
const serviceAccount = await (await request(
    `/admin/realms/omnisync/clients/${identityClient}/service-account-user`, { headers },
)).json();
const managementRoles = await Promise.all(['manage-users', 'view-users'].map(async name =>
    (await request(`/admin/realms/omnisync/clients/${managementClient}/roles/${name}`, { headers })).json(),
));
await request(`/admin/realms/omnisync/users/${serviceAccount.id}/role-mappings/clients/${managementClient}`, {
    method: 'POST',
    headers,
    body: JSON.stringify(managementRoles),
});

console.log('Disposable Keycloak realm configured.');
