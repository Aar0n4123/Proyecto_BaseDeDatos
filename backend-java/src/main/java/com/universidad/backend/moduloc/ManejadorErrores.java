package com.universidad.backend.moduloc;

import java.util.Map;

import org.springframework.core.NestedExceptionUtils;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/**
 * Manejo de errores de la base de datos · Autoría: Nadibeth Buiz
 *
 * Cuando un trigger o un CHECK rechaza una operación (por ejemplo «RR-C-09: el canje
 * está fuera del horario…»), PostgreSQL lanza una excepción. Aquí se toma el mensaje
 * del gestor y se devuelve al frontend como {"error": "..."} con código 400, para que
 * la pantalla muestre exactamente la regla que se violó. Sirve a todos los módulos.
 */
@RestControllerAdvice
public class ManejadorErrores {

    @ExceptionHandler(DataAccessException.class)
    public ResponseEntity<Map<String, String>> errorDeBase(DataAccessException e) {
        Throwable causa = NestedExceptionUtils.getMostSpecificCause(e);
        String mensaje = causa.getMessage() == null ? "Error en la base de datos." : causa.getMessage();
        // PostgreSQL antepone «ERROR: » y agrega líneas de contexto («Where: PL/pgSQL…»); se deja solo la primera.
        mensaje = mensaje.lines().findFirst().orElse(mensaje).replaceFirst("^ERROR:\\s*", "");
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("error", mensaje));
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> peticionInvalida(IllegalArgumentException e) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("error", e.getMessage()));
    }
}
