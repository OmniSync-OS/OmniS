package com.omnisync.config_service.service.impl;

import com.omnisync.config_service.client.TenantStatusVerifier;
import com.omnisync.config_service.dto.ConfigEntryResponseDTO;
import com.omnisync.config_service.dto.ConfigValueRequestDTO;
import com.omnisync.config_service.exception.InvalidInputException;
import com.omnisync.config_service.exception.ResourceNotFoundException;
import com.omnisync.config_service.model.ConfigEntry;
import com.omnisync.config_service.repository.ConfigRepository;
import com.omnisync.config_service.service.ConfigService;
import com.omnisync.config_service.tenant.TenantContext;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.time.Instant;
import java.util.List;
import java.util.regex.Pattern;

/**
 * Every operation is scoped to {@link TenantContext#getTenantId()} and requires
 * an active tenant confirmed by Identity.
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class ConfigServiceImpl implements ConfigService {

    private static final Pattern KEY = Pattern.compile("^[a-z0-9][a-z0-9._-]{0,127}$");

    private final ConfigRepository repository;
    private final TenantStatusVerifier tenantStatusVerifier;

    @Override
    public List<ConfigEntryResponseDTO> list() {
        String tenantId = activeTenant();
        return repository.findAll(tenantId).stream().map(this::toResponse).toList();
    }

    @Override
    public ConfigEntryResponseDTO get(String key) {
        validateKey(key);
        String tenantId = activeTenant();
        return repository.find(tenantId, key)
                .map(this::toResponse)
                .orElseThrow(() -> new ResourceNotFoundException("Configuración", "key", key));
    }

    @Override
    public ConfigEntryResponseDTO put(String key, ConfigValueRequestDTO request) {
        validateKey(key);
        String tenantId = activeTenant();
        ConfigEntry entry = new ConfigEntry(tenantId, key, request.value(), Instant.now());
        repository.save(entry);
        log.info("Configuración '{}' guardada para tenant {}", key, tenantId);
        return toResponse(entry);
    }

    @Override
    public void delete(String key) {
        validateKey(key);
        String tenantId = activeTenant();
        if (!repository.delete(tenantId, key)) {
            throw new ResourceNotFoundException("Configuración", "key", key);
        }
        log.info("Configuración '{}' eliminada para tenant {}", key, tenantId);
    }

    private String activeTenant() {
        String tenantId = TenantContext.getTenantId();
        tenantStatusVerifier.requireActive(tenantId);
        return tenantId;
    }

    private void validateKey(String key) {
        if (key == null || !KEY.matcher(key).matches()) {
            throw new InvalidInputException(
                    "La clave debe usar minúsculas, dígitos, '.', '_' o '-' y tener hasta 128 caracteres");
        }
    }

    private ConfigEntryResponseDTO toResponse(ConfigEntry entry) {
        return new ConfigEntryResponseDTO(entry.key(), entry.value(), entry.updatedAt());
    }
}
