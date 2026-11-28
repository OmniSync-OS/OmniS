package com.omnisync.identity_service.service;

import com.omnisync.identity_service.dto.TenantRequestDTO;
import com.omnisync.identity_service.dto.TenantResponseDTO;
import com.omnisync.identity_service.exception.ResourceNotFoundException;
import com.omnisync.identity_service.exception.TenantProvisioningException;
import com.omnisync.identity_service.keycloak.KeycloakTenantProvisioningService;
import com.omnisync.identity_service.mapper.TenantMapper;
import com.omnisync.identity_service.model.Tenant;
import com.omnisync.identity_service.model.TenantStatus;
import com.omnisync.identity_service.repository.TenantRepository;
import com.omnisync.identity_service.service.impl.TenantServiceImpl;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class TenantServiceImplTest {

    @Mock
    private TenantRepository repository;

    @Mock
    private TenantMapper mapper;

    @Mock
    private KeycloakTenantProvisioningService keycloakService;

    @InjectMocks
    private TenantServiceImpl tenantService;

    private UUID tenantId;
    private Tenant tenant;

    @BeforeEach
    void setUp() {
        tenantId = UUID.randomUUID();
        tenant = Tenant.builder()
                .id(tenantId)
                .name("Papelería Central")
                .slug("papeleria-central")
                .status(TenantStatus.ACTIVE)
                .createdAt(Instant.now())
                .updatedAt(Instant.now())
                .build();
    }

    @Test
    void createTenant_provisionsKeycloakGroupAndPersistsGroupId() {
        TenantRequestDTO request = new TenantRequestDTO("Papelería Central", "papeleria-central");
        Tenant mappedTenant = Tenant.builder().name(request.name()).slug(request.slug()).build();

        when(repository.existsBySlug(request.slug())).thenReturn(false);
        when(mapper.toTenant(request)).thenReturn(mappedTenant);
        when(repository.save(mappedTenant)).thenReturn(tenant);
        when(keycloakService.createTenantGroup(tenant.getId(), tenant.getName())).thenReturn("kc-group-123");
        when(repository.save(tenant)).thenReturn(tenant);
        when(mapper.toTenantResponseDTO(tenant)).thenReturn(
                new TenantResponseDTO(tenant.getId(), tenant.getName(), tenant.getSlug(), tenant.getStatus(), tenant.getCreatedAt()));

        TenantResponseDTO response = tenantService.createTenant(request);

        assertThat(response.id()).isEqualTo(tenantId);
        assertThat(tenant.getKeycloakGroupId()).isEqualTo("kc-group-123");
        verify(keycloakService).createTenantGroup(tenantId, tenant.getName());
        verify(repository, times(2)).save(any(Tenant.class));
    }

    @Test
    void createTenant_rejectsDuplicateSlug() {
        TenantRequestDTO request = new TenantRequestDTO("Papelería Central", "papeleria-central");
        when(repository.existsBySlug(request.slug())).thenReturn(true);

        assertThatThrownBy(() -> tenantService.createTenant(request))
                .isInstanceOf(TenantProvisioningException.class)
                .hasMessageContaining("papeleria-central");

        verifyNoInteractions(keycloakService);
    }

    @Test
    void getTenantById_throwsWhenMissing() {
        when(repository.findById(tenantId)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> tenantService.getTenantById(tenantId))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void suspendTenant_updatesStatus() {
        when(repository.findById(tenantId)).thenReturn(Optional.of(tenant));

        tenantService.suspendTenant(tenantId);

        assertThat(tenant.getStatus()).isEqualTo(TenantStatus.SUSPENDED);
        verify(repository).save(tenant);
    }
}
