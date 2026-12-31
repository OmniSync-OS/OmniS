package com.omnisync.order_service.service;

import com.omnisync.order_service.client.TenantStatusVerifier;
import com.omnisync.order_service.dto.OrderRequestDTO;
import com.omnisync.order_service.dto.OrderResponseDTO;
import com.omnisync.order_service.exception.ResourceNotFoundException;
import com.omnisync.order_service.model.CustomerOrder;
import com.omnisync.order_service.model.OrderLine;
import com.omnisync.order_service.repository.OrderRepository;
import com.omnisync.order_service.tenant.TenantContext;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Every operation is scoped to the tenant in the token and requires Identity to
 * confirm that the tenant is active.
 */
@Service
@RequiredArgsConstructor
@Transactional
public class OrderService {

    private final OrderRepository repository;
    private final TenantStatusVerifier tenantStatusVerifier;

    public OrderResponseDTO create(OrderRequestDTO request) {
        List<OrderLine> lines = request.lines().stream()
                .map(line -> new OrderLine(line.sku(), line.quantity(), line.unitPrice()))
                .toList();
        CustomerOrder order = CustomerOrder.pending(activeTenant(), request.branchId(), lines, Instant.now());
        return OrderResponseDTO.from(repository.save(order));
    }

    @Transactional(readOnly = true)
    public List<OrderResponseDTO> list() {
        return repository.findAllByTenantIdOrderByCreatedAtDesc(activeTenant()).stream()
                .map(OrderResponseDTO::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public OrderResponseDTO get(UUID id) {
        return OrderResponseDTO.from(find(id));
    }

    public OrderResponseDTO cancel(UUID id) {
        CustomerOrder order = find(id);
        order.cancel(Instant.now());
        return OrderResponseDTO.from(repository.saveAndFlush(order));
    }

    private CustomerOrder find(UUID id) {
        return repository.findByIdAndTenantId(id, activeTenant())
                .orElseThrow(() -> new ResourceNotFoundException("Pedido", "id", id));
    }

    private String activeTenant() {
        String tenantId = TenantContext.getTenantId();
        tenantStatusVerifier.requireActive(tenantId);
        return tenantId;
    }
}
