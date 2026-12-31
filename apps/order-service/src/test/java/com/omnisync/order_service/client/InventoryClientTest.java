package com.omnisync.order_service.client;

import com.omnisync.order_service.exception.StockOperationException;
import com.omnisync.order_service.exception.StockOperationException.Reason;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.Map;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.header;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;

class InventoryClientTest {

    @Test
    void forwardsTheTokenAndClassifiesFailures() {
        Map.of(HttpStatus.CONFLICT, Reason.REJECTED,
                HttpStatus.FORBIDDEN, Reason.DENIED,
                HttpStatus.BAD_GATEWAY, Reason.UNKNOWN).forEach((status, reason) -> {
            RestClient.Builder builder = RestClient.builder().baseUrl("http://inventory");
            MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
            server.expect(requestTo("http://inventory/api/v1/inventory/stock/main/PEN-01/adjustments"))
                    .andExpect(method(HttpMethod.POST))
                    .andExpect(header("Authorization", "Bearer token"))
                    .andExpect(content().json("{\"delta\":-3}"))
                    .andRespond(withStatus(status));

            assertThatThrownBy(() -> new InventoryClient(builder.build()).adjust("token", "main", "PEN-01", -3))
                    .isInstanceOfSatisfying(StockOperationException.class,
                            ex -> org.assertj.core.api.Assertions.assertThat(ex.getReason()).isEqualTo(reason));
            server.verify();
        });
    }
}
