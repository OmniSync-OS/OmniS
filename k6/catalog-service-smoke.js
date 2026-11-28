import http from 'k6/http';
import { check, sleep } from 'k6';

// Smoke/load test for the Catalog service's public health endpoint.
// NOTE: this validates availability under load, not the authenticated
// multi-tenant catalog CRUD flows yet (those need a disposable Keycloak
// test realm to be provisioned in CI — tracked as follow-up work).
const BASE_URL = __ENV.BASE_URL || 'http://localhost:8084';

export const options = {
    scenarios: {
        smoke: {
            executor: 'ramping-vus',
            startVUs: 0,
            stages: [
                { duration: '10s', target: 5 },
                { duration: '20s', target: 20 },
                { duration: '10s', target: 0 },
            ],
        },
    },
    thresholds: {
        http_req_failed: ['rate<0.01'],
        http_req_duration: ['p(95)<500'],
    },
};

export default function () {
    const res = http.get(`${BASE_URL}/actuator/health`);
    check(res, {
        'status is 200': (r) => r.status === 200,
        'reports UP': (r) => r.json('status') === 'UP',
    });
    sleep(1);
}
