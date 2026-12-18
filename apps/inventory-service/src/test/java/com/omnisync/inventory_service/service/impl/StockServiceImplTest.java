package com.omnisync.inventory_service.service.impl;

import com.omnisync.inventory_service.client.TenantStatusVerifier;
import com.omnisync.inventory_service.dto.StockAdjustmentRequestDTO;
import com.omnisync.inventory_service.exception.InsufficientStockException;
import com.omnisync.inventory_service.exception.InvalidInputException;
import com.omnisync.inventory_service.exception.ResourceNotFoundException;
import com.omnisync.inventory_service.exception.TenantSuspendedException;
import com.omnisync.inventory_service.model.StockItem;
import com.omnisync.inventory_service.repository.StockRepository;
import com.omnisync.inventory_service.tenant.TenantContext;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalDateTime;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class StockServiceImplTest {

    private static final String TENANT_ID = "cbd97c70-f56c-40ee-bb9f-8db0df5a4be5";

    @Mock
    private StockRepository repository;
    @Mock
    private TenantStatusVerifier tenantStatusVerifier;
    @InjectMocks
    private StockServiceImpl service;

    @BeforeEach
    void setTenant() {
        TenantContext.setTenantId(TENANT_ID);
    }

    @AfterEach
    void clearTenant() {
        TenantContext.clear();
    }

    @Test
    void adjustsAndReturnsTheStoredQuantity() {
        when(repository.adjustQuantity(eq(TENANT_ID), eq("main"), eq("PEN-01"), eq(-3), any())).thenReturn(1);
        when(repository.findByTenantIdAndBranchIdAndSku(TENANT_ID, "main", "PEN-01"))
                .thenReturn(Optional.of(item("main", "PEN-01", 7)));

        var response = service.adjust("main", "PEN-01", new StockAdjustmentRequestDTO(-3));

        assertThat(response.quantity()).isEqualTo(7);
    }

    @Test
    void reportsMissingItemWhenNothingWasAdjusted() {
        when(repository.adjustQuantity(anyString(), anyString(), anyString(), anyInt(), any())).thenReturn(0);
        when(repository.findByTenantIdAndBranchIdAndSku(TENANT_ID, "main", "PEN-01")).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.adjust("main", "PEN-01", new StockAdjustmentRequestDTO(-1)))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void rejectsAnAdjustmentThatLeavesTheAllowedRange() {
        when(repository.adjustQuantity(anyString(), anyString(), anyString(), anyInt(), any())).thenReturn(0);
        when(repository.findByTenantIdAndBranchIdAndSku(TENANT_ID, "main", "PEN-01"))
                .thenReturn(Optional.of(item("main", "PEN-01", 2)));

        assertThatThrownBy(() -> service.adjust("main", "PEN-01", new StockAdjustmentRequestDTO(-5)))
                .isInstanceOf(InsufficientStockException.class);
    }

    @Test
    void rejectsInvalidIdentifiersAndZeroAdjustmentsBeforeAnyCall() {
        assertThatThrownBy(() -> service.get("bad branch", "PEN-01")).isInstanceOf(InvalidInputException.class);
        assertThatThrownBy(() -> service.get("main", "../x")).isInstanceOf(InvalidInputException.class);
        assertThatThrownBy(() -> service.list("a/b")).isInstanceOf(InvalidInputException.class);
        assertThatThrownBy(() -> service.adjust("main", "PEN-01", new StockAdjustmentRequestDTO(0)))
                .isInstanceOf(InvalidInputException.class);
        verifyNoInteractions(repository, tenantStatusVerifier);
    }

    @Test
    void doesNotChangeStockWhenTheTenantIsSuspended() {
        doThrow(new TenantSuspendedException(TENANT_ID)).when(tenantStatusVerifier).requireActive(TENANT_ID);

        assertThatThrownBy(() -> service.adjust("main", "PEN-01", new StockAdjustmentRequestDTO(1)))
                .isInstanceOf(TenantSuspendedException.class);
        verify(repository, never()).adjustQuantity(anyString(), anyString(), anyString(), anyInt(), any());
    }

    private StockItem item(String branchId, String sku, int quantity) {
        StockItem item = new StockItem();
        ReflectionTestUtils.setField(item, "tenantId", TENANT_ID);
        ReflectionTestUtils.setField(item, "branchId", branchId);
        ReflectionTestUtils.setField(item, "sku", sku);
        ReflectionTestUtils.setField(item, "quantity", quantity);
        ReflectionTestUtils.setField(item, "updatedAt", LocalDateTime.of(2026, 1, 1, 0, 0));
        return item;
    }
}
