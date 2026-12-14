package com.omnisync.inventory_service.controller;

import com.omnisync.inventory_service.dto.StockAdjustmentRequestDTO;
import com.omnisync.inventory_service.dto.StockQuantityRequestDTO;
import com.omnisync.inventory_service.dto.StockResponseDTO;
import com.omnisync.inventory_service.service.StockService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/inventory/stock")
@RequiredArgsConstructor
public class StockController {

    private final StockService stockService;

    @GetMapping
    public List<StockResponseDTO> list(@RequestParam(required = false) String branchId) {
        return stockService.list(branchId);
    }

    @GetMapping("/{branchId}/{sku}")
    public StockResponseDTO get(@PathVariable String branchId, @PathVariable String sku) {
        return stockService.get(branchId, sku);
    }

    @PutMapping("/{branchId}/{sku}")
    public StockResponseDTO setQuantity(@PathVariable String branchId, @PathVariable String sku,
                                        @RequestBody @Valid StockQuantityRequestDTO request) {
        return stockService.setQuantity(branchId, sku, request);
    }

    @PostMapping("/{branchId}/{sku}/adjustments")
    public StockResponseDTO adjust(@PathVariable String branchId, @PathVariable String sku,
                                   @RequestBody @Valid StockAdjustmentRequestDTO request) {
        return stockService.adjust(branchId, sku, request);
    }
}
