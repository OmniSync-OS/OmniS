ALTER TABLE t_order DROP CONSTRAINT t_order_status_check;
ALTER TABLE t_order ADD CONSTRAINT t_order_status_check
    CHECK (status IN ('PENDING', 'CONFIRMING', 'CONFIRMED', 'REJECTED', 'CANCELLED'));
