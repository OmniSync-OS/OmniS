package com.omnisync.identity_service.controller;

import com.omnisync.identity_service.dto.TenantStatusDTO;
import com.omnisync.identity_service.service.TenantService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * East-west endpoint consumed by sibling microservices (e.g. Catalog) to
 * cheaply check whether a tenant is still active. Never routed through the
 * public AWS API Gateway; see {@link com.omnisync.identity_service.config.InternalApiKeyFilter}.
 */
@RestController
@RequestMapping("/internal/v1/tenants")
@RequiredArgsConstructor
public class InternalTenantController {

    private final TenantService tenantService;

    @GetMapping("/{id}/status")
    public TenantStatusDTO getTenantStatus(@PathVariable UUID id) {
        return tenantService.getTenantStatus(id);
    }
}
