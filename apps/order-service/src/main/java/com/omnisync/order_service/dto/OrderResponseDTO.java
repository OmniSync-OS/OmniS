package com.omnisync.order_service.dto;

import com.omnisync.order_service.model.CustomerOrder;
import com.omnisync.order_service.model.OrderStatus;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record OrderResponseDTO(UUID id, String branchId, OrderStatus status, BigDecimal total,
                               Instant createdAt, Instant updatedAt, List<Line> lines) {

    public record Line(String sku, int quantity, BigDecimal unitPrice) {
    }

    public static OrderResponseDTO from(CustomerOrder order) {
        return new OrderResponseDTO(order.getId(), order.getBranchId(), order.getStatus(), order.getTotal(),
                order.getCreatedAt(), order.getUpdatedAt(), order.getLines().stream()
                        .map(line -> new Line(line.getSku(), line.getQuantity(), line.getUnitPrice()))
                        .toList());
    }
}
