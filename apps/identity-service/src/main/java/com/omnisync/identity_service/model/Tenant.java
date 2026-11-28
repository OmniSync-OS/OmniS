package com.omnisync.identity_service.model;

import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

/**
 * A Tenant represents a paperie chain (the SaaS customer) onboarded onto
 * OmniSync OS. Every other microservice scopes its data by {@code tenantId},
 * which is minted here and propagated as a custom claim in the JWTs issued
 * by Keycloak (via a group attribute mapper on {@link #keycloakGroupId}).
 */
@Entity
@Table(name = "t_tenant", uniqueConstraints = @UniqueConstraint(columnNames = "slug"))
@Getter
@Setter
@AllArgsConstructor
@NoArgsConstructor
@Builder
public class Tenant {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false)
    private String name;

    /** URL/subdomain-friendly unique identifier, e.g. "papeleria-central". */
    @Column(nullable = false)
    private String slug;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    @Builder.Default
    private TenantStatus status = TenantStatus.ACTIVE;

    /** Id of the Keycloak group created for this tenant in the shared realm. */
    @Column(name = "keycloak_group_id")
    private String keycloakGroupId;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        this.createdAt = now;
        this.updatedAt = now;
        if (this.status == null) {
            this.status = TenantStatus.ACTIVE;
        }
    }

    @PreUpdate
    void onUpdate() {
        this.updatedAt = Instant.now();
    }
}
