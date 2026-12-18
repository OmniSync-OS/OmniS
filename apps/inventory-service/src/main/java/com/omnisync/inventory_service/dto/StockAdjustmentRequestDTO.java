package com.omnisync.inventory_service.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

public record StockAdjustmentRequestDTO(
        @NotNull(message = "El ajuste es obligatorio")
        @Min(value = -1_000_000, message = "El ajuste mínimo es -1000000")
        @Max(value = 1_000_000, message = "El ajuste máximo es 1000000")
        Integer delta) {
}
