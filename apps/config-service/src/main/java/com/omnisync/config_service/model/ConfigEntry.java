package com.omnisync.config_service.model;

import java.time.Instant;

public record ConfigEntry(String tenantId, String key, String value, Instant updatedAt) {
}
