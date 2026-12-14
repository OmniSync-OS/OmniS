package com.omnisync.inventory_service.exception;

import com.omnisync.inventory_service.tenant.MissingTenantException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;

import java.net.URI;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;

@RestControllerAdvice
@Slf4j
public class GlobalControllerAdvice {

    @ExceptionHandler(ResourceNotFoundException.class)
    public ProblemDetail handleNotFound(ResourceNotFoundException ex) {
        return problem(HttpStatus.NOT_FOUND, "Recurso no encontrado", ex.getMessage(), "not-found");
    }

    @ExceptionHandler(InvalidInputException.class)
    public ProblemDetail handleInvalidInput(InvalidInputException ex) {
        return problem(HttpStatus.BAD_REQUEST, "Solicitud inválida", ex.getMessage(), "validation");
    }

    @ExceptionHandler(InsufficientStockException.class)
    public ProblemDetail handleInsufficientStock(InsufficientStockException ex) {
        return problem(HttpStatus.CONFLICT, "Stock insuficiente", ex.getMessage(), "insufficient-stock");
    }

    @ExceptionHandler(TenantSuspendedException.class)
    public ProblemDetail handleTenantSuspended(TenantSuspendedException ex) {
        return problem(HttpStatus.FORBIDDEN, "Tenant suspendido", ex.getMessage(), "tenant-suspended");
    }

    @ExceptionHandler(IdentityUnavailableException.class)
    public ProblemDetail handleIdentityUnavailable(IdentityUnavailableException ex) {
        return problem(HttpStatus.SERVICE_UNAVAILABLE, "Servicio de identidad no disponible",
                ex.getMessage(), "identity-unavailable");
    }

    @ExceptionHandler(MissingTenantException.class)
    public ProblemDetail handleMissingTenant(MissingTenantException ex) {
        return problem(HttpStatus.FORBIDDEN, "Tenant no identificado", ex.getMessage(), "missing-tenant");
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ProblemDetail handleUnreadable(HttpMessageNotReadableException ex) {
        return problem(HttpStatus.BAD_REQUEST, "Cuerpo inválido", "El cuerpo de la solicitud no es válido", "validation");
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ProblemDetail handleValidation(MethodArgumentNotValidException ex) {
        ProblemDetail problemDetail = problem(HttpStatus.BAD_REQUEST, "Error de validación",
                "La validación falló en uno o más campos", "validation");
        Map<String, String> errors = new HashMap<>();
        ex.getBindingResult().getFieldErrors().forEach(error -> errors.put(error.getField(), error.getDefaultMessage()));
        problemDetail.setProperty("errors", errors);
        return problemDetail;
    }

    @ExceptionHandler(Exception.class)
    public ProblemDetail handleUnexpected(Exception ex, WebRequest request) {
        log.error("Error inesperado {}: {}", request.getDescription(false), ex.getMessage(), ex);
        return problem(HttpStatus.INTERNAL_SERVER_ERROR, "Internal Server Error",
                "Ha ocurrido un error inesperado. Por favor, contactar con el administrador", "internal");
    }

    private ProblemDetail problem(HttpStatus status, String title, String detail, String type) {
        ProblemDetail problemDetail = ProblemDetail.forStatusAndDetail(status, detail);
        problemDetail.setTitle(title);
        problemDetail.setType(URI.create("https://api.omnisync.dev/errors/" + type));
        problemDetail.setProperty("Timestamp", Instant.now());
        return problemDetail;
    }
}
