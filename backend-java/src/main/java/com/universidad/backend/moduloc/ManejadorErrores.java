package com.universidad.backend.moduloc;

import java.sql.SQLException;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import org.springframework.core.NestedExceptionUtils;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.transaction.TransactionException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

import com.universidad.backend.seguridad.ErrorSeguridad;

/**
 * Manejo de errores de la base de datos · Autoría: Nadibeth Buiz
 *
 * Cuando un trigger o un CHECK rechaza una operación (por ejemplo «RR-C-09: el canje
 * está fuera del horario…»), PostgreSQL lanza una excepción. Aquí se toma el mensaje
 * del gestor y se devuelve al frontend como {"error": "..."} con código 400, para que
 * la pantalla muestre exactamente la regla que se violó. Sirve a todos los módulos.
 *
 * Los mensajes técnicos de PK, UNIQUE, FK y CHECK se traducen a una frase entendible
 * que conserva el nombre de la restricción (útil en la defensa para ubicarla en el DDL).
 */
@RestControllerAdvice
public class ManejadorErrores {

    private static final Pattern RESTRICCION = Pattern.compile("constraint \"([^\"]+)\"");

    @ExceptionHandler(DataAccessException.class)
    public ResponseEntity<Map<String, String>> errorDeBase(DataAccessException e) {
        return respuesta(e);
    }

    /** Un trigger diferido que falla al confirmar la transacción llega envuelto aquí. */
    @ExceptionHandler(TransactionException.class)
    public ResponseEntity<Map<String, String>> errorAlConfirmar(TransactionException e) {
        return respuesta(e);
    }

    @ExceptionHandler(ErrorSeguridad.class)
    public ResponseEntity<Map<String, String>> errorSeguridad(ErrorSeguridad e) {
        return ResponseEntity.status(e.getEstado()).body(Map.of("error", e.getMessage()));
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> peticionInvalida(IllegalArgumentException e) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("error", e.getMessage()));
    }

    @ExceptionHandler(MissingServletRequestParameterException.class)
    public ResponseEntity<Map<String, String>> parametroFaltante(MissingServletRequestParameterException e) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                .body(Map.of("error", "Falta el parámetro obligatorio «" + e.getParameterName() + "»."));
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<Map<String, String>> parametroInvalido(MethodArgumentTypeMismatchException e) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                .body(Map.of("error", "El parámetro «" + e.getName() + "» no tiene un formato válido."));
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<Map<String, String>> cuerpoInvalido(HttpMessageNotReadableException e) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                .body(Map.of("error", "El cuerpo JSON de la petición está vacío o tiene un formato no válido."));
    }

    private static ResponseEntity<Map<String, String>> respuesta(Exception e) {
        Throwable causa = NestedExceptionUtils.getMostSpecificCause(e);
        String mensaje = causa.getMessage() == null ? "Error en la base de datos." : causa.getMessage();
        // PostgreSQL antepone «ERROR: » y agrega líneas de contexto («Where: PL/pgSQL…»); se deja solo la primera.
        mensaje = mensaje.lines().findFirst().orElse(mensaje).replaceFirst("^ERROR:\\s*", "");
        if (causa instanceof SQLException sqlEx && "42501".equals(sqlEx.getSQLState())) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN)
                    .body(Map.of("error", "Permiso denegado por las políticas de seguridad de la base de datos: " + mensaje));
        }
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("error", traducir(mensaje)));
    }

    static String traducir(String m) {
        Matcher r = RESTRICCION.matcher(m);
        String nombre = r.find() ? r.group(1) : "";
        if (m.startsWith("duplicate key")) {
            return "Ya existe un registro con ese identificador (" + nombre + ").";
        }
        if (m.contains("violates foreign key constraint")) {
            return m.startsWith("update or delete")
                    ? "No se puede eliminar o cambiar: otros registros dependen de él (" + nombre + ")."
                    : "El dato relacionado no existe (" + nombre + ").";
        }
        if (m.contains("violates check constraint")) {
            return "Un dato no cumple la regla " + nombre + " del modelo.";
        }
        if (m.contains("violates not-null constraint")) {
            return "Falta un dato obligatorio. " + m;
        }
        return m;
    }
}
