import { test, expect } from '@playwright/test';

const IDENTITY_BASE_URL = process.env.IDENTITY_BASE_URL || 'http://localhost:8083';
const CATALOG_BASE_URL = process.env.CATALOG_BASE_URL || 'http://localhost:8084';

test.describe('Health endpoints', () => {
    test('identity-service reports UP', async ({ request }) => {
        const response = await request.get(`${IDENTITY_BASE_URL}/actuator/health`);
        expect(response.status()).toBe(200);
        expect((await response.json()).status).toBe('UP');
    });

    test('catalog-service reports UP', async ({ request }) => {
        const response = await request.get(`${CATALOG_BASE_URL}/actuator/health`);
        expect(response.status()).toBe(200);
        expect((await response.json()).status).toBe('UP');
    });
});
