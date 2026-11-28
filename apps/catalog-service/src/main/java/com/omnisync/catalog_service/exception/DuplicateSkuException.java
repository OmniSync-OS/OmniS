package com.omnisync.catalog_service.exception;

public class DuplicateSkuException extends RuntimeException {

    public DuplicateSkuException(String sku) {
        super("Ya existe un producto con el SKU '%s' para este tenant".formatted(sku));
    }
}
