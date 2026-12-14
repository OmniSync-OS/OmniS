package com.omnisync.config_service.repository;

import com.omnisync.config_service.model.ConfigEntry;

import java.util.List;
import java.util.Optional;

public interface ConfigRepository {

    List<ConfigEntry> findAll(String tenantId);

    Optional<ConfigEntry> find(String tenantId, String key);

    void save(ConfigEntry entry);

    /** Returns whether an entry existed and was removed. */
    boolean delete(String tenantId, String key);
}
