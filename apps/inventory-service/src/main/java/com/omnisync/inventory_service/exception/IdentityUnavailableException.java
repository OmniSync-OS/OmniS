package com.omnisync.inventory_service.exception;

public class IdentityUnavailableException extends RuntimeException {

    public IdentityUnavailableException() {
        super("No se pudo verificar el estado del tenant en Identity");
    }
}
