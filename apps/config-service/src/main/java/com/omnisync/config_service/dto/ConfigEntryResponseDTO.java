package com.omnisync.config_service.dto;

import java.time.Instant;

public record ConfigEntryResponseDTO(String key, String value, Instant updatedAt) {
}
