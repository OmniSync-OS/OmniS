package com.omnisync.order_service.model;

import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class CustomerOrderTest {

    private final Instant now = Instant.parse("2027-01-01T00:00:00Z");

    private CustomerOrder order() {
        return CustomerOrder.pending("tenant", "main", List.of(
                new OrderLine("PEN-01", 3, new BigDecimal("0.50")),
                new OrderLine("NOTE-01", 2, new BigDecimal("2.25"))), now);
    }

    @Test
    void newOrderIsPendingAndAddsUpItsLines() {
        CustomerOrder order = order();

        assertThat(order.getStatus()).isEqualTo(OrderStatus.PENDING);
        assertThat(order.getTotal()).isEqualByComparingTo("6.00");
    }

    @Test
    void onlyAPendingOrderCanChangeState() {
        CustomerOrder order = order();
        order.startConfirmation(now);
        order.confirm(now.plusSeconds(1));

        assertThatThrownBy(() -> order.cancel(now)).isInstanceOf(IllegalStateException.class);
        assertThat(order.getStatus()).isEqualTo(OrderStatus.CONFIRMED);
    }

    @Test
    void invalidOrdersAreRejected() {
        assertThatThrownBy(() -> CustomerOrder.pending("tenant", "main", List.of(), now))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> new OrderLine("PEN-01", 0, BigDecimal.ONE))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> new OrderLine("PEN-01", 1, new BigDecimal("-1")))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
