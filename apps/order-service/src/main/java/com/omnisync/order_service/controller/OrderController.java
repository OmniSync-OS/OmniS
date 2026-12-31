package com.omnisync.order_service.controller;

import com.omnisync.order_service.dto.OrderRequestDTO;
import com.omnisync.order_service.dto.OrderResponseDTO;
import com.omnisync.order_service.service.OrderConfirmationService;
import com.omnisync.order_service.service.OrderService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/orders")
@RequiredArgsConstructor
public class OrderController {

    private final OrderService orderService;
    private final OrderConfirmationService confirmationService;

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public OrderResponseDTO create(@RequestBody @Valid OrderRequestDTO request) {
        return orderService.create(request);
    }

    @GetMapping
    public List<OrderResponseDTO> list() {
        return orderService.list();
    }

    @GetMapping("/{id}")
    public OrderResponseDTO get(@PathVariable UUID id) {
        return orderService.get(id);
    }

    @PostMapping("/{id}/confirm")
    public OrderResponseDTO confirm(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return confirmationService.confirm(id, jwt.getTokenValue());
    }

    @PostMapping("/{id}/cancel")
    public OrderResponseDTO cancel(@PathVariable UUID id) {
        return orderService.cancel(id);
    }
}
