package com.omnisync.inventory_service.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

public record StockQuantityRequestDTO(
        @NotNull(message = "La cantidad es obligatoria")
        @Min(value = 0, message = "La cantidad no puede ser negativa")
        @Max(value = 1_000_000_000, message = "La cantidad máxima es 1000000000")
        Integer quantity) {
}
