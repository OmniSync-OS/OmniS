package com.omnisync.identity_service.mapper;

import com.omnisync.identity_service.dto.TenantRequestDTO;
import com.omnisync.identity_service.dto.TenantResponseDTO;
import com.omnisync.identity_service.model.Tenant;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

@Mapper(componentModel = "spring")
public interface TenantMapper {

    @Mapping(target = "id", ignore = true)
    @Mapping(target = "status", ignore = true)
    @Mapping(target = "keycloakGroupId", ignore = true)
    @Mapping(target = "createdAt", ignore = true)
    @Mapping(target = "updatedAt", ignore = true)
    Tenant toTenant(TenantRequestDTO requestDTO);

    TenantResponseDTO toTenantResponseDTO(Tenant tenant);
}
