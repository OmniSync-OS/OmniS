package com.omnisync.config_service.service.impl;

import com.omnisync.config_service.client.TenantStatusVerifier;
import com.omnisync.config_service.dto.ConfigValueRequestDTO;
import com.omnisync.config_service.exception.InvalidInputException;
import com.omnisync.config_service.exception.ResourceNotFoundException;
import com.omnisync.config_service.exception.TenantSuspendedException;
import com.omnisync.config_service.model.ConfigEntry;
import com.omnisync.config_service.repository.ConfigRepository;
import com.omnisync.config_service.tenant.TenantContext;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class ConfigServiceImplTest {

    private static final String TENANT_ID = "cbd97c70-f56c-40ee-bb9f-8db0df5a4be5";

    @Mock
    private ConfigRepository repository;
    @Mock
    private TenantStatusVerifier tenantStatusVerifier;
    @InjectMocks
    private ConfigServiceImpl service;

    @BeforeEach
    void setTenant() {
        TenantContext.setTenantId(TENANT_ID);
    }

    @AfterEach
    void clearTenant() {
        TenantContext.clear();
    }

    @Test
    void storesSettingsUsingOnlyTheTokenTenant() {
        var response = service.put("feature.pos-offline", new ConfigValueRequestDTO("true"));

        ArgumentCaptor<ConfigEntry> saved = ArgumentCaptor.forClass(ConfigEntry.class);
        verify(repository).save(saved.capture());
        assertThat(saved.getValue().tenantId()).isEqualTo(TENANT_ID);
        assertThat(saved.getValue().key()).isEqualTo("feature.pos-offline");
        assertThat(response.value()).isEqualTo("true");
    }

    @Test
    void rejectsInvalidKeysBeforeCallingIdentityOrStorage() {
        for (String key : new String[]{"UPPER", "-start", "with space", "a/b", "x".repeat(129), null}) {
            assertThatThrownBy(() -> service.get(key)).isInstanceOf(InvalidInputException.class);
        }
        verifyNoInteractions(repository, tenantStatusVerifier);
    }

    @Test
    void doesNotTouchStorageWhenTheTenantIsSuspended() {
        doThrow(new TenantSuspendedException(TENANT_ID)).when(tenantStatusVerifier).requireActive(TENANT_ID);

        assertThatThrownBy(() -> service.put("valid-key", new ConfigValueRequestDTO("x")))
                .isInstanceOf(TenantSuspendedException.class);
        verify(repository, never()).save(any());
    }

    @Test
    void reportsMissingSettingsOnReadAndDelete() {
        when(repository.find(TENANT_ID, "missing")).thenReturn(Optional.empty());
        when(repository.delete(TENANT_ID, "missing")).thenReturn(false);

        assertThatThrownBy(() -> service.get("missing")).isInstanceOf(ResourceNotFoundException.class);
        assertThatThrownBy(() -> service.delete("missing")).isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void returnsStoredSettings() {
        Instant now = Instant.now();
        when(repository.find(TENANT_ID, "currency")).thenReturn(Optional.of(new ConfigEntry(TENANT_ID, "currency", "USD", now)));

        var response = service.get("currency");

        assertThat(response.value()).isEqualTo("USD");
        assertThat(response.updatedAt()).isEqualTo(now);
    }
}
