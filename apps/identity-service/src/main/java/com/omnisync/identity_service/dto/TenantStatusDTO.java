package com.omnisync.identity_service.dto;

import com.omnisync.identity_service.model.TenantStatus;

import java.util.UUID;

public record TenantStatusDTO(UUID id, TenantStatus status) {
}
