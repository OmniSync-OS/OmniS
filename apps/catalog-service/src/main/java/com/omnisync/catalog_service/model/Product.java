package com.omnisync.catalog_service.model;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.CompoundIndex;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;

/**
 * A catalog item scoped to a single tenant (papelería chain). {@code sku} is
 * unique per tenant, not globally, since two independent chains may legally
 * reuse the same code.
 */
@Document(value = "product")
@CompoundIndex(name = "tenant_sku_idx", def = "{'tenantId': 1, 'sku': 1}", unique = true)
@AllArgsConstructor
@NoArgsConstructor
@Builder
@Data
public class Product {

    @Id
    private String id;

    private String tenantId;

    private String sku;

    private String name;

    private String description;

    private BigDecimal price;
}
