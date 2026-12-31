package com.omnisync.order_service.model;

import jakarta.persistence.CollectionTable;
import jakarta.persistence.Column;
import jakarta.persistence.ElementCollection;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.OrderColumn;
import jakarta.persistence.Table;
import jakarta.persistence.Version;
import lombok.AccessLevel;
import lombok.Getter;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "t_order")
@Getter
@NoArgsConstructor(access = AccessLevel.PROTECTED)
public class CustomerOrder {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    /** Guards against confirming and cancelling the same order at once. */
    @Version
    private long version;

    @Column(name = "tenant_id", nullable = false, updatable = false, length = 36)
    private String tenantId;

    @Column(name = "branch_id", nullable = false, updatable = false, length = 64)
    private String branchId;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private OrderStatus status;

    @Column(name = "total", nullable = false, precision = 14, scale = 2)
    private BigDecimal total;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @ElementCollection
    @CollectionTable(name = "t_order_line", joinColumns = @JoinColumn(name = "order_id"))
    @OrderColumn(name = "line_number")
    private List<OrderLine> lines = new ArrayList<>();

    public static CustomerOrder pending(String tenantId, String branchId, List<OrderLine> lines, Instant now) {
        if (lines == null || lines.isEmpty()) {
            throw new IllegalArgumentException("El pedido necesita al menos una línea");
        }
        CustomerOrder order = new CustomerOrder();
        order.tenantId = tenantId;
        order.branchId = branchId;
        order.status = OrderStatus.PENDING;
        order.lines.addAll(lines);
        order.total = lines.stream().map(OrderLine::subtotal).reduce(BigDecimal.ZERO, BigDecimal::add);
        order.createdAt = now;
        order.updatedAt = now;
        return order;
    }

    /** Claims the order so only one request can discount its stock. */
    public void startConfirmation(Instant now) {
        move(OrderStatus.PENDING, OrderStatus.CONFIRMING, now);
    }

    public void confirm(Instant now) {
        move(OrderStatus.CONFIRMING, OrderStatus.CONFIRMED, now);
    }

    public void reject(Instant now) {
        move(OrderStatus.CONFIRMING, OrderStatus.REJECTED, now);
    }

    /** Returns a claimed order to PENDING when no stock was discounted. */
    public void release(Instant now) {
        move(OrderStatus.CONFIRMING, OrderStatus.PENDING, now);
    }

    public void cancel(Instant now) {
        move(OrderStatus.PENDING, OrderStatus.CANCELLED, now);
    }

    private void move(OrderStatus expected, OrderStatus next, Instant now) {
        if (status != expected) {
            throw new IllegalStateException("El pedido en estado %s no puede pasar a %s".formatted(status, next));
        }
        status = next;
        updatedAt = now;
    }
}
