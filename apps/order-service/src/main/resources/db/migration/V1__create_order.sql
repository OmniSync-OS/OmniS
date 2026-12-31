CREATE TABLE t_order (
    id          UUID PRIMARY KEY,
    version     BIGINT         NOT NULL,
    tenant_id   VARCHAR(36)    NOT NULL,
    branch_id   VARCHAR(64)    NOT NULL,
    status      VARCHAR(16)    NOT NULL CHECK (status IN ('PENDING', 'CONFIRMED', 'REJECTED', 'CANCELLED')),
    total       NUMERIC(14, 2) NOT NULL CHECK (total >= 0),
    created_at  TIMESTAMPTZ    NOT NULL,
    updated_at  TIMESTAMPTZ    NOT NULL
);

CREATE INDEX idx_order_tenant_created ON t_order (tenant_id, created_at DESC);

CREATE TABLE t_order_line (
    order_id    UUID           NOT NULL REFERENCES t_order (id) ON DELETE CASCADE,
    line_number INTEGER        NOT NULL,
    sku         VARCHAR(64)    NOT NULL,
    quantity    INTEGER        NOT NULL CHECK (quantity > 0),
    unit_price  NUMERIC(12, 2) NOT NULL CHECK (unit_price >= 0),
    PRIMARY KEY (order_id, line_number)
);
