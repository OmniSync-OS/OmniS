package com.omnisync.order_service.repository;

import com.omnisync.order_service.model.CustomerOrder;
import com.omnisync.order_service.model.OrderLine;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.jdbc.AutoConfigureTestDatabase;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.boot.test.autoconfigure.orm.jpa.TestEntityManager;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Runs the Flyway migration against PostgreSQL. Enable with ORDER_DB_INTEGRATION_TEST=true.
 */
@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@EnabledIfEnvironmentVariable(named = "ORDER_DB_INTEGRATION_TEST", matches = "true")
class OrderPersistenceTest {

    @Autowired
    private OrderRepository repository;

    @Autowired
    private TestEntityManager entityManager;

    @Test
    void storesLinesAndScopesReadsByTenant() {
        String tenant = UUID.randomUUID().toString();
        CustomerOrder saved = repository.save(CustomerOrder.pending(tenant, "main",
                List.of(new OrderLine("PEN-01", 3, new BigDecimal("0.50"))), Instant.now()));
        entityManager.flush();
        entityManager.clear();

        assertThat(repository.findByIdAndTenantId(saved.getId(), tenant))
                .get()
                .satisfies(order -> assertThat(order.getLines()).extracting(OrderLine::getSku)
                        .containsExactly("PEN-01"));
        assertThat(repository.findByIdAndTenantId(saved.getId(), UUID.randomUUID().toString())).isEmpty();
        assertThat(repository.findAllByTenantIdOrderByCreatedAtDesc(tenant)).hasSize(1);
    }
}
