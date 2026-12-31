package com.omnisync.order_service.exception;

public class TenantSuspendedException extends RuntimeException {

    public TenantSuspendedException(String tenantId) {
        super("El tenant '%s' está suspendido y no puede usar los pedidos".formatted(tenantId));
    }
}
