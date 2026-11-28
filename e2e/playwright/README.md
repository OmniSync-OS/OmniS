# Playwright functional/E2E API tests

Targets the REST APIs of Identity and Catalog directly (there is no web
console yet, so these are API-level tests via Playwright's `request`
fixture, not browser UI tests).

## Running locally

```powershell
cd e2e/playwright
npm install
npx playwright install --with-deps chromium

# Start both services first, then:
$env:IDENTITY_BASE_URL = "http://localhost:8083"
$env:CATALOG_BASE_URL = "http://localhost:8084"
npx playwright test
```

Runs in CI as the `playwright-e2e` job in `.github/workflows/ci.yml`,
after both services pass their unit/integration tests and k6 smoke tests.

## Current coverage

- Health endpoints respond `200 { "status": "UP" }`.
- Business endpoints reject unauthenticated requests with `401`.

Authenticated flows (tenant provisioning, multi-tenant catalog CRUD) will
be added once a disposable Keycloak test realm is automated for CI.
