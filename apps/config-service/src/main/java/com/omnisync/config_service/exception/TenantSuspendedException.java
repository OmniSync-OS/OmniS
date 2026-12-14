package com.omnisync.config_service.exception;

public class TenantSuspendedException extends RuntimeException {

    public TenantSuspendedException(String tenantId) {
        super("El tenant '%s' está suspendido y no puede usar la configuración".formatted(tenantId));
    }
}
