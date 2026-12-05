package com.universidad.backend.moduloc;

import java.sql.Date;
import java.sql.Time;
import java.sql.Timestamp;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Utilidad del módulo C · Autoría: Nadibeth Buiz
 *
 * JdbcTemplate devuelve las fechas como java.sql.Timestamp/Date/Time. Aquí se convierten
 * a texto ISO (por ejemplo 2026-12-08T09:00) para que el frontend las reciba siempre
 * igual, sin depender de cómo las serialice Jackson.
 */
public final class Filas {

    private Filas() { }

    public static List<Map<String, Object>> normalizar(List<Map<String, Object>> filas) {
        return filas.stream().map(Filas::normalizar).toList();
    }

    public static Map<String, Object> normalizar(Map<String, Object> fila) {
        Map<String, Object> salida = new LinkedHashMap<>();
        fila.forEach((columna, valor) -> {
            if (valor instanceof Timestamp t) {
                salida.put(columna, t.toLocalDateTime().toString());
            } else if (valor instanceof Date d) {
                salida.put(columna, d.toLocalDate().toString());
            } else if (valor instanceof Time h) {
                salida.put(columna, h.toLocalTime().toString());
            } else {
                salida.put(columna, valor);
            }
        });
        return salida;
    }
}
