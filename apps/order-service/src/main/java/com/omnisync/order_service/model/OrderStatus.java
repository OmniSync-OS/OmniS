package com.omnisync.order_service.model;

/** PENDING is the only state an order can leave. */
public enum OrderStatus {
    PENDING,
    CONFIRMED,
    REJECTED,
    CANCELLED
}
