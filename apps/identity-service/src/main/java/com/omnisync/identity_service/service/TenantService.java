package com.omnisync.identity_service.service;

import com.omnisync.identity_service.dto.ProvisionUserRequestDTO;
import com.omnisync.identity_service.dto.ProvisionedUserResponseDTO;
import com.omnisync.identity_service.dto.TenantRequestDTO;
import com.omnisync.identity_service.dto.TenantResponseDTO;
import com.omnisync.identity_service.dto.TenantStatusDTO;

import java.util.List;
import java.util.UUID;

public interface TenantService {

    TenantResponseDTO createTenant(TenantRequestDTO request);

    List<TenantResponseDTO> getAllTenants();

    TenantResponseDTO getTenantById(UUID id);

    TenantStatusDTO getTenantStatus(UUID id);

    void suspendTenant(UUID id);

    ProvisionedUserResponseDTO provisionUser(UUID tenantId, ProvisionUserRequestDTO request);
}
