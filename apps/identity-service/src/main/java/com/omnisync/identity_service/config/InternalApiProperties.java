package com.omnisync.identity_service.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Shared-secret used to authenticate east-west calls from other OmniSync
 * microservices (e.g. Catalog checking tenant status) on the
 * {@code /internal/**} namespace. These routes are never exposed through the
 * AWS API Gateway and only reachable inside the VPC; the key itself is
 * sourced from AWS Secrets Manager in prod (see application-prod.yaml).
 */
@ConfigurationProperties(prefix = "omnisync.internal-api")
public record InternalApiProperties(String key) {
}
