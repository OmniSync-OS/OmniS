CREATE TABLE t_stock_item (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    tenant_id VARCHAR(36) NOT NULL,
    branch_id VARCHAR(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
    sku VARCHAR(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
    quantity INT NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    CONSTRAINT uk_stock_tenant_branch_sku UNIQUE (tenant_id, branch_id, sku),
    CONSTRAINT ck_stock_quantity CHECK (quantity >= 0 AND quantity <= 1000000000)
);
