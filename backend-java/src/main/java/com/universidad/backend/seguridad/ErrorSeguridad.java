package com.universidad.backend.seguridad;

import org.springframework.http.HttpStatus;

/**
 * Excepción de seguridad de la Capa 1 (401 No autenticado / 403 Prohibido) · Autoría: Aaron Rojas
 */
public class ErrorSeguridad extends RuntimeException {

    private final HttpStatus estado;

    public ErrorSeguridad(HttpStatus estado, String mensaje) {
        super(mensaje);
        this.estado = estado;
    }

    public HttpStatus getEstado() {
        return estado;
    }

    public static ErrorSeguridad noAutenticado(String mensaje) {
        return new ErrorSeguridad(HttpStatus.UNAUTHORIZED, mensaje);
    }

    public static ErrorSeguridad prohibido(String mensaje) {
        return new ErrorSeguridad(HttpStatus.FORBIDDEN, mensaje);
    }
}
