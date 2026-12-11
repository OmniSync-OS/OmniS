package com.omnisync.catalog_service.tenant;

/**
 * Thrown when a request reaches the service layer without an unambiguous tenant
 * claim in its JWT — e.g. a token minted outside Identity's Keycloak group
 * mapper. Mapped to HTTP 403 by {@link com.omnisync.catalog_service.exception.GlobalControllerAdvice}.
 */
public class MissingTenantException extends RuntimeException {

    public MissingTenantException() {
        super("El token no identifica exactamente un tenant válido");
    }
}
