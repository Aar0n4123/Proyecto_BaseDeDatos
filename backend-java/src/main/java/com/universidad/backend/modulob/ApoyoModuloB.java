package com.universidad.backend.modulob;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;

import com.universidad.backend.moduloc.Filas;

/**
 * Utilidades compartidas del Módulo B · Autoría: Aaron Rojas
 *
 * Centraliza la normalización de filas JDBC (fechas/horas ISO), la evaluación inmediata
 * de triggers diferidos antes del COMMIT («SET CONSTRAINTS ALL IMMEDIATE») y DTOs comunes
 * de referencia hacia hitos (Módulo A) y tramos (Módulo B).
 */
final class ApoyoModuloB {

    private ApoyoModuloB() { }

    /** Referencia a la clave primaria compuesta de HITO (Tabla 8.2). */
    public record HitoClave(
            String estado,
            String municipio,
            String parroquia,
            String nombre
    ) { }

    /** Referencia a la clave primaria compuesta de TRAMO. */
    public record TramoClave(
            String codigoVia,
            Integer numeroTramo
    ) { }

    static List<Map<String, Object>> filas(JdbcTemplate jdbc, String sql, Object... parametros) {
        return Filas.normalizar(jdbc.queryForList(sql, parametros));
    }

    static Map<String, Object> fila(JdbcTemplate jdbc, String sql, Object... parametros) {
        List<Map<String, Object>> resultado = filas(jdbc, sql, parametros);
        if (resultado.isEmpty()) {
            throw new IllegalArgumentException("No se encontró el registro solicitado.");
        }
        return resultado.get(0);
    }

    /**
     * Fuerza la verificación de todos los CONSTRAINT TRIGGER DEFERRABLE (RR-B-03, RR-B-04,
     * RR-B-05, RR-B-14) dentro del método @Transactional para capturar cualquier violación
     * con su mensaje exacto antes de cerrar la transacción.
     */
    static void verificarReglasDiferidas(JdbcTemplate jdbc) {
        jdbc.execute("SET CONSTRAINTS ALL IMMEDIATE");
    }

    static String texto(String valor) {
        if (valor == null) return null;
        String limpio = valor.trim();
        return limpio.isEmpty() ? null : limpio;
    }

    static String requerido(String valor, String nombreCampo) {
        String limpio = texto(valor);
        if (limpio == null) {
            throw new IllegalArgumentException("El campo «" + nombreCampo + "» es obligatorio.");
        }
        return limpio;
    }

    static boolean conTexto(String valor) {
        return valor != null && !valor.isBlank();
    }

    static List<String> listaLimpia(List<String> valores) {
        if (valores == null) return List.of();
        return valores.stream()
                .filter(v -> v != null && !v.isBlank())
                .map(String::trim)
                .distinct()
                .toList();
    }

    static Map<String, Object> ok(String mensaje) {
        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("exito", true);
        resp.put("mensaje", mensaje);
        return resp;
    }

    static Map<String, Object> ok(String mensaje, String claveExtra, Object valorExtra) {
        Map<String, Object> resp = ok(mensaje);
        resp.put(claveExtra, valorExtra);
        return resp;
    }
}
