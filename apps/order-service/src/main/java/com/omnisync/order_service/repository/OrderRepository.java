package com.omnisync.order_service.repository;

import com.omnisync.order_service.model.CustomerOrder;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Every read is scoped by tenant. */
public interface OrderRepository extends JpaRepository<CustomerOrder, UUID> {

    Optional<CustomerOrder> findByIdAndTenantId(UUID id, String tenantId);

    List<CustomerOrder> findAllByTenantIdOrderByCreatedAtDesc(String tenantId);
}
