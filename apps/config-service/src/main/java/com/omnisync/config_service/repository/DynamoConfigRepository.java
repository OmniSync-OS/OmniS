package com.omnisync.config_service.repository;

import com.omnisync.config_service.config.DynamoDbProperties;
import com.omnisync.config_service.model.ConfigEntry;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Repository;
import software.amazon.awssdk.services.dynamodb.DynamoDbClient;
import software.amazon.awssdk.services.dynamodb.model.AttributeValue;
import software.amazon.awssdk.services.dynamodb.model.DeleteItemRequest;
import software.amazon.awssdk.services.dynamodb.model.GetItemRequest;
import software.amazon.awssdk.services.dynamodb.model.PutItemRequest;
import software.amazon.awssdk.services.dynamodb.model.QueryRequest;
import software.amazon.awssdk.services.dynamodb.model.ReturnValue;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * Partition key = tenant id, sort key = setting key. Every access path takes
 * the tenant id, so one tenant can never address another tenant's items.
 */
@Repository
@RequiredArgsConstructor
public class DynamoConfigRepository implements ConfigRepository {

    public static final String PARTITION_KEY = "pk";
    public static final String SORT_KEY = "sk";
    private static final String VALUE = "value";
    private static final String UPDATED_AT = "updatedAt";

    private final DynamoDbClient client;
    private final DynamoDbProperties properties;

    @Override
    public List<ConfigEntry> findAll(String tenantId) {
        QueryRequest request = QueryRequest.builder()
                .tableName(properties.tableName())
                .keyConditionExpression("#pk = :pk")
                .expressionAttributeNames(Map.of("#pk", PARTITION_KEY))
                .expressionAttributeValues(Map.of(":pk", string(tenantId)))
                .consistentRead(true)
                .build();
        return client.queryPaginator(request).items().stream().map(this::toEntry).toList();
    }

    @Override
    public Optional<ConfigEntry> find(String tenantId, String key) {
        var response = client.getItem(GetItemRequest.builder()
                .tableName(properties.tableName())
                .key(key(tenantId, key))
                .consistentRead(true)
                .build());
        return response.hasItem() && !response.item().isEmpty()
                ? Optional.of(toEntry(response.item()))
                : Optional.empty();
    }

    @Override
    public void save(ConfigEntry entry) {
        client.putItem(PutItemRequest.builder()
                .tableName(properties.tableName())
                .item(Map.of(
                        PARTITION_KEY, string(entry.tenantId()),
                        SORT_KEY, string(entry.key()),
                        VALUE, string(entry.value()),
                        UPDATED_AT, string(entry.updatedAt().toString())))
                .build());
    }

    @Override
    public boolean delete(String tenantId, String key) {
        var response = client.deleteItem(DeleteItemRequest.builder()
                .tableName(properties.tableName())
                .key(key(tenantId, key))
                .returnValues(ReturnValue.ALL_OLD)
                .build());
        return response.hasAttributes() && !response.attributes().isEmpty();
    }

    private Map<String, AttributeValue> key(String tenantId, String key) {
        return Map.of(PARTITION_KEY, string(tenantId), SORT_KEY, string(key));
    }

    private ConfigEntry toEntry(Map<String, AttributeValue> item) {
        return new ConfigEntry(
                item.get(PARTITION_KEY).s(),
                item.get(SORT_KEY).s(),
                item.get(VALUE).s(),
                Instant.parse(item.get(UPDATED_AT).s()));
    }

    private static AttributeValue string(String value) {
        return AttributeValue.builder().s(value).build();
    }
}
