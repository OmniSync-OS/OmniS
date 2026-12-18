// Creates the omnisync realm in the QA Keycloak. Run it through the private
// tunnel opened by infra/scripts/qa-ops.ps1; all secrets come from the environment.
const required = [
    'KEYCLOAK_URL', 'KEYCLOAK_ADMIN_USER', 'KEYCLOAK_ADMIN_PASSWORD',
    'IDENTITY_CLIENT_SECRET', 'PLATFORM_ADMIN_PASSWORD',
];
for (const name of required) {
    if (!process.env[name]) throw new Error(`Missing ${name}`);
}
const url = process.env.KEYCLOAK_URL;
const realm = 'omnisync';
const audiences = ['omnisync-identity', 'omnisync-catalog', 'omnisync-config', 'omnisync-inventory'];
const webRedirects = (process.env.WEB_REDIRECT_URIS || 'http://localhost:3000/*').split(',');

async function request(path, options = {}, allowed = []) {
    const response = await fetch(`${url}${path}`, options);
    if (!response.ok && !allowed.includes(response.status)) {
        throw new Error(`Keycloak request failed: ${options.method || 'GET'} ${path} (HTTP ${response.status})`);
    }
    return response;
}

const token = await (await request('/realms/master/protocol/openid-connect/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
        client_id: 'admin-cli', grant_type: 'password',
        username: process.env.KEYCLOAK_ADMIN_USER, password: process.env.KEYCLOAK_ADMIN_PASSWORD,
    }),
})).json();
const headers = { Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json' };

if ((await request(`/admin/realms/${realm}`, { headers }, [404])).status === 200) {
    console.log(`Realm ${realm} already exists; nothing to do.`);
    process.exit(0);
}

const groupMapper = {
    name: 'tenant-groups', protocol: 'openid-connect', protocolMapper: 'oidc-group-membership-mapper',
    config: {
        'full.path': 'true', 'claim.name': 'groups', 'access.token.claim': 'true',
        'id.token.claim': 'false', 'userinfo.token.claim': 'false',
    },
};
const audienceMappers = audiences.map(audience => ({
    name: `audience-${audience}`, protocol: 'openid-connect', protocolMapper: 'oidc-audience-mapper',
    config: { 'included.custom.audience': audience, 'access.token.claim': 'true', 'id.token.claim': 'false' },
}));
const clients = [
    {
        clientId: 'identity-service', enabled: true, protocol: 'openid-connect', publicClient: false,
        serviceAccountsEnabled: true, standardFlowEnabled: false, directAccessGrantsEnabled: false,
        secret: process.env.IDENTITY_CLIENT_SECRET,
    },
    {
        clientId: 'omnisync-web', enabled: true, protocol: 'openid-connect', publicClient: true,
        standardFlowEnabled: true, directAccessGrantsEnabled: false,
        redirectUris: webRedirects, webOrigins: ['+'],
        attributes: { 'pkce.code.challenge.method': 'S256' },
        protocolMappers: [groupMapper, ...audienceMappers],
    },
];
if (process.env.QA_E2E_CLIENT === 'true') {
    clients.push({
        clientId: 'omnisync-qa-e2e', enabled: true, protocol: 'openid-connect', publicClient: true,
        standardFlowEnabled: false, directAccessGrantsEnabled: true,
        protocolMappers: [groupMapper, ...audienceMappers],
    });
}

await request('/admin/realms', {
    method: 'POST', headers,
    body: JSON.stringify({
        realm, enabled: true,
        roles: { realm: ['PLATFORM_ADMIN', 'CATALOG_MANAGER', 'CONFIG_MANAGER', 'INVENTORY_MANAGER'].map(name => ({ name })) },
        clients,
        users: [{
            username: 'qa-platform-admin', enabled: true, email: 'qa-platform-admin@example.test',
            firstName: 'QA', lastName: 'Platform', emailVerified: true,
            credentials: [{ type: 'password', value: process.env.PLATFORM_ADMIN_PASSWORD, temporary: false }],
            realmRoles: ['PLATFORM_ADMIN'],
        }],
    }),
});

async function clientUuid(clientId) {
    const list = await (await request(`/admin/realms/${realm}/clients?clientId=${encodeURIComponent(clientId)}`, { headers })).json();
    if (list.length !== 1) throw new Error(`Expected exactly one client: ${clientId}`);
    return list[0].id;
}
const identityClient = await clientUuid('identity-service');
const managementClient = await clientUuid('realm-management');
const serviceAccount = await (await request(`/admin/realms/${realm}/clients/${identityClient}/service-account-user`, { headers })).json();
const roles = await Promise.all(['manage-users', 'view-users', 'query-groups'].map(async name =>
    (await request(`/admin/realms/${realm}/clients/${managementClient}/roles/${name}`, { headers })).json()));
await request(`/admin/realms/${realm}/users/${serviceAccount.id}/role-mappings/clients/${managementClient}`, {
    method: 'POST', headers, body: JSON.stringify(roles),
});
console.log(`Realm ${realm} configured.`);
