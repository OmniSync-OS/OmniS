package com.omnisync.catalog_service.tenant;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Collection;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Registered right after JWT authentication in the security filter chain
 * (see {@code SecurityConfig}), so {@link SecurityContextHolder} is already
 * populated when this runs. Populates and tears down {@link TenantContext}
 * for the lifetime of the request/thread.
 */
public class TenantContextFilter extends OncePerRequestFilter {

    private static final String GROUPS_CLAIM = "groups";
    private static final String TENANT_GROUP_PREFIX = "/tenant-";
    private static final Pattern TENANT_GROUP = Pattern.compile(
            "^/tenant-([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$");

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                     HttpServletResponse response,
                                     FilterChain filterChain) throws ServletException, IOException {
        try {
            Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
            if (authentication instanceof JwtAuthenticationToken jwtAuth) {
                Jwt jwt = jwtAuth.getToken();
                String tenantId = tenantIdFromGroups(jwt.getClaims().get(GROUPS_CLAIM));
                if (tenantId != null) {
                    TenantContext.setTenantId(tenantId);
                }
            }
            filterChain.doFilter(request, response);
        } finally {
            TenantContext.clear();
        }
    }

    private String tenantIdFromGroups(Object claim) {
        if (!(claim instanceof Collection<?> groups)) {
            return null;
        }

        String tenantId = null;
        for (Object group : groups) {
            if (!(group instanceof String path)) {
                return null;
            }
            if (!path.startsWith(TENANT_GROUP_PREFIX)) {
                continue;
            }
            Matcher matcher = TENANT_GROUP.matcher(path);
            if (!matcher.matches() || tenantId != null) {
                return null;
            }
            tenantId = matcher.group(1);
        }
        return tenantId;
    }
}
