# k6 load tests

Smoke/load scripts for the OmniSync OS microservices. Each targets the
Spring Boot Actuator `/actuator/health` endpoint (always unauthenticated)
to validate availability under load; authenticated business-flow scenarios
will be added once a disposable Keycloak test realm is automated for CI.

## Running locally

```powershell
# Start the service under test first (e.g. ./gradlew :apps:identity-service:bootRun)
k6 run k6/identity-service-smoke.js
k6 run k6/catalog-service-smoke.js

# Point at a different environment:
$env:BASE_URL = "https://dev.omnisync.example.com"
k6 run k6/catalog-service-smoke.js
```

These same scripts run in `.github/workflows/ci.yml` (`k6-smoke-identity`
and `k6-smoke-catalog` jobs) against a freshly built jar for every change
under the corresponding `apps/<service>` path.
