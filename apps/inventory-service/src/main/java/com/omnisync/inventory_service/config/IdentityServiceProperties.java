package com.omnisync.inventory_service.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "omnisync.identity-service")
public record IdentityServiceProperties(String baseUrl, String internalApiKey) {
}
