package com.universidad.backend.modulob;

import static com.universidad.backend.modulob.ApoyoModuloB.*;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Consultas Complejas del Módulo B (CON-02, CON-03, CON-06) y Catálogos de Selectores · Autoría: Aaron Rojas
 *
 *   · M-10 · CON-02: fn_con02_rutas_por_categoria_territorio(p_categoria, p_estado, p_municipio)
 *   · M-11 · CON-03: fn_con03_servicios_en_ruta(p_estado, p_municipio, p_ruta, p_tipologia, p_radio_m, p_etapa_actual)
 *   · M-14 · CON-06: fn_con06_paradas_y_estado_vial_ruta(p_estado, p_municipio, p_ruta, p_incluir_adyacentes)
 *   · Catálogos: territorio, categorías, hitos, tipologías y dominios CHECK exactos (RR-B-16).
 */
@RestController
public class ConsultasBController {

    private final JdbcTemplate jdbc;

    public ConsultasBController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** M-10 · CON-02 · Rutas de una categoría dada en un estado o municipio. */
    @GetMapping({"/api/consultas/con-02", "/api/b/consultas/con-02"})
    public List<Map<String, Object>> con02RutasPorCategoriaTerritorio(
            @RequestParam String categoria,
            @RequestParam(required = false) String estado,
            @RequestParam(required = false) String municipio) {

        return filas(jdbc,
                "SELECT * FROM fn_con02_rutas_por_categoria_territorio(?, ?, ?)",
                requerido(categoria, "categoria"),
                texto(estado),
                texto(municipio));
    }

    /** M-11 · CON-03 · Servicios cercanos (Haversine) disponibles a lo largo de una ruta. */
    @GetMapping({"/api/consultas/con-03", "/api/b/consultas/con-03"})
    public List<Map<String, Object>> con03ServiciosEnRuta(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta,
            @RequestParam(required = false) String tipologia,
            @RequestParam(defaultValue = "500") BigDecimal radioMetros,
            @RequestParam(defaultValue = "1") int etapaActual) {

        return filas(jdbc,
                "SELECT * FROM fn_con03_servicios_en_ruta(?, ?, ?, ?, ?, ?)",
                requerido(estado, "estado"),
                requerido(municipio, "municipio"),
                requerido(ruta, "ruta"),
                texto(tipologia),
                radioMetros,
                etapaActual);
    }

    /** M-14 · CON-06 · Paradas a lo largo de una ruta y estado operativo de sus vías adyacentes. */
    @GetMapping({"/api/consultas/con-06", "/api/b/consultas/con-06"})
    public List<Map<String, Object>> con06ParadasYEstadoVial(
            @RequestParam String estado,
            @RequestParam String municipio,
            @RequestParam String ruta,
            @RequestParam(defaultValue = "true") boolean incluirAdyacentes) {

        return filas(jdbc,
                "SELECT * FROM fn_con06_paradas_y_estado_vial_ruta(?, ?, ?, ?)",
                requerido(estado, "estado"),
                requerido(municipio, "municipio"),
                requerido(ruta, "ruta"),
                incluirAdyacentes);
    }

    /** Catálogos de referencia y dominios CHECK (RR-B-16) para formularios y filtros del Módulo B. */
    @GetMapping({"/api/b/catalogos", "/api/consultas/catalogos"})
    public Map<String, Object> catalogos() {
        Map<String, Object> cat = new LinkedHashMap<>();
        cat.put("estados", jdbc.queryForList(
                "SELECT NombreEstado FROM estado ORDER BY NombreEstado", String.class));
        cat.put("municipios", filas(jdbc,
                "SELECT NombreEstado, NombreMunicipio FROM municipio ORDER BY NombreEstado, NombreMunicipio"));
        cat.put("parroquias", filas(jdbc,
                "SELECT NombreEstado, NombreMunicipio, NombreParroquia FROM parroquia ORDER BY NombreEstado, NombreMunicipio, NombreParroquia"));
        cat.put("categorias", filas(jdbc,
                "SELECT NombreCategoria, Descripcion FROM categoria ORDER BY NombreCategoria"));
        cat.put("hitos", filas(jdbc, """
                SELECT NombreEstado, NombreMunicipio, NombreParroquia, NombreHito,
                       EstadoOperativo, LibreAcceso, Latitud, Longitud, Elevacion
                  FROM hito
                 ORDER BY NombreEstado, NombreMunicipio, NombreHito"""));
        cat.put("tipologiasServicio", jdbc.queryForList(
                "SELECT DISTINCT Tipologia FROM servicio ORDER BY Tipologia", String.class));

        // Dominios exactos definidos en 02_modulo_b_aaron.sql (con tildes exactas)
        cat.put("dificultadesRuta", List.of("baja", "media", "alta"));
        cat.put("modosTransporte", List.of("a pie", "bicicleta", "transporte público", "vehículo adaptado"));
        cat.put("tiposVia", List.of("calle", "avenida", "bulevar", "caminería", "sendero", "puente"));
        cat.put("estadosTramo", List.of("habilitado", "cierre parcial", "cierre total"));
        cat.put("trazadosTramo", List.of("a nivel", "rampa", "escalinata", "elevado"));
        cat.put("modalidadesParada", List.of("metro", "autobús", "embarcadero lacustre", "embarcadero costero", "teleférico"));
        cat.put("nivelesAccesibilidad", List.of("alta", "media", "baja"));
        cat.put("estadosParada", List.of("activa", "en mantenimiento", "fuera de servicio"));
        cat.put("severidadesIncidencia", List.of("bajo", "medio", "crítico"));
        cat.put("estatusIncidencia", List.of("preliminar", "activo", "resuelto"));
        return cat;
    }
}
