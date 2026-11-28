package com.omnisync.catalog_service.service.impl;

import com.omnisync.catalog_service.client.IdentityClient;
import com.omnisync.catalog_service.client.TenantStatusResponse;
import com.omnisync.catalog_service.dto.ProductRequestDTO;
import com.omnisync.catalog_service.dto.ProductResponseDTO;
import com.omnisync.catalog_service.exception.DuplicateSkuException;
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
import java.util.Optional;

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
        rejectIfTenantSuspended(tenantId);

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
        return repository.findAllByTenantId(TenantContext.getTenantId()).stream()
                .map(mapper::toProductResponseDTO)
                .toList();
    }

    @Override
    public ProductResponseDTO getProductById(String id) {
        return mapper.toProductResponseDTO(findProductOrThrow(id));
    }

    @Override
    public ProductResponseDTO updateProduct(String id, ProductRequestDTO requestDTO) {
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
        findProductOrThrow(id);
        repository.deleteByIdAndTenantId(id, TenantContext.getTenantId());
        log.info("Producto con id {} eliminado", id);
    }

    private Product findProductOrThrow(String id) {
        return repository.findByIdAndTenantId(id, TenantContext.getTenantId())
                .orElseThrow(() -> new ResourceNotFoundException("Producto", "id", id));
    }

    private void rejectIfTenantSuspended(String tenantId) {
        Optional<TenantStatusResponse> status = identityClient.checkTenantStatus(tenantId);
        if (status.isPresent() && !status.get().isActive()) {
            throw new TenantSuspendedException(tenantId);
        }
        // status.isEmpty() means Identity is unreachable/circuit open: fail-open,
        // see IdentityClient for the documented availability trade-off.
    }
}
