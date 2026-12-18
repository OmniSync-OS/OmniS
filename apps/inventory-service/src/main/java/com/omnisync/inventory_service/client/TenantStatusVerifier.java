package com.omnisync.inventory_service.client;

import com.omnisync.inventory_service.exception.IdentityUnavailableException;
import com.omnisync.inventory_service.exception.TenantSuspendedException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Fails closed: access requires Identity to confirm the tenant is active.
 */
@Component
@RequiredArgsConstructor
public class TenantStatusVerifier {

    private final IdentityClient identityClient;

    public void requireActive(String tenantId) {
        TenantStatusResponse status = identityClient.checkTenantStatus(tenantId)
                .orElseThrow(IdentityUnavailableException::new);
        if (!tenantId.equals(status.id()) || status.status() == null) {
            throw new IdentityUnavailableException();
        }
        if (!status.isActive()) {
            throw new TenantSuspendedException(tenantId);
        }
    }
}
