package com.omnisync.identity_service.keycloak;

import jakarta.ws.rs.core.Response;
import org.junit.jupiter.api.Test;
import org.keycloak.admin.client.Keycloak;
import org.keycloak.admin.client.resource.GroupsResource;
import org.keycloak.admin.client.resource.RealmResource;
import org.keycloak.representations.idm.GroupRepresentation;
import org.mockito.ArgumentCaptor;

import java.net.URI;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.mockito.ArgumentMatchers.any;

class KeycloakTenantProvisioningServiceTest {

    @Test
    void tenantsWithSameDisplayNameReceiveDistinctGroups() {
        Keycloak keycloak = mock(Keycloak.class);
        RealmResource realm = mock(RealmResource.class);
        GroupsResource groups = mock(GroupsResource.class);
        Response response = mock(Response.class);
        when(keycloak.realm("omnisync")).thenReturn(realm);
        when(realm.groups()).thenReturn(groups);
        when(groups.add(any(GroupRepresentation.class))).thenReturn(response);
        when(response.getStatus()).thenReturn(201);
        when(response.getLocation()).thenReturn(URI.create("http://localhost/groups/group-id"));
        KeycloakAdminProperties properties = new KeycloakAdminProperties(null, "omnisync", null, null);
        KeycloakTenantProvisioningService service = new KeycloakTenantProvisioningService(keycloak, properties);
        UUID first = UUID.randomUUID();
        UUID second = UUID.randomUUID();

        service.createTenantGroup(first, "Papeleria Central");
        service.createTenantGroup(second, "Papeleria Central");

        ArgumentCaptor<GroupRepresentation> captor = ArgumentCaptor.forClass(GroupRepresentation.class);
        verify(groups, org.mockito.Mockito.times(2)).add(captor.capture());
        List<GroupRepresentation> created = captor.getAllValues();
        assertThat(created.get(0).getName()).isNotEqualTo(created.get(1).getName());
        assertThat(created.get(0).getAttributes().get("tenant_id")).containsExactly(first.toString());
        assertThat(created.get(1).getAttributes().get("tenant_id")).containsExactly(second.toString());
    }
}
