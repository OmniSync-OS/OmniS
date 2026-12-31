package com.omnisync.order_service.service;

import com.omnisync.order_service.client.InventoryClient;
import com.omnisync.order_service.client.TenantStatusVerifier;
import com.omnisync.order_service.dto.OrderResponseDTO;
import com.omnisync.order_service.exception.ResourceNotFoundException;
import com.omnisync.order_service.exception.StockOperationException;
import com.omnisync.order_service.exception.StockOperationException.Reason;
import com.omnisync.order_service.model.CustomerOrder;
import com.omnisync.order_service.model.OrderLine;
import com.omnisync.order_service.repository.OrderRepository;
import com.omnisync.order_service.tenant.TenantContext;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionOperations;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.function.BiConsumer;

/**
 * Confirms an order by discounting each line in Inventory. The order is first
 * claimed (CONFIRMING) in its own transaction, so concurrent confirmations
 * cannot discount twice, and no database transaction stays open during the
 * remote calls. If a line fails, the ones already discounted are restored.
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class OrderConfirmationService {

    private final OrderRepository repository;
    private final TenantStatusVerifier tenantStatusVerifier;
    private final InventoryClient inventoryClient;
    private final TransactionOperations transactions;

    private record Claim(String branchId, List<OrderLine> lines) {
    }

    public OrderResponseDTO confirm(UUID id, String token) {
        String tenantId = TenantContext.getTenantId();
        tenantStatusVerifier.requireActive(tenantId);
        Claim claim = transactions.execute(status -> {
            CustomerOrder order = find(id, tenantId);
            order.startConfirmation(Instant.now());
            repository.saveAndFlush(order);
            return new Claim(order.getBranchId(), List.copyOf(order.getLines()));
        });

        List<OrderLine> discounted = new ArrayList<>();
        try {
            for (OrderLine line : claim.lines()) {
                inventoryClient.adjust(token, claim.branchId(), line.getSku(), -line.getQuantity());
                discounted.add(line);
            }
        } catch (StockOperationException failure) {
            compensate(id, tenantId, token, claim.branchId(), discounted, failure);
            throw failure;
        }
        return finish(id, tenantId, CustomerOrder::confirm);
    }

    private void compensate(UUID id, String tenantId, String token, String branchId,
                            List<OrderLine> discounted, StockOperationException failure) {
        boolean restored = true;
        for (OrderLine line : discounted) {
            try {
                inventoryClient.adjust(token, branchId, line.getSku(), line.getQuantity());
            } catch (StockOperationException ex) {
                restored = false;
                log.error("Revisar stock: pedido={}, sucursal={}, sku={}, cantidad sin devolver={}",
                        id, branchId, line.getSku(), line.getQuantity(), ex);
            }
        }
        if (!restored || failure.getReason() == Reason.UNKNOWN) {
            log.error("Revisar stock: el pedido {} queda en CONFIRMING", id, failure);
            return;
        }
        finish(id, tenantId, failure.getReason() == Reason.REJECTED ? CustomerOrder::reject : CustomerOrder::release);
    }

    private OrderResponseDTO finish(UUID id, String tenantId, BiConsumer<CustomerOrder, Instant> change) {
        return transactions.execute(status -> {
            CustomerOrder order = find(id, tenantId);
            change.accept(order, Instant.now());
            return OrderResponseDTO.from(repository.saveAndFlush(order));
        });
    }

    private CustomerOrder find(UUID id, String tenantId) {
        return repository.findByIdAndTenantId(id, tenantId)
                .orElseThrow(() -> new ResourceNotFoundException("Pedido", "id", id));
    }
}
