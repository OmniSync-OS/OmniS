package com.omnisync.identity_service.repository;

import com.omnisync.identity_service.model.Tenant;
import com.omnisync.identity_service.model.TenantStatus;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.jdbc.AutoConfigureTestDatabase;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

@DataJpaTest(properties = "spring.jpa.hibernate.ddl-auto=validate")
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@EnabledIfEnvironmentVariable(named = "IDENTITY_DB_INTEGRATION_TEST", matches = "true")
class TenantPersistenceTest {

    @Autowired
    private TenantRepository repository;

    @Autowired
    private Flyway flyway;

    @Test
    void migrationCreatesSchemaAndCanBeAppliedAgain() {
        assertThat(flyway.migrate().migrationsExecuted).isZero();
        String slug = "test-" + UUID.randomUUID();
        Tenant saved = repository.saveAndFlush(Tenant.builder()
                .name("Papeleria")
                .slug(slug)
                .status(TenantStatus.ACTIVE)
                .build());

        assertThat(repository.findBySlug(slug)).get()
                .extracting(Tenant::getId)
                .isEqualTo(saved.getId());
    }

}
