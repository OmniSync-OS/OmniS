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

- With `KEYCLOAK_E2E_ENABLED=true`, CI creates a disposable Keycloak realm,
  provisions two tenants and users through Identity, and checks Catalog
  isolation, audience validation, duplicate SKU handling, ambiguous memberships
  and suspension.
- The test resets temporary passwords and assigns catalog roles through the
  Keycloak admin API to simulate onboarding; it does not test the interactive
  password-change flow or production realm configuration.

The test realm and its credentials are for CI only. They are not a production
Keycloak configuration. The authenticated test is skipped unless explicitly
enabled and the disposable realm is configured with `setup-keycloak.mjs`.
