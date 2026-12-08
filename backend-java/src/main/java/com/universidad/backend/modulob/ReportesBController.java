package com.universidad.backend.modulob;

import static com.universidad.backend.modulob.ApoyoModuloB.*;

import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Reportes Estratégicos del Módulo B (REP-B-01 a REP-B-04 · M-47 a M-50) · Autoría: Aaron Rojas
 *
 * Consulta las vistas analíticas de 06b_reportes.sql mediante lista blanca estricta
 * (sin concatenar ningún parámetro del cliente en SQL).
 *
 * Roles autorizados (Capa 1 + Capa 2): admin, institucion, funcionario y guia.
 */
@RestController
@RequestMapping({"/api/reportes", "/api/b/reportes"})
public class ReportesBController {

    private static final Map<String, String> REPORTES = Map.of(
            "rep-b-01", "SELECT * FROM v_rep_b01_incidencias_region",
            "rep-b-02", "SELECT * FROM v_rep_b02_transitabilidad_tramos",
            "rep-b-03", "SELECT * FROM v_rep_b03_estado_paradas",
            "rep-b-04", "SELECT * FROM v_rep_b04_demanda_rutas"
    );

    private final JdbcTemplate jdbc;

    public ReportesBController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping("/{codigo}")
    public List<Map<String, Object>> reporte(@PathVariable String codigo) {
        String clave = requerido(codigo, "codigo").toLowerCase();
        String sql = REPORTES.get(clave);
        if (sql == null) {
            throw new IllegalArgumentException("Reporte del Módulo B desconocido: " + codigo);
        }
        return filas(jdbc, sql);
    }
}
