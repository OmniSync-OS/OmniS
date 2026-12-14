package com.omnisync.inventory_service.exception;

public class TenantSuspendedException extends RuntimeException {

    public TenantSuspendedException(String tenantId) {
        super("El tenant '%s' está suspendido y no puede usar el inventario".formatted(tenantId));
    }
}
