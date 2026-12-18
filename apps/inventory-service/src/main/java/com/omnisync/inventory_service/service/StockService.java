package com.omnisync.inventory_service.service;

import com.omnisync.inventory_service.dto.StockAdjustmentRequestDTO;
import com.omnisync.inventory_service.dto.StockQuantityRequestDTO;
import com.omnisync.inventory_service.dto.StockResponseDTO;

import java.util.List;

public interface StockService {

    /** Lists stock for the tenant; {@code branchId} may be null for all branches. */
    List<StockResponseDTO> list(String branchId);

    StockResponseDTO get(String branchId, String sku);

    StockResponseDTO setQuantity(String branchId, String sku, StockQuantityRequestDTO request);

    StockResponseDTO adjust(String branchId, String sku, StockAdjustmentRequestDTO request);
}
