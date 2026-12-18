package com.omnisync.inventory_service.service.impl;

import com.omnisync.inventory_service.client.TenantStatusVerifier;
import com.omnisync.inventory_service.dto.StockAdjustmentRequestDTO;
import com.omnisync.inventory_service.dto.StockQuantityRequestDTO;
import com.omnisync.inventory_service.dto.StockResponseDTO;
import com.omnisync.inventory_service.exception.InsufficientStockException;
import com.omnisync.inventory_service.exception.InvalidInputException;
import com.omnisync.inventory_service.exception.ResourceNotFoundException;
import com.omnisync.inventory_service.model.StockItem;
import com.omnisync.inventory_service.repository.StockRepository;
import com.omnisync.inventory_service.service.StockService;
import com.omnisync.inventory_service.tenant.TenantContext;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.regex.Pattern;

/**
 * Every operation is scoped to {@link TenantContext#getTenantId()} and requires
 * an active tenant confirmed by Identity. Quantities are changed only through
 * atomic repository statements.
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class StockServiceImpl implements StockService {

    private static final Pattern IDENTIFIER = Pattern.compile("^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$");

    private final StockRepository repository;
    private final TenantStatusVerifier tenantStatusVerifier;

    @Override
    public List<StockResponseDTO> list(String branchId) {
        if (branchId != null) {
            validate("branchId", branchId);
        }
        String tenantId = activeTenant();
        List<StockItem> items = branchId == null
                ? repository.findAllByTenantIdOrderByBranchIdAscSkuAsc(tenantId)
                : repository.findAllByTenantIdAndBranchIdOrderBySkuAsc(tenantId, branchId);
        return items.stream().map(this::toResponse).toList();
    }

    @Override
    public StockResponseDTO get(String branchId, String sku) {
        validate("branchId", branchId);
        validate("sku", sku);
        return toResponse(find(activeTenant(), branchId, sku));
    }

    @Override
    public StockResponseDTO setQuantity(String branchId, String sku, StockQuantityRequestDTO request) {
        validate("branchId", branchId);
        validate("sku", sku);
        String tenantId = activeTenant();
        repository.upsertQuantity(tenantId, branchId, sku, request.quantity(), now());
        log.info("Stock fijado: tenant={}, sucursal={}, sku={}, cantidad={}", tenantId, branchId, sku, request.quantity());
        return toResponse(find(tenantId, branchId, sku));
    }

    @Override
    public StockResponseDTO adjust(String branchId, String sku, StockAdjustmentRequestDTO request) {
        validate("branchId", branchId);
        validate("sku", sku);
        if (request.delta() == 0) {
            throw new InvalidInputException("El ajuste no puede ser cero");
        }
        String tenantId = activeTenant();
        if (repository.adjustQuantity(tenantId, branchId, sku, request.delta(), now()) == 0) {
            // Distinguish a missing item from a change that would leave the allowed range.
            find(tenantId, branchId, sku);
            throw new InsufficientStockException(sku, branchId);
        }
        log.info("Stock ajustado: tenant={}, sucursal={}, sku={}, delta={}", tenantId, branchId, sku, request.delta());
        return toResponse(find(tenantId, branchId, sku));
    }

    private String activeTenant() {
        String tenantId = TenantContext.getTenantId();
        tenantStatusVerifier.requireActive(tenantId);
        return tenantId;
    }

    private StockItem find(String tenantId, String branchId, String sku) {
        return repository.findByTenantIdAndBranchIdAndSku(tenantId, branchId, sku)
                .orElseThrow(() -> new ResourceNotFoundException("Stock", "sku", sku));
    }

    private void validate(String field, String value) {
        if (value == null || !IDENTIFIER.matcher(value).matches()) {
            throw new InvalidInputException(
                    "%s debe usar letras, dígitos, '.', '_' o '-' y tener hasta 64 caracteres".formatted(field));
        }
    }

    private LocalDateTime now() {
        return LocalDateTime.now(ZoneOffset.UTC);
    }

    private StockResponseDTO toResponse(StockItem item) {
        return new StockResponseDTO(item.getBranchId(), item.getSku(), item.getQuantity(),
                item.getUpdatedAt().toInstant(ZoneOffset.UTC));
    }
}
