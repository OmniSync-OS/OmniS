package com.omnisync.order_service.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.util.List;

public record OrderRequestDTO(
        @NotNull(message = "La sucursal es obligatoria")
        @Pattern(regexp = OrderLineRequestDTO.IDENTIFIER, message = "Sucursal no válida")
        String branchId,
        @NotEmpty(message = "El pedido necesita al menos una línea")
        @Size(max = 100, message = "El pedido admite hasta 100 líneas")
        List<@NotNull @Valid OrderLineRequestDTO> lines) {
}
