package com.omnisync.inventory_service.repository;

import com.omnisync.inventory_service.model.StockItem;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

/**
 * Writes are single atomic statements, so concurrent sales and receipts for
 * the same SKU can neither lose updates nor drive stock below zero.
 */
public interface StockRepository extends JpaRepository<StockItem, Long> {

    Optional<StockItem> findByTenantIdAndBranchIdAndSku(String tenantId, String branchId, String sku);

    List<StockItem> findAllByTenantIdOrderByBranchIdAscSkuAsc(String tenantId);

    List<StockItem> findAllByTenantIdAndBranchIdOrderBySkuAsc(String tenantId, String branchId);

    @Transactional
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query(value = """
            INSERT INTO t_stock_item (tenant_id, branch_id, sku, quantity, updated_at)
            VALUES (:tenantId, :branchId, :sku, :quantity, :now)
            ON DUPLICATE KEY UPDATE quantity = VALUES(quantity), updated_at = VALUES(updated_at)
            """, nativeQuery = true)
    void upsertQuantity(@Param("tenantId") String tenantId, @Param("branchId") String branchId,
                        @Param("sku") String sku, @Param("quantity") int quantity,
                        @Param("now") LocalDateTime now);

    /** Returns 0 when the item is missing or the result would leave the allowed range. */
    @Transactional
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("""
            update StockItem s set s.quantity = s.quantity + :delta, s.updatedAt = :now
            where s.tenantId = :tenantId and s.branchId = :branchId and s.sku = :sku
              and s.quantity + :delta >= 0 and s.quantity + :delta <= 1000000000
            """)
    int adjustQuantity(@Param("tenantId") String tenantId, @Param("branchId") String branchId,
                       @Param("sku") String sku, @Param("delta") int delta,
                       @Param("now") LocalDateTime now);
}
