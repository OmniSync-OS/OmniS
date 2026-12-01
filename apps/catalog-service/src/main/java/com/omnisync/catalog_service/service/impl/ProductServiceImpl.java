package com.omnisync.catalog_service.service.impl;

import com.omnisync.catalog_service.client.IdentityClient;
import com.omnisync.catalog_service.client.TenantStatusResponse;
import com.omnisync.catalog_service.dto.ProductRequestDTO;
import com.omnisync.catalog_service.dto.ProductResponseDTO;
import com.omnisync.catalog_service.exception.DuplicateSkuException;
import com.omnisync.catalog_service.exception.IdentityUnavailableException;
import com.omnisync.catalog_service.exception.ResourceNotFoundException;
import com.omnisync.catalog_service.exception.TenantSuspendedException;
import com.omnisync.catalog_service.mapper.ProductMapper;
import com.omnisync.catalog_service.model.Product;
import com.omnisync.catalog_service.repository.ProductRepository;
import com.omnisync.catalog_service.service.ProductService;
import com.omnisync.catalog_service.tenant.TenantContext;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.util.List;

/**
 * Every operation is scoped to {@link TenantContext#getTenantId()} so one
 * tenant can never read, modify or delete another tenant's catalog, even if
 * a client supplies another tenant's document id.
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class ProductServiceImpl implements ProductService {

    private final ProductRepository repository;
    private final ProductMapper mapper;
    private final IdentityClient identityClient;

    @Override
    public ProductResponseDTO createProduct(ProductRequestDTO requestDTO) {
        String tenantId = TenantContext.getTenantId();
        requireActiveTenant(tenantId);

        if (repository.existsByTenantIdAndSku(tenantId, requestDTO.sku())) {
            throw new DuplicateSkuException(requestDTO.sku());
        }

        Product product = mapper.toProduct(requestDTO);
        product.setTenantId(tenantId);
        Product saved = repository.save(product);

        log.info("Producto '{}' (sku={}) creado para tenant {}", saved.getName(), saved.getSku(), tenantId);
        return mapper.toProductResponseDTO(saved);
    }

    @Override
    public List<ProductResponseDTO> getAllProducts() {
        String tenantId = TenantContext.getTenantId();
        requireActiveTenant(tenantId);
        return repository.findAllByTenantId(tenantId).stream()
                .map(mapper::toProductResponseDTO)
                .toList();
    }

    @Override
    public ProductResponseDTO getProductById(String id) {
        requireActiveTenant(TenantContext.getTenantId());
        return mapper.toProductResponseDTO(findProductOrThrow(id));
    }

    @Override
    public ProductResponseDTO updateProduct(String id, ProductRequestDTO requestDTO) {
        requireActiveTenant(TenantContext.getTenantId());
        Product product = findProductOrThrow(id);

        if (!product.getSku().equals(requestDTO.sku())
                && repository.existsByTenantIdAndSku(product.getTenantId(), requestDTO.sku())) {
            throw new DuplicateSkuException(requestDTO.sku());
        }

        mapper.updateProductFromRequest(requestDTO, product);
        Product updated = repository.save(product);

        log.info("Producto '{}' (id={}) actualizado", updated.getName(), updated.getId());
        return mapper.toProductResponseDTO(updated);
    }

    @Override
    public void deleteProduct(String id) {
        requireActiveTenant(TenantContext.getTenantId());
        findProductOrThrow(id);
        repository.deleteByIdAndTenantId(id, TenantContext.getTenantId());
        log.info("Producto con id {} eliminado", id);
    }

    private Product findProductOrThrow(String id) {
        return repository.findByIdAndTenantId(id, TenantContext.getTenantId())
                .orElseThrow(() -> new ResourceNotFoundException("Producto", "id", id));
    }

    private void requireActiveTenant(String tenantId) {
        TenantStatusResponse status = identityClient.checkTenantStatus(tenantId)
                .orElseThrow(IdentityUnavailableException::new);
        if (!tenantId.equals(status.id()) || status.status() == null) {
            throw new IdentityUnavailableException();
        }
        if (!status.isActive()) {
            throw new TenantSuspendedException(tenantId);
        }
    }
}
