package com.omnisync.catalog_service.client;

import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.Optional;

/**
 * Looks up a tenant's status in Identity with a circuit breaker and retry.
 * An unknown status must not authorize access to the catalog.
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
                        "Se rechazará el acceso hasta que pueda verificarse el estado.",
                tenantId, throwable.toString());
        return Optional.empty();
    }
}
