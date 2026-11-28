package com.omnisync.catalog_service.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.client.RestClient;

@Configuration
public class IdentityClientConfig {

    @Bean
    public RestClient identityRestClient(IdentityServiceProperties properties) {
        return RestClient.builder()
                .baseUrl(properties.baseUrl())
                .defaultHeader("X-Internal-Api-Key", properties.internalApiKey())
                .build();
    }
}
