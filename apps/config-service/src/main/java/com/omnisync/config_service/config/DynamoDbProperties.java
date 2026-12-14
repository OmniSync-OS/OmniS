package com.omnisync.config_service.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * {@code endpoint} is only for DynamoDB Local; it must stay empty in AWS.
 */
@ConfigurationProperties(prefix = "omnisync.config.dynamodb")
public record DynamoDbProperties(String tableName, String region, String endpoint, boolean createTable) {
}
