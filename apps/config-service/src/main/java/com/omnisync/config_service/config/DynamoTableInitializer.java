package com.omnisync.config_service.config;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.services.dynamodb.DynamoDbClient;
import software.amazon.awssdk.services.dynamodb.model.AttributeDefinition;
import software.amazon.awssdk.services.dynamodb.model.BillingMode;
import software.amazon.awssdk.services.dynamodb.model.KeySchemaElement;
import software.amazon.awssdk.services.dynamodb.model.KeyType;
import software.amazon.awssdk.services.dynamodb.model.ResourceNotFoundException;
import software.amazon.awssdk.services.dynamodb.model.ScalarAttributeType;

import static com.omnisync.config_service.repository.DynamoConfigRepository.PARTITION_KEY;
import static com.omnisync.config_service.repository.DynamoConfigRepository.SORT_KEY;

/**
 * Creates the table for local development. In AWS the table is provisioned
 * outside the application, so this is disabled by the {@code prod} profile.
 */
@Component
@RequiredArgsConstructor
@Slf4j
@ConditionalOnProperty(prefix = "omnisync.config.dynamodb", name = "create-table", havingValue = "true")
public class DynamoTableInitializer implements ApplicationRunner {

    private final DynamoDbClient client;
    private final DynamoDbProperties properties;

    @Override
    public void run(ApplicationArguments args) {
        String table = properties.tableName();
        try {
            client.describeTable(request -> request.tableName(table));
        } catch (ResourceNotFoundException missing) {
            client.createTable(request -> request.tableName(table)
                    .billingMode(BillingMode.PAY_PER_REQUEST)
                    .attributeDefinitions(
                            AttributeDefinition.builder().attributeName(PARTITION_KEY).attributeType(ScalarAttributeType.S).build(),
                            AttributeDefinition.builder().attributeName(SORT_KEY).attributeType(ScalarAttributeType.S).build())
                    .keySchema(
                            KeySchemaElement.builder().attributeName(PARTITION_KEY).keyType(KeyType.HASH).build(),
                            KeySchemaElement.builder().attributeName(SORT_KEY).keyType(KeyType.RANGE).build()));
            client.waiter().waitUntilTableExists(request -> request.tableName(table));
            log.info("Tabla DynamoDB '{}' creada", table);
        }
    }
}
