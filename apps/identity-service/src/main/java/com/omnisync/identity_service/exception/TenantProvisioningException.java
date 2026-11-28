package com.omnisync.identity_service.exception;

/**
 * Raised when the Keycloak Admin API rejects or fails a tenant/user
 * provisioning call (duplicate slug, group creation failure, etc.).
 */
public class TenantProvisioningException extends RuntimeException {

    public TenantProvisioningException(String message) {
        super(message);
    }

    public TenantProvisioningException(String message, Throwable cause) {
        super(message, cause);
    }
}
