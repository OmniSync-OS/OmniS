package com.omnisync.order_service.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "omnisync.inventory-service")
public record InventoryServiceProperties(String baseUrl) {
}
