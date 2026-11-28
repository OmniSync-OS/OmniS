package com.omnisync.identity_service.keycloak;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Bound from {@code omnisync.keycloak.*} (sourced from application.yaml in
 * dev and from AWS Secrets Manager in prod, see application-prod.yaml).
 */
@ConfigurationProperties(prefix = "omnisync.keycloak")
public record KeycloakAdminProperties(
        String serverUrl,
        String realm,
        String adminClientId,
        String adminClientSecret
) {
}
