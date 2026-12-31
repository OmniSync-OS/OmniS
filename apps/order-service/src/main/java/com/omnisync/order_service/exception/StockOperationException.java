package com.omnisync.order_service.exception;

import lombok.Getter;

/** A stock change in Inventory that did not succeed. */
@Getter
public class StockOperationException extends RuntimeException {

    public enum Reason {
        /** Inventory refused: not enough stock or unknown item. Nothing changed. */
        REJECTED,
        /** The caller may not change stock. Nothing changed. */
        DENIED,
        /** The request never reached Inventory. Nothing changed. */
        UNREACHABLE,
        /** No reliable answer: the change may or may not have been applied. */
        UNKNOWN
    }

    private final Reason reason;

    public StockOperationException(Reason reason, String message, Throwable cause) {
        super(message, cause);
        this.reason = reason;
    }
}
