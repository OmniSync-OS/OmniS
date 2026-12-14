package com.omnisync.inventory_service.dto;

import java.time.Instant;

public record StockResponseDTO(String branchId, String sku, int quantity, Instant updatedAt) {
}
