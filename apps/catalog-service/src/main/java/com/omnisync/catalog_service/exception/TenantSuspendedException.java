package com.omnisync.catalog_service.exception;

public class TenantSuspendedException extends RuntimeException {

    public TenantSuspendedException(String tenantId) {
        super("El tenant '%s' está suspendido y no puede modificar su catálogo".formatted(tenantId));
    }
}
