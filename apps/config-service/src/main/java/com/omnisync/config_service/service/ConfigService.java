package com.omnisync.config_service.service;

import com.omnisync.config_service.dto.ConfigEntryResponseDTO;
import com.omnisync.config_service.dto.ConfigValueRequestDTO;

import java.util.List;

public interface ConfigService {

    List<ConfigEntryResponseDTO> list();

    ConfigEntryResponseDTO get(String key);

    ConfigEntryResponseDTO put(String key, ConfigValueRequestDTO request);

    void delete(String key);
}
