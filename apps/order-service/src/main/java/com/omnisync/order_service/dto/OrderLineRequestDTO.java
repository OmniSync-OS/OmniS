package com.omnisync.order_service.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

import java.math.BigDecimal;

public record OrderLineRequestDTO(
        @NotNull(message = "El sku es obligatorio")
        @Pattern(regexp = IDENTIFIER, message = "Sku no válido")
        String sku,
        @NotNull(message = "La cantidad es obligatoria")
        @Min(value = 1, message = "La cantidad mínima es 1")
        @Max(value = 10_000, message = "La cantidad máxima es 10000")
        Integer quantity,
        @NotNull(message = "El precio es obligatorio")
        @DecimalMin(value = "0.00", message = "El precio no puede ser negativo")
        @Digits(integer = 7, fraction = 2, message = "Precio no válido")
        BigDecimal unitPrice) {

    /** Same identifier format Inventory accepts. */
    static final String IDENTIFIER = "^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$";
}
