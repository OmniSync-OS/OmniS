package com.omnisync.catalog_service.client;

public record TenantStatusResponse(String id, String status) {

    public boolean isActive() {
        return "ACTIVE".equalsIgnoreCase(status);
    }
}
