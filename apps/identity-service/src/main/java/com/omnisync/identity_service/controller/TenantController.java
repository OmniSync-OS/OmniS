package com.omnisync.identity_service.controller;

import com.omnisync.identity_service.dto.ProvisionUserRequestDTO;
import com.omnisync.identity_service.dto.ProvisionedUserResponseDTO;
import com.omnisync.identity_service.dto.TenantRequestDTO;
import com.omnisync.identity_service.dto.TenantResponseDTO;
import com.omnisync.identity_service.service.TenantService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/tenants")
@RequiredArgsConstructor
public class TenantController {

    private final TenantService tenantService;

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public TenantResponseDTO createTenant(@RequestBody @Valid TenantRequestDTO request) {
        return tenantService.createTenant(request);
    }

    @GetMapping
    public List<TenantResponseDTO> getAllTenants() {
        return tenantService.getAllTenants();
    }

    @GetMapping("/{id}")
    public TenantResponseDTO getTenantById(@PathVariable UUID id) {
        return tenantService.getTenantById(id);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void suspendTenant(@PathVariable UUID id) {
        tenantService.suspendTenant(id);
    }

    @PostMapping("/{id}/users")
    @ResponseStatus(HttpStatus.CREATED)
    public ProvisionedUserResponseDTO provisionUser(
            @PathVariable UUID id,
            @RequestBody @Valid ProvisionUserRequestDTO request) {
        return tenantService.provisionUser(id, request);
    }
}
