package com.omnisync.identity_service.dto;

import com.omnisync.identity_service.model.TenantStatus;

import java.time.Instant;
import java.util.UUID;

public record TenantResponseDTO(
        UUID id,
        String name,
        String slug,
        TenantStatus status,
        Instant createdAt
) {
}
