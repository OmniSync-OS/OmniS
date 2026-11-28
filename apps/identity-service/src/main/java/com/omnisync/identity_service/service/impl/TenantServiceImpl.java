package com.omnisync.identity_service.service.impl;

import com.omnisync.identity_service.dto.ProvisionUserRequestDTO;
import com.omnisync.identity_service.dto.ProvisionedUserResponseDTO;
import com.omnisync.identity_service.dto.TenantRequestDTO;
import com.omnisync.identity_service.dto.TenantResponseDTO;
import com.omnisync.identity_service.dto.TenantStatusDTO;
import com.omnisync.identity_service.exception.ResourceNotFoundException;
import com.omnisync.identity_service.exception.TenantProvisioningException;
import com.omnisync.identity_service.keycloak.KeycloakTenantProvisioningService;
import com.omnisync.identity_service.mapper.TenantMapper;
import com.omnisync.identity_service.model.Tenant;
import com.omnisync.identity_service.model.TenantStatus;
import com.omnisync.identity_service.repository.TenantRepository;
import com.omnisync.identity_service.service.TenantService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class TenantServiceImpl implements TenantService {

    private final TenantRepository repository;
    private final TenantMapper mapper;
    private final KeycloakTenantProvisioningService keycloakService;

    @Override
    @Transactional
    public TenantResponseDTO createTenant(TenantRequestDTO request) {
        if (repository.existsBySlug(request.slug())) {
            throw new TenantProvisioningException(
                    "Ya existe un tenant con el slug '%s'".formatted(request.slug()));
        }

        Tenant tenant = mapper.toTenant(request);
        Tenant saved = repository.save(tenant);

        String keycloakGroupId = keycloakService.createTenantGroup(saved.getId(), saved.getName());
        saved.setKeycloakGroupId(keycloakGroupId);
        Tenant updated = repository.save(saved);

        log.info("Tenant '{}' creado (id={}, keycloakGroupId={})",
                updated.getName(), updated.getId(), keycloakGroupId);

        return mapper.toTenantResponseDTO(updated);
    }

    @Override
    public List<TenantResponseDTO> getAllTenants() {
        return repository.findAll().stream()
                .map(mapper::toTenantResponseDTO)
                .toList();
    }

    @Override
    public TenantResponseDTO getTenantById(UUID id) {
        return mapper.toTenantResponseDTO(findTenantOrThrow(id));
    }

    @Override
    public TenantStatusDTO getTenantStatus(UUID id) {
        Tenant tenant = findTenantOrThrow(id);
        return new TenantStatusDTO(tenant.getId(), tenant.getStatus());
    }

    @Override
    @Transactional
    public void suspendTenant(UUID id) {
        Tenant tenant = findTenantOrThrow(id);
        tenant.setStatus(TenantStatus.SUSPENDED);
        repository.save(tenant);
        log.info("Tenant '{}' (id={}) suspendido", tenant.getName(), tenant.getId());
    }

    @Override
    public ProvisionedUserResponseDTO provisionUser(UUID tenantId, ProvisionUserRequestDTO request) {
        Tenant tenant = findTenantOrThrow(tenantId);

        if (tenant.getStatus() == TenantStatus.SUSPENDED) {
            throw new TenantProvisioningException(
                    "No se pueden aprovisionar usuarios para un tenant suspendido");
        }

        String keycloakUserId = keycloakService.provisionUser(tenant.getKeycloakGroupId(), request);

        log.info("Usuario '{}' aprovisionado para tenant '{}'", request.username(), tenant.getName());

        return new ProvisionedUserResponseDTO(
                keycloakUserId, request.username(), request.email(), tenant.getId());
    }

    private Tenant findTenantOrThrow(UUID id) {
        return repository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Tenant", "id", id));
    }
}
