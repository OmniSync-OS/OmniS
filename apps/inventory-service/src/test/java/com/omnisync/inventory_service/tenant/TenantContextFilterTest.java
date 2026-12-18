package com.omnisync.inventory_service.tenant;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class TenantContextFilterTest {

    private static final String TENANT_ID = "cbd97c70-f56c-40ee-bb9f-8db0df5a4be5";
    private final TenantContextFilter filter = new TenantContextFilter();

    @AfterEach
    void clearSecurityContext() {
        SecurityContextHolder.clearContext();
        TenantContext.clear();
    }

    @Test
    void usesOneTenantGroupAndClearsContextAfterRequest() throws Exception {
        authenticate(List.of("/staff", "/tenant-" + TENANT_ID));
        FilterChain chain = (request, response) -> assertThat(TenantContext.getTenantId()).isEqualTo(TENANT_ID);

        filter.doFilter(new MockHttpServletRequest(), new MockHttpServletResponse(), chain);

        assertThatThrownBy(TenantContext::getTenantId).isInstanceOf(MissingTenantException.class);
    }

    @Test
    void rejectsMissingMalformedOrAmbiguousTenantGroups() throws Exception {
        for (Object groups : List.of(
                List.of("/staff"),
                List.of("/tenant-not-a-uuid"),
                List.of("/tenant-" + TENANT_ID, "/tenant-6cf4ef42-4fb9-4c79-8f72-41f972d409da"),
                List.of("/tenant-" + TENANT_ID, 1),
                "/tenant-" + TENANT_ID)) {
            authenticate(groups);
            FilterChain chain = (request, response) ->
                    assertThatThrownBy(TenantContext::getTenantId).isInstanceOf(MissingTenantException.class);
            filter.doFilter(new MockHttpServletRequest(), new MockHttpServletResponse(), chain);
        }
    }

    @Test
    void clearsTenantAfterDownstreamFailure() {
        authenticate(List.of("/tenant-" + TENANT_ID));
        FilterChain chain = (request, response) -> { throw new ServletException("test failure"); };

        assertThatThrownBy(() -> filter.doFilter(new MockHttpServletRequest(), new MockHttpServletResponse(), chain))
                .isInstanceOf(ServletException.class);
        assertThatThrownBy(TenantContext::getTenantId).isInstanceOf(MissingTenantException.class);
    }

    private void authenticate(Object groups) {
        Jwt jwt = Jwt.withTokenValue("token").header("alg", "none").claim("groups", groups).build();
        SecurityContextHolder.getContext().setAuthentication(new JwtAuthenticationToken(jwt));
    }
}
