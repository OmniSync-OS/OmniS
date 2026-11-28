package com.omnisync.catalog_service.dto;

import java.math.BigDecimal;

public record ProductResponseDTO(
        String id,
        String sku,
        String name,
        String description,
        BigDecimal price
) {
}
