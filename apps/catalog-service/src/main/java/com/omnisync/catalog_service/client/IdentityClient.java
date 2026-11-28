package com.omnisync.catalog_service.client;

import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.Optional;

/**
 * Looks up a tenant's status in Identity before letting a tenant mutate its
 * catalog. Wrapped with a Resilience4j circuit breaker + retry (config in
 * application.yaml under {@code resilience4j.*}): Identity being briefly
 * unreachable must not take Catalog down with it. When the breaker is open
 * or the call fails, {@link #checkTenantStatus} degrades to
 * {@link Optional#empty()} ("unknown") instead of propagating the error, and
 * callers explicitly decide whether to fail-open or fail-closed.
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class IdentityClient {

    private final RestClient identityRestClient;

    @CircuitBreaker(name = "identity-service", fallbackMethod = "tenantStatusUnknownFallback")
    @Retry(name = "identity-service")
    public Optional<TenantStatusResponse> checkTenantStatus(String tenantId) {
        TenantStatusResponse response = identityRestClient.get()
                .uri("/internal/v1/tenants/{id}/status", tenantId)
                .retrieve()
                .body(TenantStatusResponse.class);
        return Optional.ofNullable(response);
    }

    @SuppressWarnings("unused")
    private Optional<TenantStatusResponse> tenantStatusUnknownFallback(String tenantId, Throwable throwable) {
        log.warn("No se pudo verificar el estado del tenant {} en Identity ({}). " +
                        "Se continúa de forma best-effort (fail-open) hasta que el circuito se recupere.",
                tenantId, throwable.toString());
        return Optional.empty();
    }
}
