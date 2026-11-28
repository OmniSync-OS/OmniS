package com.omnisync.catalog_service.mapper;

import com.omnisync.catalog_service.dto.ProductRequestDTO;
import com.omnisync.catalog_service.dto.ProductResponseDTO;
import com.omnisync.catalog_service.model.Product;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;
import org.mapstruct.MappingTarget;

@Mapper(componentModel = "spring")
public interface ProductMapper {

    @Mapping(target = "id", ignore = true)
    @Mapping(target = "tenantId", ignore = true)
    Product toProduct(ProductRequestDTO requestDTO);

    ProductResponseDTO toProductResponseDTO(Product product);

    @Mapping(target = "id", ignore = true)
    @Mapping(target = "tenantId", ignore = true)
    void updateProductFromRequest(ProductRequestDTO productRequestDTO, @MappingTarget Product product);
}
