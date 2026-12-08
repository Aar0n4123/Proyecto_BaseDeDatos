package com.universidad.backend.modulob;

import static com.universidad.backend.modulob.ApoyoModuloB.*;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * REQ-B-02 (M-39) · Paradas de transporte, transbordos y vínculos viales/hitos · Autoría: Aaron Rojas
 *
 *   · Lectura: consulta v_parada_estado (con DisponibleTransbordo derivado según RE-24 / RR-B-14 b)
 *     junto con sus tramos adyacentes (asociada_a) e hitos cercanos a pie (cercana_a).
 *   · Escritura: exclusiva de rol_admin; dentro de @Transactional ejecuta
 *     «SET CONSTRAINTS ALL IMMEDIATE» para verificar RR-B-05 (c: toda parada asociada a >= 1 tramo)
 *     y RR-B-14 (a: toda parada activa tiene >= 1 tramo sin cierre total).
 */
@RestController
@RequestMapping({"/api/paradas", "/api/b/paradas"})
public class ParadaController {

    private final JdbcTemplate jdbc;

    public ParadaController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    // =================================================================== DTOs

    public record HitoCercano(
            String estado,
            String municipio,
            String parroquia,
            String nombre,
            BigDecimal distanciaCaminando
    ) { }

    public record SolicitudParada(
            String codigoParada,
            String nombre,
            String modalidad,
            BigDecimal tarifaBasica,
            String nivelAccesibilidad,
            String estadoOperativo,
            Integer frecuenciaPromedio,
            Integer aforoMaximo,
            BigDecimal latitud,
            BigDecimal longitud,
            BigDecimal elevacion,
            String horaApertura,
            String horaCierre,
            Boolean techo,
            Boolean iluminacion,
            Boolean taquilla,
            Boolean vigilancia,
            Boolean estacionamiento,
            Boolean bicicletero,
            List<TramoClave> tramosAsociados,
            List<HitoCercano> hitosCercanos
    ) { }

    // =================================================================== LECTURA

    @GetMapping
    public List<Map<String, Object>> listar(
            @RequestParam(required = false) String modalidad,
            @RequestParam(required = false) String estadoOperativo,
            @RequestParam(required = false) String nivelAccesibilidad,
            @RequestParam(required = false) Boolean disponibleTransbordo) {

        StringBuilder sql = new StringBuilder("SELECT * FROM v_parada_estado p WHERE 1=1 ");
        List<Object> params = new ArrayList<>();

        if (conTexto(modalidad)) {
            sql.append(" AND LOWER(p.Modalidad) = LOWER(?) ");
            params.add(modalidad.trim());
        }
        if (conTexto(estadoOperativo)) {
            sql.append(" AND LOWER(p.EstadoOperativo) = LOWER(?) ");
            params.add(estadoOperativo.trim());
        }
        if (conTexto(nivelAccesibilidad)) {
            sql.append(" AND LOWER(p.NivelAccesibilidad) = LOWER(?) ");
            params.add(nivelAccesibilidad.trim());
        }
        if (disponibleTransbordo != null) {
            sql.append(" AND p.DisponibleTransbordo = ? ");
            params.add(disponibleTransbordo);
        }

        sql.append(" ORDER BY p.CodigoParada");
        return filas(jdbc, sql.toString(), params.toArray());
    }

    @GetMapping("/{codigoParada}")
    public Map<String, Object> obtener(@PathVariable String codigoParada) {
        String cod = requerido(codigoParada, "codigoParada").toUpperCase();
        Map<String, Object> parada = new LinkedHashMap<>(fila(jdbc,
                "SELECT * FROM v_parada_estado WHERE CodigoParada = ?", cod));
        parada.put("tramosAsociados", filas(jdbc, """
                SELECT t.*
                  FROM asociada_a a
                  JOIN v_tramo_con_desnivel t ON (t.CodigoVia, t.NumeroTramo) = (a.CodigoVia, a.NumeroTramo)
                 WHERE a.CodigoParada = ?
                 ORDER BY t.CodigoVia, t.NumeroTramo""", cod));
        parada.put("hitosCercanos", filas(jdbc, """
                SELECT c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito,
                       c.DistanciaCaminando, h.EstadoOperativo AS EstadoOperativoHito,
                       h.LibreAcceso, h.Latitud, h.Longitud
                  FROM cercana_a c
                  JOIN hito h ON (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
                               = (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)
                 WHERE c.CodigoParada = ?
                 ORDER BY c.DistanciaCaminando ASC, c.NombreHito ASC""", cod));
        return parada;
    }

