package com.omnisync.identity_service.keycloak;

import com.omnisync.identity_service.dto.ProvisionUserRequestDTO;
import com.omnisync.identity_service.exception.TenantProvisioningException;
import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import jakarta.ws.rs.core.Response;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.keycloak.admin.client.Keycloak;
import org.keycloak.admin.client.resource.GroupResource;
import org.keycloak.admin.client.resource.RealmResource;
import org.keycloak.representations.idm.CredentialRepresentation;
import org.keycloak.representations.idm.GroupRepresentation;
import org.keycloak.representations.idm.UserRepresentation;
import org.springframework.stereotype.Service;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Thin wrapper around the Keycloak Admin REST API. OmniSync uses a single
 * shared realm ({@code omnisync.keycloak.realm}) and models each tenant as a
 * Keycloak Group whose {@code tenant_id} attribute is projected into issued
 * JWTs via a group attribute mapper configured on that realm. This keeps
 * tenant isolation at the group/claim level instead of provisioning one
 * realm per tenant, which does not scale operationally.
 *
 * <p>Every call crosses the network to Keycloak, so it is wrapped with a
 * Resilience4j circuit breaker + retry (configured in application.yaml under
 * {@code resilience4j.*}) to fail fast instead of cascading failures to
 * dependent services (Identity is on the critical path for every login).
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class KeycloakTenantProvisioningService {

    private static final String TENANT_ID_ATTRIBUTE = "tenant_id";

    private final Keycloak keycloakAdminClient;
    private final KeycloakAdminProperties properties;

    @CircuitBreaker(name = "keycloak-admin")
    @Retry(name = "keycloak-admin")
    public String createTenantGroup(UUID tenantId, String tenantName) {
        RealmResource realm = realm();

        GroupRepresentation group = new GroupRepresentation();
        group.setName(tenantName);
        group.setAttributes(Map.of(TENANT_ID_ATTRIBUTE, List.of(tenantId.toString())));

        try (Response response = realm.groups().add(group)) {
            if (response.getStatus() != Response.Status.CREATED.getStatusCode()) {
                throw new TenantProvisioningException(
                        "Keycloak rechazó la creación del grupo para el tenant '%s' (HTTP %d)"
                                .formatted(tenantName, response.getStatus()));
            }
            String location = response.getLocation().toString();
            return location.substring(location.lastIndexOf('/') + 1);
        } catch (Exception ex) {
            log.error("Fallo creando grupo Keycloak para tenant {}", tenantName, ex);
            throw new TenantProvisioningException(
                    "No se pudo aprovisionar el tenant '%s' en Keycloak".formatted(tenantName), ex);
        }
    }

    @CircuitBreaker(name = "keycloak-admin")
    @Retry(name = "keycloak-admin")
    public void deleteTenantGroup(String keycloakGroupId) {
        if (keycloakGroupId == null) {
            return;
        }
        GroupResource groupResource = realm().groups().group(keycloakGroupId);
        groupResource.remove();
    }

    @CircuitBreaker(name = "keycloak-admin")
    @Retry(name = "keycloak-admin")
    public String provisionUser(String keycloakGroupId, ProvisionUserRequestDTO request) {
        RealmResource realm = realm();

        UserRepresentation user = new UserRepresentation();
        user.setUsername(request.username());
        user.setEmail(request.email());
        user.setFirstName(request.firstName());
        user.setLastName(request.lastName());
        user.setEnabled(true);
        user.setEmailVerified(false);

        try (Response response = realm.users().create(user)) {
            if (response.getStatus() != Response.Status.CREATED.getStatusCode()) {
                throw new TenantProvisioningException(
                        "Keycloak rechazó la creación del usuario '%s' (HTTP %d)"
                                .formatted(request.username(), response.getStatus()));
            }
            String location = response.getLocation().toString();
            String userId = location.substring(location.lastIndexOf('/') + 1);

            setTemporaryPassword(realm, userId, request.temporaryPassword());
            realm.users().get(userId).joinGroup(keycloakGroupId);

            return userId;
        } catch (TenantProvisioningException ex) {
            throw ex;
        } catch (Exception ex) {
            log.error("Fallo aprovisionando usuario {} en Keycloak", request.username(), ex);
            throw new TenantProvisioningException(
                    "No se pudo aprovisionar el usuario '%s' en Keycloak".formatted(request.username()), ex);
        }
    }

    private void setTemporaryPassword(RealmResource realm, String userId, String temporaryPassword) {
        CredentialRepresentation credential = new CredentialRepresentation();
        credential.setType(CredentialRepresentation.PASSWORD);
        credential.setValue(temporaryPassword);
        credential.setTemporary(true);
        realm.users().get(userId).resetPassword(credential);
    }

    private RealmResource realm() {
        return keycloakAdminClient.realm(properties.realm());
    }
}
