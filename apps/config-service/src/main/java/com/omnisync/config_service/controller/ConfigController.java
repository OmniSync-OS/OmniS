package com.omnisync.config_service.controller;

import com.omnisync.config_service.dto.ConfigEntryResponseDTO;
import com.omnisync.config_service.dto.ConfigValueRequestDTO;
import com.omnisync.config_service.service.ConfigService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/config/settings")
@RequiredArgsConstructor
public class ConfigController {

    private final ConfigService configService;

    @GetMapping
    public List<ConfigEntryResponseDTO> list() {
        return configService.list();
    }

    @GetMapping("/{key}")
    public ConfigEntryResponseDTO get(@PathVariable String key) {
        return configService.get(key);
    }

    @PutMapping("/{key}")
    public ConfigEntryResponseDTO put(@PathVariable String key, @RequestBody @Valid ConfigValueRequestDTO request) {
        return configService.put(key, request);
    }

    @DeleteMapping("/{key}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable String key) {
        configService.delete(key);
    }
}