    // =================================================================== ESCRITURA (rol_admin)

    @PostMapping
    @Transactional
    public Map<String, Object> crear(@RequestBody SolicitudParada s) {
        String cod = requerido(s.codigoParada(), "codigoParada").toUpperCase();
        jdbc.update("""
                INSERT INTO parada (
                    CodigoParada, Nombre, Modalidad, TarifaBasica, NivelAccesibilidad,
                    EstadoOperativo, FrecuenciaPromedio, AforoMaximo,
                    Latitud, Longitud, Elevacion, HoraApertura, HoraCierre,
                    Techo, Iluminacion, Taquilla, Vigilancia, Estacionamiento, Bicicletero
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?::time, ?::time, ?, ?, ?, ?, ?, ?)""",
                cod,
                requerido(s.nombre(), "nombre"),
                requerido(s.modalidad(), "modalidad"),
                s.tarifaBasica(),
                requerido(s.nivelAccesibilidad(), "nivelAccesibilidad"),
                requerido(s.estadoOperativo(), "estadoOperativo"),
                s.frecuenciaPromedio(),
                s.aforoMaximo(),
                s.latitud(),
                s.longitud(),
                s.elevacion(),
                requerido(s.horaApertura(), "horaApertura"),
                requerido(s.horaCierre(), "horaCierre"),
                Boolean.TRUE.equals(s.techo()),
                Boolean.TRUE.equals(s.iluminacion()),
                Boolean.TRUE.equals(s.taquilla()),
                Boolean.TRUE.equals(s.vigilancia()),
                Boolean.TRUE.equals(s.estacionamiento()),
                Boolean.TRUE.equals(s.bicicletero()));

        insertarAsociacionesTramo(cod, s.tramosAsociados());
        insertarHitosCercanos(cod, s.hitosCercanos());

        verificarReglasDiferidas(jdbc);
        return ok("Parada " + cod + " registrada.", "parada", obtener(cod));
    }

    @PutMapping("/{codigoParada}")
    @Transactional
    public Map<String, Object> actualizar(@PathVariable String codigoParada, @RequestBody SolicitudParada s) {
        String cod = requerido(codigoParada, "codigoParada").toUpperCase();
        int n = jdbc.update("""
                UPDATE parada
                   SET Nombre             = ?,
                       Modalidad          = ?,
                       TarifaBasica       = ?,
                       NivelAccesibilidad = ?,
                       EstadoOperativo    = ?,
                       FrecuenciaPromedio = ?,
                       AforoMaximo        = ?,
                       Latitud            = ?,
                       Longitud           = ?,
                       Elevacion          = ?,
                       HoraApertura       = ?::time,
                       HoraCierre         = ?::time,
                       Techo              = ?,
                       Iluminacion        = ?,
                       Taquilla           = ?,
                       Vigilancia         = ?,
                       Estacionamiento    = ?,
                       Bicicletero        = ?
                 WHERE CodigoParada = ?""",
                requerido(s.nombre(), "nombre"),
                requerido(s.modalidad(), "modalidad"),
                s.tarifaBasica(),
                requerido(s.nivelAccesibilidad(), "nivelAccesibilidad"),
                requerido(s.estadoOperativo(), "estadoOperativo"),
                s.frecuenciaPromedio(),
                s.aforoMaximo(),
                s.latitud(),
                s.longitud(),
                s.elevacion(),
                requerido(s.horaApertura(), "horaApertura"),
                requerido(s.horaCierre(), "horaCierre"),
                Boolean.TRUE.equals(s.techo()),
                Boolean.TRUE.equals(s.iluminacion()),
                Boolean.TRUE.equals(s.taquilla()),
                Boolean.TRUE.equals(s.vigilancia()),
                Boolean.TRUE.equals(s.estacionamiento()),
                Boolean.TRUE.equals(s.bicicletero()),
                cod);
        if (n == 0) {
            throw new IllegalArgumentException("No existe la parada «" + cod + "».");
        }

        if (s.tramosAsociados() != null) {
            jdbc.update("DELETE FROM asociada_a WHERE CodigoParada = ?", cod);
            insertarAsociacionesTramo(cod, s.tramosAsociados());
        }
        if (s.hitosCercanos() != null) {
            jdbc.update("DELETE FROM cercana_a WHERE CodigoParada = ?", cod);
            insertarHitosCercanos(cod, s.hitosCercanos());
        }

        verificarReglasDiferidas(jdbc);
        return ok("Parada " + cod + " actualizada.", "parada", obtener(cod));
    }

