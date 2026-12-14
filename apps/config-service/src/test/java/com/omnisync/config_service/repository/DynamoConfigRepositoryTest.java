package com.omnisync.config_service.repository;

import com.omnisync.config_service.config.DynamoDbProperties;
import com.omnisync.config_service.config.DynamoDbConfig;
import com.omnisync.config_service.config.DynamoTableInitializer;
import com.omnisync.config_service.model.ConfigEntry;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import software.amazon.awssdk.services.dynamodb.DynamoDbClient;

import java.time.Instant;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Runs against DynamoDB Local; enable with CONFIG_DYNAMODB_INTEGRATION_TEST=true
 * and optionally CONFIG_DYNAMODB_ENDPOINT (default http://localhost:8000).
 */
@EnabledIfEnvironmentVariable(named = "CONFIG_DYNAMODB_INTEGRATION_TEST", matches = "true")
class DynamoConfigRepositoryTest {

    private static DynamoDbClient client;
    private static DynamoDbProperties properties;
    private static DynamoConfigRepository repository;

    @BeforeAll
    static void createTable() {
        String endpoint = System.getenv().getOrDefault("CONFIG_DYNAMODB_ENDPOINT", "http://localhost:8000");
        properties = new DynamoDbProperties("config-test-" + UUID.randomUUID(), "us-east-1", endpoint, true);
        client = new DynamoDbConfig().dynamoDbClient(properties);
        new DynamoTableInitializer(client, properties).run(null);
        repository = new DynamoConfigRepository(client, properties);
    }

    @AfterAll
    static void dropTable() {
        if (client != null) {
            client.deleteTable(request -> request.tableName(properties.tableName()));
            client.close();
        }
    }

    @Test
    void storesReadsOverwritesAndDeletesWithinOneTenant() {
        String tenant = UUID.randomUUID().toString();
        repository.save(new ConfigEntry(tenant, "currency", "USD", Instant.parse("2026-01-01T00:00:00Z")));
        repository.save(new ConfigEntry(tenant, "currency", "EUR", Instant.parse("2026-01-02T00:00:00Z")));
        repository.save(new ConfigEntry(tenant, "timezone", "UTC", Instant.parse("2026-01-03T00:00:00Z")));

        assertThat(repository.find(tenant, "currency")).get().extracting(ConfigEntry::value).isEqualTo("EUR");
        assertThat(repository.findAll(tenant)).extracting(ConfigEntry::key).containsExactlyInAnyOrder("currency", "timezone");
        assertThat(repository.delete(tenant, "currency")).isTrue();
        assertThat(repository.delete(tenant, "currency")).isFalse();
        assertThat(repository.find(tenant, "currency")).isEmpty();
    }

    @Test
    void neverExposesAnotherTenantsSettings() {
        String first = UUID.randomUUID().toString();
        String second = UUID.randomUUID().toString();
        repository.save(new ConfigEntry(first, "secret-setting", "one", Instant.now()));

        assertThat(repository.find(second, "secret-setting")).isEmpty();
        assertThat(repository.findAll(second)).isEmpty();
        assertThat(repository.delete(second, "secret-setting")).isFalse();
        assertThat(repository.find(first, "secret-setting")).isPresent();
    }
}
