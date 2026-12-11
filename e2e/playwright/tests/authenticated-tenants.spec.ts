import { randomUUID } from 'node:crypto';
import { test, expect, type APIRequestContext } from '@playwright/test';

const identityUrl = process.env.IDENTITY_BASE_URL || 'http://localhost:8083';
const catalogUrl = process.env.CATALOG_BASE_URL || 'http://localhost:8084';
const keycloakUrl = process.env.KEYCLOAK_TEST_URL;
const adminUser = process.env.KEYCLOAK_TEST_ADMIN_USER;
const adminPassword = process.env.KEYCLOAK_TEST_ADMIN_PASSWORD;
const platformPassword = process.env.KEYCLOAK_TEST_PLATFORM_PASSWORD;

test.describe('Authenticated tenant isolation', () => {
    test.skip(process.env.KEYCLOAK_E2E_ENABLED !== 'true', 'Requires a disposable Keycloak realm');

    test('provisions users and isolates two tenants', async ({ request }) => {
        expect(keycloakUrl && adminUser && adminPassword && platformPassword).toBeTruthy();

        async function token(realm: string, clientId: string, username: string, password: string) {
            const response = await request.post(`${keycloakUrl}/realms/${realm}/protocol/openid-connect/token`, {
                form: { grant_type: 'password', client_id: clientId, username, password },
            });
            const body = await response.json();
            expect(response.status(), `Token request failed: ${body.error_description || body.error || 'unknown error'}`)
                .toBe(200);
            return body.access_token as string;
        }

        const keycloakAdmin = await token('master', 'admin-cli', adminUser!, adminPassword!);
        const platformAdmin = await token('omnisync', 'omnisync-e2e', 'test-platform-admin', platformPassword!);
        const identityHeaders = { Authorization: `Bearer ${platformAdmin}` };
        const keycloakHeaders = { Authorization: `Bearer ${keycloakAdmin}` };
        const suffix = randomUUID();

        async function createTenant(name: string) {
            const response = await request.post(`${identityUrl}/api/v1/tenants`, {
                headers: identityHeaders,
                data: { name, slug: `${name.toLowerCase()}-${suffix}` },
            });
            expect(response.status()).toBe(201);
            return (await response.json()).id as string;
        }

        const tenantA = await createTenant('Alpha');
        const tenantB = await createTenant('Beta');
        const roleResponse = await request.get(`${keycloakUrl}/admin/realms/omnisync/roles/CATALOG_MANAGER`, {
            headers: keycloakHeaders,
        });
        expect(roleResponse.status()).toBe(200);
        const managerRole = await roleResponse.json();

        async function provisionUser(tenantId: string, name: string) {
            const password = `A-${randomUUID()}-z`;
            const username = `${name}-${suffix}`;
            const response = await request.post(`${identityUrl}/api/v1/tenants/${tenantId}/users`, {
                headers: identityHeaders,
                data: {
                    username,
                    email: `${username}@example.test`,
                    firstName: name,
                    lastName: 'Test',
                    temporaryPassword: password,
                },
            });
            expect(response.status()).toBe(201);
            const userId = (await response.json()).keycloakUserId as string;
            expect(userId).toBeTruthy();

            const temporaryLogin = await request.post(`${keycloakUrl}/realms/omnisync/protocol/openid-connect/token`, {
                form: { grant_type: 'password', client_id: 'omnisync-e2e', username, password },
            });
            expect(temporaryLogin.status()).toBe(400);

            // The test simulates completion of the password-update action.
            const reset = await request.put(`${keycloakUrl}/admin/realms/omnisync/users/${userId}/reset-password`, {
                headers: keycloakHeaders,
                data: { type: 'password', value: password, temporary: false },
            });
            expect(reset.status()).toBe(204);
            const roleMapping = await request.post(
                `${keycloakUrl}/admin/realms/omnisync/users/${userId}/role-mappings/realm`,
                { headers: keycloakHeaders, data: [managerRole] },
            );
            expect(roleMapping.status()).toBe(204);
            return { userId, username, password, accessToken: await token('omnisync', 'omnisync-e2e', username, password) };
        }

        const userA = await provisionUser(tenantA, 'alpha');
        const userB = await provisionUser(tenantB, 'beta');
        const headersA = { Authorization: `Bearer ${userA.accessToken}` };
        const headersB = { Authorization: `Bearer ${userB.accessToken}` };
        const product = { sku: `sku-${suffix}`, name: 'Notebook', description: 'Test', price: 2.5 };

        const identityOnly = await token('omnisync', 'omnisync-identity-only', 'test-platform-admin', platformPassword!);
        const identityOnlyHeaders = { Authorization: `Bearer ${identityOnly}` };
        expect((await request.get(`${identityUrl}/api/v1/tenants`, { headers: identityOnlyHeaders })).status()).toBe(200);
        expect((await request.get(`${catalogUrl}/api/v1/catalog/products`, { headers: identityOnlyHeaders })).status()).toBe(401);

        const catalogOnly = await token('omnisync', 'omnisync-catalog-only', userA.username, userA.password);
        const catalogOnlyHeaders = { Authorization: `Bearer ${catalogOnly}` };
        expect((await request.get(`${catalogUrl}/api/v1/catalog/products`, { headers: catalogOnlyHeaders })).status()).toBe(200);
        expect((await request.get(`${identityUrl}/api/v1/tenants`, { headers: catalogOnlyHeaders })).status()).toBe(401);

        const wrongAudience = await token('omnisync', 'omnisync-wrong-audience', userA.username, userA.password);
        const wrongHeaders = { Authorization: `Bearer ${wrongAudience}` };
        expect((await request.get(`${identityUrl}/api/v1/tenants`, { headers: wrongHeaders })).status()).toBe(401);
        expect((await request.get(`${catalogUrl}/api/v1/catalog/products`, { headers: wrongHeaders })).status()).toBe(401);

        async function createProduct(context: APIRequestContext, headers: Record<string, string>) {
            const response = await context.post(`${catalogUrl}/api/v1/catalog/products`, { headers, data: product });
            expect(response.status()).toBe(201);
            return (await response.json()).id as string;
        }

        const productA = await createProduct(request, headersA);
        const productB = await createProduct(request, headersB);
        const listA = await request.get(`${catalogUrl}/api/v1/catalog/products`, { headers: headersA });
        expect(listA.status()).toBe(200);
        expect((await listA.json()).map((item: { id: string }) => item.id)).toEqual([productA]);
        const listB = await request.get(`${catalogUrl}/api/v1/catalog/products`, { headers: headersB });
        expect(listB.status()).toBe(200);
        expect((await listB.json()).map((item: { id: string }) => item.id)).toEqual([productB]);

        for (const method of ['get', 'put', 'delete'] as const) {
            const response = await request[method](`${catalogUrl}/api/v1/catalog/products/${productA}`, {
                headers: headersB,
                ...(method === 'put' ? { data: product } : {}),
            });
            expect(response.status()).toBe(404);
        }
        const duplicate = await request.post(`${catalogUrl}/api/v1/catalog/products`, { headers: headersA, data: product });
        expect(duplicate.status()).toBe(409);
        const noTenant = await request.get(`${catalogUrl}/api/v1/catalog/products`, { headers: identityHeaders });
        expect(noTenant.status()).toBe(403);
        const tenantManagement = await request.get(`${identityUrl}/api/v1/tenants`, { headers: headersA });
        expect(tenantManagement.status()).toBe(403);

        const removeRole = await request.delete(
            `${keycloakUrl}/admin/realms/omnisync/users/${userB.userId}/role-mappings/realm`,
            { headers: keycloakHeaders, data: [managerRole] },
        );
        expect(removeRole.status()).toBe(204);
        const viewerToken = await token('omnisync', 'omnisync-e2e', userB.username, userB.password);
        const forbiddenWrite = await request.post(`${catalogUrl}/api/v1/catalog/products`, {
            headers: { Authorization: `Bearer ${viewerToken}` },
            data: { ...product, sku: `other-${suffix}` },
        });
        expect(forbiddenWrite.status()).toBe(403);

        const groups = await request.get(
            `${keycloakUrl}/admin/realms/omnisync/groups?search=tenant-${tenantB}`,
            { headers: keycloakHeaders },
        );
        expect(groups.status()).toBe(200);
        const matchingGroups = (await groups.json()).filter((group: { name: string }) => group.name === `tenant-${tenantB}`);
        expect(matchingGroups).toHaveLength(1);
        const join = await request.put(
            `${keycloakUrl}/admin/realms/omnisync/users/${userA.userId}/groups/${matchingGroups[0].id}`,
            { headers: keycloakHeaders },
        );
        expect(join.status()).toBe(204);
        const ambiguousToken = await token('omnisync', 'omnisync-e2e', userA.username, userA.password);
        const ambiguous = await request.get(`${catalogUrl}/api/v1/catalog/products`, {
            headers: { Authorization: `Bearer ${ambiguousToken}` },
        });
        expect(ambiguous.status()).toBe(403);

        const suspend = await request.delete(`${identityUrl}/api/v1/tenants/${tenantB}`, { headers: identityHeaders });
        expect(suspend.status()).toBe(204);
        const suspended = await request.get(`${catalogUrl}/api/v1/catalog/products`, { headers: headersB });
        expect(suspended.status()).toBe(403);
    });
});
