package com.omnisync.order_service.controller;

import com.omnisync.order_service.config.SecurityConfig;
import com.omnisync.order_service.service.OrderConfirmationService;
import com.omnisync.order_service.service.OrderService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.web.servlet.MockMvc;

import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(OrderController.class)
@Import(SecurityConfig.class)
class OrderSecurityTest {

    private static final String VALID = """
            {"branchId":"main","lines":[{"sku":"PEN-01","quantity":2,"unitPrice":0.50}]}""";

    @Autowired
    private MockMvc mvc;

    @MockBean
    private OrderService orderService;

    @MockBean
    private OrderConfirmationService confirmationService;

    @MockBean
    private JwtDecoder jwtDecoder;

    @Test
    void anonymousRequestsAreRejected() throws Exception {
        mvc.perform(get("/api/v1/orders")).andExpect(status().isUnauthorized());
    }

    @Test
    void creatingRequiresTheOrderManagerRole() throws Exception {
        mvc.perform(post("/api/v1/orders").with(jwt()).contentType(MediaType.APPLICATION_JSON).content(VALID))
                .andExpect(status().isForbidden());
        verifyNoInteractions(orderService);

        mvc.perform(post("/api/v1/orders")
                        .with(jwt().authorities(new SimpleGrantedAuthority("ROLE_ORDER_MANAGER")))
                        .contentType(MediaType.APPLICATION_JSON).content(VALID))
                .andExpect(status().isCreated());
    }

    @Test
    void invalidBodiesAndIdsAreBadRequests() throws Exception {
        var manager = jwt().authorities(new SimpleGrantedAuthority("ROLE_ORDER_MANAGER"));

        mvc.perform(post("/api/v1/orders").with(manager).contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"branchId":"main","lines":[{"sku":"PEN-01","quantity":0,"unitPrice":1}]}"""))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/orders/not-a-uuid").with(manager)).andExpect(status().isBadRequest());
        verifyNoInteractions(orderService);
    }
}
