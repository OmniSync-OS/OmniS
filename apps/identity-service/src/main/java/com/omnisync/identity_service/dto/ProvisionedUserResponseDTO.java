package com.omnisync.identity_service.dto;

import java.util.UUID;

public record ProvisionedUserResponseDTO(
        String keycloakUserId,
        String username,
        String email,
        UUID tenantId
) {
}
