package com.omnisync.config_service.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record ConfigValueRequestDTO(
        @NotNull(message = "El valor es obligatorio")
        @Size(max = 4096, message = "El valor no puede superar 4096 caracteres")
        String value) {
}