    @PutMapping("/{codigoParada}/tramos")
    @Transactional
    public Map<String, Object> reemplazarTramosAsociados(
            @PathVariable String codigoParada,
            @RequestBody List<TramoClave> tramos) {

        String cod = requerido(codigoParada, "codigoParada").toUpperCase();
        exigirParadaExiste(cod);
        jdbc.update("DELETE FROM asociada_a WHERE CodigoParada = ?", cod);
        insertarAsociacionesTramo(cod, tramos);
        verificarReglasDiferidas(jdbc);
        return ok("Tramos asociados de la parada " + cod + " actualizados.", "parada", obtener(cod));
    }

    @PutMapping("/{codigoParada}/hitos-cercanos")
    @Transactional
    public Map<String, Object> reemplazarHitosCercanos(
            @PathVariable String codigoParada,
            @RequestBody List<HitoCercano> hitos) {

        String cod = requerido(codigoParada, "codigoParada").toUpperCase();
        exigirParadaExiste(cod);
        jdbc.update("DELETE FROM cercana_a WHERE CodigoParada = ?", cod);
        insertarHitosCercanos(cod, hitos);
        verificarReglasDiferidas(jdbc);
        return ok("Hitos cercanos de la parada " + cod + " actualizados.", "parada", obtener(cod));
    }

    @DeleteMapping("/{codigoParada}")
    @Transactional
    public Map<String, Object> eliminar(@PathVariable String codigoParada) {
        String cod = requerido(codigoParada, "codigoParada").toUpperCase();
        int n = jdbc.update("DELETE FROM parada WHERE CodigoParada = ?", cod);
        if (n == 0) {
            throw new IllegalArgumentException("No existe la parada «" + cod + "».");
        }
        verificarReglasDiferidas(jdbc);
        return ok("Parada " + cod + " eliminada.");
    }

    // =================================================================== Auxiliares privados

    private void exigirParadaExiste(String codigoParada) {
        Integer existe = jdbc.queryForObject(
                "SELECT COUNT(*) FROM parada WHERE CodigoParada = ?", Integer.class, codigoParada);
        if (existe == null || existe == 0) {
            throw new IllegalArgumentException("No existe la parada «" + codigoParada + "».");
        }
    }

    private void insertarAsociacionesTramo(String codigoParada, List<TramoClave> tramos) {
        if (tramos == null) return;
        for (TramoClave t : tramos) {
            if (t == null) continue;
            jdbc.update("""
                    INSERT INTO asociada_a (CodigoParada, CodigoVia, NumeroTramo)
                    VALUES (?, ?, ?)
                    ON CONFLICT (CodigoParada, CodigoVia, NumeroTramo) DO NOTHING""",
                    codigoParada,
                    requerido(t.codigoVia(), "codigoVia").toUpperCase(),
                    t.numeroTramo());
        }
    }

    private void insertarHitosCercanos(String codigoParada, List<HitoCercano> hitos) {
        if (hitos == null) return;
        for (HitoCercano h : hitos) {
            if (h == null) continue;
            jdbc.update("""
                    INSERT INTO cercana_a (
                        CodigoParada, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, DistanciaCaminando
                    ) VALUES (?, ?, ?, ?, ?, ?)""",
                    codigoParada,
                    requerido(h.estado(), "estadoHito"),
                    requerido(h.municipio(), "municipioHito"),
                    requerido(h.parroquia(), "parroquiaHito"),
                    requerido(h.nombre(), "nombreHito"),
                    h.distanciaCaminando());
        }
    }
}
