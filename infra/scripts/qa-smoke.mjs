// Minimal end-to-end check of the public QA API. Secrets come from the environment.
const api = (process.env.API_URL || '').replace(/\/$/, '');
if (!api || !process.env.QA_ADMIN_PASSWORD) throw new Error('Missing API_URL or QA_ADMIN_PASSWORD');

const results = [];
function check(name, ok, detail = '') {
    results.push(ok);
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : `  ${detail}`}`);
}

const discovery = await fetch(`${api}/realms/omnisync/.well-known/openid-configuration`);
const metadata = discovery.ok ? await discovery.json() : {};
check('Keycloak discovery is public and uses the public issuer',
    discovery.status === 200 && metadata.issuer === `${api}/realms/omnisync`, `HTTP ${discovery.status} issuer=${metadata.issuer}`);
check('Keycloak admin API is not exposed',
    (await fetch(`${api}/admin/realms/master`)).status === 404);

const tokenResponse = await fetch(`${api}/realms/omnisync/protocol/openid-connect/token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
        grant_type: 'password', client_id: 'omnisync-qa-e2e',
        username: 'qa-platform-admin', password: process.env.QA_ADMIN_PASSWORD,
    }),
});
check('Token issued through the public URL', tokenResponse.status === 200, `HTTP ${tokenResponse.status}`);
if (tokenResponse.status !== 200) process.exit(1);
const headers = { Authorization: `Bearer ${(await tokenResponse.json()).access_token}` };

check('Identity rejects requests without a token', (await fetch(`${api}/api/v1/tenants`)).status === 401);
const list = await fetch(`${api}/api/v1/tenants`, { headers });
check('Identity lists tenants with a platform admin token', list.status === 200, `HTTP ${list.status}`);
const slug = `smoke-${Date.now()}`;
const created = await fetch(`${api}/api/v1/tenants`, {
    method: 'POST', headers: { ...headers, 'Content-Type': 'application/json' },
    body: JSON.stringify({ name: 'Smoke', slug }),
});
check('Identity creates a tenant (PostgreSQL + Keycloak)', created.status === 201, `HTTP ${created.status}`);
const catalog = await fetch(`${api}/api/v1/catalog/products`, { headers });
check('Catalog denies a token without a tenant group', catalog.status === 403, `HTTP ${catalog.status}`);

check('Config rejects requests without a token', (await fetch(`${api}/api/v1/config/settings`)).status === 401);
const config = await fetch(`${api}/api/v1/config/settings`, { headers });
check('Config denies a token without a tenant group', config.status === 403, `HTTP ${config.status}`);

check('Inventory rejects requests without a token', (await fetch(`${api}/api/v1/inventory/stock`)).status === 401);
const inventory = await fetch(`${api}/api/v1/inventory/stock`, { headers });
check('Inventory denies a token without a tenant group', inventory.status === 403, `HTTP ${inventory.status}`);

process.exit(results.every(Boolean) ? 0 : 1);
