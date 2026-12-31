package com.omnisync.order_service.model;

/**
 * PENDING can be cancelled or claimed for confirmation. CONFIRMING means stock
 * is being discounted; an order left there needs a manual stock review.
 */
public enum OrderStatus {
    PENDING,
    CONFIRMING,
    CONFIRMED,
    REJECTED,
    CANCELLED
}
