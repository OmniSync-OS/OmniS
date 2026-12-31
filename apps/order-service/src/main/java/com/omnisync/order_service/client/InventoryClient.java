package com.omnisync.order_service.client;

import com.omnisync.order_service.exception.StockOperationException;
import com.omnisync.order_service.exception.StockOperationException.Reason;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpHeaders;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.net.ConnectException;
import java.util.Map;

/**
 * Changes stock in Inventory on behalf of the caller, forwarding their token so
 * Inventory applies its own tenant and role checks. Never retried: an
 * adjustment is not idempotent.
 */
@Component
public class InventoryClient {

    private final RestClient restClient;

    public InventoryClient(@Qualifier("inventoryRestClient") RestClient restClient) {
        this.restClient = restClient;
    }

    public void adjust(String token, String branchId, String sku, int delta) {
        try {
            restClient.post()
                    .uri("/api/v1/inventory/stock/{branchId}/{sku}/adjustments", branchId, sku)
                    .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                    .body(Map.of("delta", delta))
                    .retrieve()
                    .toBodilessEntity();
        } catch (HttpClientErrorException.Unauthorized | HttpClientErrorException.Forbidden ex) {
            throw new StockOperationException(Reason.DENIED,
                    "No tiene permiso para modificar el inventario", ex);
        } catch (HttpClientErrorException.NotFound | HttpClientErrorException.Conflict ex) {
            throw new StockOperationException(Reason.REJECTED,
                    "No hay stock suficiente del sku '%s' en la sucursal '%s'".formatted(sku, branchId), ex);
        } catch (RestClientException ex) {
            Reason reason = ex.getCause() instanceof ConnectException ? Reason.UNREACHABLE : Reason.UNKNOWN;
            throw new StockOperationException(reason, "Inventory no está disponible", ex);
        }
    }
}
