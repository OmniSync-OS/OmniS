package com.omnisync.catalog_service.tenant;

/**
 * Holds the current request's tenant id, extracted from the {@code tenant_id}
 * claim of the validated JWT (see {@link TenantContextFilter}). Every
 * repository/service call in Catalog must go through this context instead of
 * trusting a tenant id supplied by the client, so one papelería chain can
 * never read or write another tenant's catalog.
 */
public final class TenantContext {

    private static final ThreadLocal<String> CURRENT_TENANT = new ThreadLocal<>();

    private TenantContext() {
    }

    public static void setTenantId(String tenantId) {
        CURRENT_TENANT.set(tenantId);
    }

    public static String getTenantId() {
        String tenantId = CURRENT_TENANT.get();
        if (tenantId == null) {
            throw new MissingTenantException();
        }
        return tenantId;
    }

    public static void clear() {
        CURRENT_TENANT.remove();
    }
}
