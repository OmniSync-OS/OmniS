package com.omnisync.catalog_service.service;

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
import com.omnisync.catalog_service.service.impl.ProductServiceImpl;
import com.omnisync.catalog_service.tenant.MissingTenantException;
import com.omnisync.catalog_service.tenant.TenantContext;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class ProductServiceImplTest {

    private static final String TENANT_ID = "11111111-1111-1111-1111-111111111111";

    @Mock
    private ProductRepository repository;

    @Mock
    private ProductMapper mapper;

    @Mock
    private IdentityClient identityClient;

    @InjectMocks
    private ProductServiceImpl productService;

    @BeforeEach
    void setUp() {
        TenantContext.setTenantId(TENANT_ID);
    }

    @AfterEach
    void tearDown() {
        TenantContext.clear();
    }

    @Test
    void createProduct_savesProductScopedToCurrentTenant() {
        ProductRequestDTO request = new ProductRequestDTO("LAP-001", "Cuaderno A4", "100 hojas", BigDecimal.TEN);
        Product mapped = Product.builder().sku(request.sku()).name(request.name()).build();
        Product saved = Product.builder().id("p1").tenantId(TENANT_ID).sku(request.sku()).name(request.name()).build();

        when(identityClient.checkTenantStatus(TENANT_ID))
                .thenReturn(Optional.of(new TenantStatusResponse(TENANT_ID, "ACTIVE")));
        when(repository.existsByTenantIdAndSku(TENANT_ID, request.sku())).thenReturn(false);
        when(mapper.toProduct(request)).thenReturn(mapped);
        when(repository.save(mapped)).thenReturn(saved);
        when(mapper.toProductResponseDTO(saved)).thenReturn(
                new ProductResponseDTO(saved.getId(), saved.getSku(), saved.getName(), null, null));

        ProductResponseDTO response = productService.createProduct(request);

        assertThat(response.id()).isEqualTo("p1");
        assertThat(mapped.getTenantId()).isEqualTo(TENANT_ID);
    }

    @Test
    void createProduct_rejectsDuplicateSkuWithinTenant() {
        ProductRequestDTO request = new ProductRequestDTO("LAP-001", "Cuaderno A4", "100 hojas", BigDecimal.TEN);

        when(identityClient.checkTenantStatus(TENANT_ID))
                .thenReturn(Optional.of(new TenantStatusResponse(TENANT_ID, "ACTIVE")));
        when(repository.existsByTenantIdAndSku(TENANT_ID, request.sku())).thenReturn(true);

        assertThatThrownBy(() -> productService.createProduct(request))
                .isInstanceOf(DuplicateSkuException.class);
    }

    @Test
    void createProduct_rejectsWhenTenantSuspended() {
        ProductRequestDTO request = new ProductRequestDTO("LAP-001", "Cuaderno A4", "100 hojas", BigDecimal.TEN);

        when(identityClient.checkTenantStatus(TENANT_ID))
                .thenReturn(Optional.of(new TenantStatusResponse(TENANT_ID, "SUSPENDED")));

        assertThatThrownBy(() -> productService.createProduct(request))
                .isInstanceOf(TenantSuspendedException.class);

        verifyNoInteractions(repository);
    }

    @Test
    void createProduct_rejectsWhenIdentityStatusUnknown() {
        ProductRequestDTO request = new ProductRequestDTO("LAP-001", "Cuaderno A4", "100 hojas", BigDecimal.TEN);
        when(identityClient.checkTenantStatus(TENANT_ID)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> productService.createProduct(request))
                .isInstanceOf(IdentityUnavailableException.class);
        verifyNoInteractions(repository);
    }

    @Test
    void getProductById_throwsWhenNotFoundForTenant() {
        when(identityClient.checkTenantStatus(TENANT_ID))
                .thenReturn(Optional.of(new TenantStatusResponse(TENANT_ID, "ACTIVE")));
        when(repository.findByIdAndTenantId("missing", TENANT_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> productService.getProductById("missing"))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void suspendedTenant_cannotReadUpdateOrDelete() {
        when(identityClient.checkTenantStatus(TENANT_ID))
                .thenReturn(Optional.of(new TenantStatusResponse(TENANT_ID, "SUSPENDED")));
        ProductRequestDTO request = new ProductRequestDTO("LAP-001", "Cuaderno", null, BigDecimal.TEN);
        assertThatThrownBy(productService::getAllProducts).isInstanceOf(TenantSuspendedException.class);
        assertThatThrownBy(() -> productService.getProductById("p1")).isInstanceOf(TenantSuspendedException.class);
        assertThatThrownBy(() -> productService.updateProduct("p1", request)).isInstanceOf(TenantSuspendedException.class);
        assertThatThrownBy(() -> productService.deleteProduct("p1")).isInstanceOf(TenantSuspendedException.class);
        verifyNoInteractions(repository);
    }

    @Test
    void mismatchedTenantStatus_isNotTrusted() {
        when(identityClient.checkTenantStatus(TENANT_ID))
                .thenReturn(Optional.of(new TenantStatusResponse("another-tenant", "ACTIVE")));
        assertThatThrownBy(productService::getAllProducts).isInstanceOf(IdentityUnavailableException.class);
        verifyNoInteractions(repository);
    }

    @Test
    void operations_throwMissingTenantExceptionWhenContextNotSet() {
        TenantContext.clear();

        assertThatThrownBy(productService::getAllProducts)
                .isInstanceOf(MissingTenantException.class);
    }
}
