package com.omnisync.inventory_service.repository;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.jdbc.AutoConfigureTestDatabase;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.test.context.TestPropertySource;

import java.time.LocalDateTime;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Runs the Flyway migration and atomic statements against MariaDB. Enable with
 * INVENTORY_DB_INTEGRATION_TEST=true; override the connection with
 * SPRING_DATASOURCE_URL, SPRING_DATASOURCE_USERNAME and SPRING_DATASOURCE_PASSWORD.
 */
@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@TestPropertySource(properties = "spring.jpa.hibernate.ddl-auto=validate")
@EnabledIfEnvironmentVariable(named = "INVENTORY_DB_INTEGRATION_TEST", matches = "true")
class StockPersistenceTest {

    @Autowired
    private StockRepository repository;

    @Test
    void upsertAdjustAndReadAreAtomicAndTenantScoped() {
        String tenant = UUID.randomUUID().toString();
        String otherTenant = UUID.randomUUID().toString();
        LocalDateTime now = LocalDateTime.now();

        repository.upsertQuantity(tenant, "main", "PEN-01", 10, now);
        repository.upsertQuantity(tenant, "main", "PEN-01", 8, now);
        repository.upsertQuantity(otherTenant, "main", "PEN-01", 99, now);

        assertThat(repository.adjustQuantity(tenant, "main", "PEN-01", -3, now)).isEqualTo(1);
        assertThat(repository.adjustQuantity(tenant, "main", "PEN-01", -6, now)).isZero();
        assertThat(repository.adjustQuantity(tenant, "main", "MISSING", 1, now)).isZero();
        assertThat(repository.adjustQuantity(tenant, "main", "PEN-01", 1_000_000, now)).isEqualTo(1);
        assertThat(repository.adjustQuantity(tenant, "main", "PEN-01", 1_000_000_000 - 1, now)).isZero();

        assertThat(repository.findByTenantIdAndBranchIdAndSku(tenant, "main", "PEN-01"))
                .get().extracting("quantity").isEqualTo(1_000_005);
        assertThat(repository.findByTenantIdAndBranchIdAndSku(otherTenant, "main", "PEN-01"))
                .get().extracting("quantity").isEqualTo(99);
        assertThat(repository.findAllByTenantIdOrderByBranchIdAscSkuAsc(tenant)).hasSize(1);
    }

    @Test
    void skuAndBranchComparisonsAreCaseSensitive() {
        String tenant = UUID.randomUUID().toString();
        LocalDateTime now = LocalDateTime.now();

        repository.upsertQuantity(tenant, "main", "pen-01", 1, now);
        repository.upsertQuantity(tenant, "main", "PEN-01", 2, now);

        assertThat(repository.findAllByTenantIdAndBranchIdOrderBySkuAsc(tenant, "main")).hasSize(2);
    }
}
