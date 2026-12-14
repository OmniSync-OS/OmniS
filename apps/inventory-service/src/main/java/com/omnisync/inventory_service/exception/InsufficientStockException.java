package com.omnisync.inventory_service.exception;

public class InsufficientStockException extends RuntimeException {

    public InsufficientStockException(String sku, String branchId) {
        super("El ajuste dejaría el stock del sku '%s' en la sucursal '%s' fuera del rango permitido"
                .formatted(sku, branchId));
    }
}
