import { test, expect } from '@playwright/test';

const IDENTITY_BASE_URL = process.env.IDENTITY_BASE_URL || 'http://localhost:8083';
const CATALOG_BASE_URL = process.env.CATALOG_BASE_URL || 'http://localhost:8084';

// Both services are OAuth2 resource servers; every business endpoint must
// reject requests without a bearer token. Full authenticated flows (tenant
// provisioning, catalog CRUD) require a disposable Keycloak test realm,
// tracked as follow-up work once realm-import automation exists in CI.
test.describe('Unauthenticated access is rejected', () => {
    test('identity-service rejects GET /api/v1/tenants without a token', async ({ request }) => {
        const response = await request.get(`${IDENTITY_BASE_URL}/api/v1/tenants`);
        expect(response.status()).toBe(401);
    });

    test('catalog-service rejects GET /api/v1/catalog/products without a token', async ({ request }) => {
        const response = await request.get(`${CATALOG_BASE_URL}/api/v1/catalog/products`);
        expect(response.status()).toBe(401);
    });
});
