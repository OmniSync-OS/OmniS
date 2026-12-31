package com.omnisync.order_service.service;

import com.omnisync.order_service.client.InventoryClient;
import com.omnisync.order_service.client.TenantStatusVerifier;
import com.omnisync.order_service.exception.StockOperationException;
import com.omnisync.order_service.exception.StockOperationException.Reason;
import com.omnisync.order_service.model.CustomerOrder;
import com.omnisync.order_service.model.OrderLine;
import com.omnisync.order_service.model.OrderStatus;
import com.omnisync.order_service.repository.OrderRepository;
import com.omnisync.order_service.tenant.TenantContext;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.support.TransactionOperations;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

class OrderConfirmationServiceTest {

    private final OrderRepository repository = mock(OrderRepository.class);
    private final InventoryClient inventory = mock(InventoryClient.class);
    private final OrderConfirmationService service = new OrderConfirmationService(
            repository, mock(TenantStatusVerifier.class), inventory, TransactionOperations.withoutTransaction());
    private final UUID id = UUID.randomUUID();
    private final CustomerOrder order = CustomerOrder.pending("tenant", "main", List.of(
            new OrderLine("PEN-01", 3, BigDecimal.ONE),
            new OrderLine("NOTE-01", 2, BigDecimal.ONE)), Instant.now());

    @BeforeEach
    void setUp() {
        TenantContext.setTenantId("tenant");
        when(repository.findByIdAndTenantId(id, "tenant")).thenReturn(Optional.of(order));
        when(repository.saveAndFlush(any())).thenAnswer(call -> call.getArgument(0));
    }

    @AfterEach
    void tearDown() {
        TenantContext.clear();
    }

    private void secondLineFails(Reason reason) {
        doThrow(new StockOperationException(reason, "fallo", null))
                .when(inventory).adjust("token", "main", "NOTE-01", -2);
    }

    @Test
    void discountsEveryLineAndConfirms() {
        assertThat(service.confirm(id, "token").status()).isEqualTo(OrderStatus.CONFIRMED);

        verify(inventory).adjust("token", "main", "PEN-01", -3);
        verify(inventory).adjust("token", "main", "NOTE-01", -2);
    }

    @Test
    void aRejectedLineRestoresTheOthersAndRejectsTheOrder() {
        secondLineFails(Reason.REJECTED);

        assertThatThrownBy(() -> service.confirm(id, "token")).isInstanceOf(StockOperationException.class);

        verify(inventory).adjust("token", "main", "PEN-01", 3);
        assertThat(order.getStatus()).isEqualTo(OrderStatus.REJECTED);
    }

    @Test
    void aDeniedOrUnreachableCallReturnsTheOrderToPending() {
        secondLineFails(Reason.DENIED);

        assertThatThrownBy(() -> service.confirm(id, "token")).isInstanceOf(StockOperationException.class);

        assertThat(order.getStatus()).isEqualTo(OrderStatus.PENDING);
    }

    @Test
    void anUnknownOutcomeKeepsTheOrderForReview() {
        secondLineFails(Reason.UNKNOWN);

        assertThatThrownBy(() -> service.confirm(id, "token")).isInstanceOf(StockOperationException.class);

        verify(inventory).adjust("token", "main", "PEN-01", 3);
        assertThat(order.getStatus()).isEqualTo(OrderStatus.CONFIRMING);
    }

    @Test
    void anOrderAlreadyClaimedDoesNotTouchStock() {
        order.startConfirmation(Instant.now());

        assertThatThrownBy(() -> service.confirm(id, "token")).isInstanceOf(IllegalStateException.class);

        verifyNoMoreInteractions(inventory);
    }
}
