package com.omnisync.inventory_service.tenant;

/**
 * Thrown when a request reaches the service layer without exactly one valid
 * tenant group in its JWT. Mapped to HTTP 403.
 */
public class MissingTenantException extends RuntimeException {

    public MissingTenantException() {
        super("El token no identifica exactamente un tenant válido");
    }
}
