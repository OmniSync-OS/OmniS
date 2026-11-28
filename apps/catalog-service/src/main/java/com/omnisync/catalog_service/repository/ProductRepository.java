package com.omnisync.catalog_service.repository;

import com.omnisync.catalog_service.model.Product;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;
import java.util.Optional;

public interface ProductRepository extends MongoRepository<Product, String> {

    List<Product> findAllByTenantId(String tenantId);

    Optional<Product> findByIdAndTenantId(String id, String tenantId);

    boolean existsByIdAndTenantId(String id, String tenantId);

    boolean existsByTenantIdAndSku(String tenantId, String sku);

    void deleteByIdAndTenantId(String id, String tenantId);
}
