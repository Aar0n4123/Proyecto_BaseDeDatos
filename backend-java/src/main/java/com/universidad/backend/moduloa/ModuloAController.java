package com.universidad.backend.moduloa;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.LocalTime;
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

import com.universidad.backend.moduloc.Filas;
import com.universidad.backend.seguridad.ContextoSeguridad;
import com.universidad.backend.seguridad.ErrorSeguridad;
import com.universidad.backend.seguridad.SesionActual;

/**
 * Módulo A · Territorio, hitos, eventos, recorridos, visitas y evaluaciones · Autoría: Stephany Trias
 *
 * Expone a la web lo programado en 01, 04a, 06a (CON-01, CON-04, CON-05), 06b (REP-A-01 a 05)
 * y 08a. La conexión ya llega con SET ROLE al rol del actor (07_seguridad.sql), así que los
 * GRANT y la seguridad por fila de PostgreSQL deciden qué filas se ven y se modifican; aquí
 * solo se agregan mensajes claros por rol.
 */
@RestController
@RequestMapping("/api/a")
public class ModuloAController {

    /** REP-A-01 a REP-A-05 (06b_reportes.sql), por lista blanca. */
    private static final Map<String, String> REPORTES = Map.of(
            "rep-a-01", "SELECT * FROM v_rep_a01_conservacion_hitos ORDER BY estado, municipio, parroquia, categoria",
            "rep-a-02", "SELECT * FROM v_rep_a02_ranking_evaluaciones ORDER BY calificacionpromedio DESC NULLS LAST",
            "rep-a-03", "SELECT * FROM v_rep_a03_afluencia_visitas ORDER BY mes DESC, totalvisitas DESC",
            "rep-a-04", "SELECT * FROM v_rep_a04_eventos_region_mes ORDER BY mes DESC, totaleventos DESC",
            "rep-a-05", "SELECT * FROM v_rep_a05_recorridos_rutas ORDER BY totalrecorridos DESC");

    private final JdbcTemplate jdbc;

    public ModuloAController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    private List<Map<String, Object>> filas(String sql, Object... p) {
        return Filas.normalizar(jdbc.queryForList(sql, p));
    }

    private static Map<String, Object> ok(String mensaje) {
        return Map.of("ok", true, "mensaje", mensaje);
    }

    private static String t(String s) {
        return s == null ? null : s.trim();
    }

    private static void exigir(String mensaje, String... roles) {
        SesionActual s = ContextoSeguridad.exigir();
        if (!s.esRol(roles)) throw ErrorSeguridad.prohibido(mensaje);
    }

    /** Documento (tipo, número) del visitante conectado. */
    private Map<String, Object> visitanteActual() {
        exigir("Esta opción es solo para visitantes.", "visitante");
        List<Map<String, Object>> v = jdbc.queryForList(
                "SELECT TipoDocumento, NumeroDocumento FROM visitante WHERE IdUsuario = ?",
                ContextoSeguridad.exigir().idUsuario());
        if (v.isEmpty()) throw new IllegalArgumentException("No se encontró el visitante de esta sesión.");
        return v.get(0);
    }

    // ------------------------------------------------------------------ catálogos

    @GetMapping("/catalogos")
    public Map<String, Object> catalogos() {
        return Map.of(
                "parroquias", filas("""
                        SELECT NombreEstado AS estado, NombreMunicipio AS municipio, NombreParroquia AS parroquia
                        FROM parroquia ORDER BY 1, 2, 3"""),
                "hitos", filas("""
                        SELECT NombreEstado AS estado, NombreMunicipio AS municipio, NombreParroquia AS parroquia,
                               NombreHito AS hito, Latitud AS latitud, Longitud AS longitud, Elevacion AS elevacion
                        FROM hito ORDER BY NombreHito"""),
                "categorias", jdbc.queryForList("SELECT NombreCategoria FROM categoria ORDER BY 1", String.class),
                "rutas", filas("""
                        SELECT NombreEstado AS estado, NombreMunicipio AS municipio, NombreRuta AS ruta
                        FROM ruta ORDER BY NombreRuta"""));
    }

    // ------------------------------------------------------------------ hitos (REQ-A-03) y CON-01

    @GetMapping("/hitos")
    public List<Map<String, Object>> hitos() {
        return filas("""
                SELECT h.NombreEstado AS estado, h.NombreMunicipio AS municipio, h.NombreParroquia AS parroquia,
                       h.NombreHito AS hito, h.Descripcion AS descripcion, h.EstadoOperativo AS estadooperativo,
                       h.LibreAcceso AS libreacceso, h.Latitud AS latitud, h.Longitud AS longitud,
                       h.Elevacion AS elevacion, h.AlturaEnEstructura AS alturaenestructura,
                       (SELECT string_agg(c.NombreCategoria, ', ' ORDER BY c.NombreCategoria) FROM clasifica_hito c
                         WHERE (c.EstadoHito, c.MunicipioHito, c.ParroquiaHito, c.NombreHito)
                             = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS categorias,
                       (SELECT string_agg(v.DiaSemana, ',') FROM hito_horario_visita v
                         WHERE (v.NombreEstado, v.NombreMunicipio, v.NombreParroquia, v.NombreHito)
                             = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS dias,
                       (SELECT min(v.HoraApertura) FROM hito_horario_visita v
                         WHERE (v.NombreEstado, v.NombreMunicipio, v.NombreParroquia, v.NombreHito)
                             = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS horaapertura,
                       (SELECT max(v.HoraCierre) FROM hito_horario_visita v
                         WHERE (v.NombreEstado, v.NombreMunicipio, v.NombreParroquia, v.NombreHito)
                             = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)) AS horacierre
                FROM hito h
                ORDER BY h.NombreEstado, h.NombreMunicipio, h.NombreHito""");
    }

    /** CON-01 · Ficha integral del hito y rutas que lo incluyen. */
    @GetMapping("/hitos/ficha")
    public List<Map<String, Object>> ficha(@RequestParam String estado, @RequestParam String municipio,
                                           @RequestParam String parroquia, @RequestParam String hito) {
        return filas("SELECT * FROM fn_con01_ficha_hito(?, ?, ?, ?)", estado, municipio, parroquia, hito);
    }

    public record Hito(String estado, String municipio, String parroquia, String hito, String descripcion,
                       String estadoOperativo, Boolean libreAcceso, BigDecimal latitud, BigDecimal longitud,
                       BigDecimal elevacion, BigDecimal alturaEnEstructura, List<String> categorias,
                       List<String> dias, LocalTime horaApertura, LocalTime horaCierre) { }

    /** RR-A-05 (04a): si el hito no es de libre acceso debe tener al menos un horario de visita. */
    private void guardarHorarios(Hito h) {
        jdbc.update("""
                DELETE FROM hito_horario_visita
                WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ? AND NombreHito = ?""",
                t(h.estado()), t(h.municipio()), t(h.parroquia()), t(h.hito()));
        if (Boolean.TRUE.equals(h.libreAcceso())) return;
        if (h.dias() == null || h.dias().isEmpty() || h.horaApertura() == null || h.horaCierre() == null)
            throw new IllegalArgumentException("RR-A-05: un hito que no es de libre acceso necesita días y horario de visita.");
        for (String d : h.dias()) {
            jdbc.update("""
                    INSERT INTO hito_horario_visita (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito, DiaSemana, HoraApertura, HoraCierre)
                    VALUES (?, ?, ?, ?, ?, ?, ?)""",
                    t(h.estado()), t(h.municipio()), t(h.parroquia()), t(h.hito()), t(d), h.horaApertura(), h.horaCierre());
        }
    }

    /** RR-A-03 (04a, trigger diferido): todo hito tiene al menos una categoría; se guarda en la misma transacción. */
    private void guardarCategorias(Hito h) {
        if (h.categorias() == null || h.categorias().isEmpty())
            throw new IllegalArgumentException("RR-A-03: elige al menos una categoría para el hito.");
        jdbc.update("""
                DELETE FROM clasifica_hito
                WHERE EstadoHito = ? AND MunicipioHito = ? AND ParroquiaHito = ? AND NombreHito = ?""",
                t(h.estado()), t(h.municipio()), t(h.parroquia()), t(h.hito()));
        for (String c : h.categorias()) {
            jdbc.update("""
                    INSERT INTO clasifica_hito (EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, NombreCategoria)
                    VALUES (?, ?, ?, ?, ?)""", t(h.estado()), t(h.municipio()), t(h.parroquia()), t(h.hito()), t(c));
        }
    }

    @PostMapping("/hitos")
    @Transactional
    public Map<String, Object> crearHito(@RequestBody Hito h) {
        exigir("REQ-A-03: solo el administrador registra hitos.", "admin");
        jdbc.update("""
                INSERT INTO hito (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito, Descripcion,
                                  EstadoOperativo, LibreAcceso, Latitud, Longitud, Elevacion, AlturaEnEstructura)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                t(h.estado()), t(h.municipio()), t(h.parroquia()), t(h.hito()), t(h.descripcion()),
                t(h.estadoOperativo()), h.libreAcceso(), h.latitud(), h.longitud(), h.elevacion(), h.alturaEnEstructura());
        guardarCategorias(h);
        guardarHorarios(h);
        return ok("Hito «" + t(h.hito()) + "» registrado.");
    }

    /** La clave (territorio + nombre) no cambia; se actualizan los demás datos. */
    @PutMapping("/hitos")
    @Transactional
    public Map<String, Object> editarHito(@RequestBody Hito h) {
        exigir("REQ-A-03: solo el administrador modifica hitos.", "admin");
        int n = jdbc.update("""
                UPDATE hito SET Descripcion = ?, EstadoOperativo = ?, LibreAcceso = ?, Latitud = ?, Longitud = ?,
                                Elevacion = ?, AlturaEnEstructura = ?
                WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ? AND NombreHito = ?""",
                t(h.descripcion()), t(h.estadoOperativo()), h.libreAcceso(), h.latitud(), h.longitud(),
                h.elevacion(), h.alturaEnEstructura(), t(h.estado()), t(h.municipio()), t(h.parroquia()), t(h.hito()));
        if (n == 0) throw new IllegalArgumentException("El hito no existe.");
        guardarCategorias(h);
        guardarHorarios(h);
        return ok("Hito «" + t(h.hito()) + "» actualizado.");
    }

    @DeleteMapping("/hitos")
    @Transactional
    public Map<String, Object> eliminarHito(@RequestParam String estado, @RequestParam String municipio,
                                            @RequestParam String parroquia, @RequestParam String hito) {
        exigir("REQ-A-03: solo el administrador elimina hitos.", "admin");
        int n = jdbc.update("""
                DELETE FROM hito WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ? AND NombreHito = ?""",
                estado, municipio, parroquia, hito);
        if (n == 0) throw new IllegalArgumentException("El hito no existe.");
        return ok("Hito «" + hito + "» eliminado.");
    }

    /** CON-05 · Recursos de realidad aumentada cercanos a un punto (Haversine). */
    @GetMapping("/ra-cercanos")
    public List<Map<String, Object>> raCercanos(@RequestParam double latitud, @RequestParam double longitud,
                                                @RequestParam BigDecimal elevacion,
                                                @RequestParam(defaultValue = "500") BigDecimal radio) {
        return filas("SELECT * FROM fn_con05_recursos_ra_cercanos(?, ?, ?, ?)", latitud, longitud, elevacion, radio);
    }

    // ------------------------------------------------------------------ eventos (REQ-A-06)

    @GetMapping("/eventos")
    public List<Map<String, Object>> eventos() {
        return filas("""
                SELECT e.CodigoEvento AS codigo, e.Nombre AS nombre, e.Descripcion AS descripcion,
                       e.FechaHoraInicio AS inicio, e.FechaHoraFin AS fin,
                       (SELECT string_agg(s.NombreHito || ' (' || s.MunicipioHito || ', ' || s.EstadoHito || ')', ' · '
                                          ORDER BY s.NombreHito)
                          FROM se_celebra_en s WHERE s.CodigoEvento = e.CodigoEvento) AS sedes,
                       (SELECT s.EstadoHito FROM se_celebra_en s WHERE s.CodigoEvento = e.CodigoEvento LIMIT 1) AS estadohito,
                       (SELECT s.MunicipioHito FROM se_celebra_en s WHERE s.CodigoEvento = e.CodigoEvento LIMIT 1) AS municipiohito,
                       (SELECT s.ParroquiaHito FROM se_celebra_en s WHERE s.CodigoEvento = e.CodigoEvento LIMIT 1) AS parroquiahito,
                       (SELECT s.NombreHito FROM se_celebra_en s WHERE s.CodigoEvento = e.CodigoEvento LIMIT 1) AS nombrehito,
                       CASE WHEN e.FechaHoraFin < now() THEN 'finalizado'
                            WHEN e.FechaHoraInicio <= now() THEN 'en curso' ELSE 'próximo' END AS situacion
                FROM evento e
                ORDER BY e.FechaHoraInicio DESC""");
    }

    public record Evento(String codigo, String nombre, String descripcion, LocalDateTime inicio, LocalDateTime fin,
                         String estadoHito, String municipioHito, String parroquiaHito, String nombreHito) { }

    @PostMapping("/eventos")
    @Transactional
    public Map<String, Object> crearEvento(@RequestBody Evento e) {
        exigir("REQ-A-06: solo las instituciones y el administrador registran eventos.", "institucion", "admin");
        jdbc.update("INSERT INTO evento (CodigoEvento, Nombre, Descripcion, FechaHoraInicio, FechaHoraFin) VALUES (upper(?), ?, ?, ?, ?)",
                t(e.codigo()), t(e.nombre()), t(e.descripcion()), e.inicio(), e.fin());
        jdbc.update("INSERT INTO se_celebra_en (CodigoEvento, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito) VALUES (upper(?), ?, ?, ?, ?)",
                t(e.codigo()), t(e.estadoHito()), t(e.municipioHito()), t(e.parroquiaHito()), t(e.nombreHito()));
        return ok("Evento «" + t(e.nombre()) + "» registrado.");
    }

    @PutMapping("/eventos/{codigo}")
    public Map<String, Object> editarEvento(@PathVariable String codigo, @RequestBody Evento e) {
        exigir("REQ-A-06: solo las instituciones y el administrador modifican eventos.", "institucion", "admin");
        int n = jdbc.update("UPDATE evento SET Nombre = ?, Descripcion = ?, FechaHoraInicio = ?, FechaHoraFin = ? WHERE CodigoEvento = ?",
                t(e.nombre()), t(e.descripcion()), e.inicio(), e.fin(), codigo);
        if (n == 0) throw new IllegalArgumentException("El evento no existe.");
        return ok("Evento «" + t(e.nombre()) + "» actualizado.");
    }

    /** Las sedes (se_celebra_en) se borran solas por ON DELETE CASCADE. */
    @DeleteMapping("/eventos/{codigo}")
    public Map<String, Object> eliminarEvento(@PathVariable String codigo) {
        exigir("REQ-A-06: solo las instituciones y el administrador eliminan eventos.", "institucion", "admin");
        int n = jdbc.update("DELETE FROM evento WHERE CodigoEvento = ?", codigo);
        if (n == 0) throw new IllegalArgumentException("El evento no existe.");
        return ok("Evento " + codigo + " eliminado.");
    }

    // ------------------------------------------------------------------ recorridos (REQ-A-08)

    @GetMapping("/mis-recorridos")
    public List<Map<String, Object>> misRecorridos() {
        Map<String, Object> v = visitanteActual();
        return filas("""
                SELECT r.NombreRuta AS ruta, r.MunicipioRuta AS municipio, r.EstadoRuta AS estado,
                       r.FechaHoraInicio AS inicio, r.FechaHoraFin AS fin, r.Estatus AS estatus,
                       CASE WHEN r.FechaHoraFin IS NOT NULL
                            THEN round(extract(epoch FROM r.FechaHoraFin - r.FechaHoraInicio) / 60) END AS minutos
                FROM recorrido r
                WHERE r.TipoDocumento = ? AND r.NumeroDocumento = ?
                ORDER BY r.FechaHoraInicio DESC""", v.get("tipodocumento"), v.get("numerodocumento"));
    }

    public record Recorrido(String estado, String municipio, String ruta, LocalDateTime inicio, String estatus) { }

    @PostMapping("/recorridos")
    public Map<String, Object> iniciarRecorrido(@RequestBody Recorrido r) {
        Map<String, Object> v = visitanteActual();
        jdbc.update("""
                INSERT INTO recorrido (TipoDocumento, NumeroDocumento, FechaHoraInicio, Estatus, EstadoRuta, MunicipioRuta, NombreRuta)
                VALUES (?, ?, date_trunc('second', localtimestamp), 'en curso', ?, ?, ?)""",
                v.get("tipodocumento"), v.get("numerodocumento"), t(r.estado()), t(r.municipio()), t(r.ruta()));
        return ok("Recorrido de «" + t(r.ruta()) + "» iniciado.");
    }

    /** Termina un recorrido en curso como «completado» o «abandonado». */
    @PutMapping("/recorridos/terminar")
    public Map<String, Object> terminarRecorrido(@RequestBody Recorrido r) {
        Map<String, Object> v = visitanteActual();
        if (!"completado".equals(r.estatus()) && !"abandonado".equals(r.estatus()))
            throw new IllegalArgumentException("El recorrido termina como «completado» o «abandonado».");
        int n = jdbc.update("""
                UPDATE recorrido SET Estatus = ?, FechaHoraFin = date_trunc('second', localtimestamp)
                WHERE TipoDocumento = ? AND NumeroDocumento = ? AND FechaHoraInicio = ? AND Estatus = 'en curso'""",
                r.estatus(), v.get("tipodocumento"), v.get("numerodocumento"), r.inicio());
        if (n == 0) throw new IllegalArgumentException("Ese recorrido ya no está en curso.");
        return ok("Recorrido marcado como " + r.estatus() + ".");
    }

    // ------------------------------------------------------------------ visitas (REQ-A-09)

    @GetMapping("/mis-visitas")
    public List<Map<String, Object>> misVisitas() {
        Map<String, Object> v = visitanteActual();
        return filas("""
                SELECT vi.NombreHito AS hito, vi.ParroquiaHito AS parroquia, vi.MunicipioHito AS municipio,
                       vi.EstadoHito AS estado, vi.FechaHora AS fechahora
                FROM visita vi
                WHERE vi.TipoDocumento = ? AND vi.NumeroDocumento = ?
                ORDER BY vi.FechaHora DESC""", v.get("tipodocumento"), v.get("numerodocumento"));
    }

    public record Visita(String estado, String municipio, String parroquia, String hito) { }

    @PostMapping("/visitas")
    public Map<String, Object> registrarVisita(@RequestBody Visita x) {
        Map<String, Object> v = visitanteActual();
        jdbc.update("""
                INSERT INTO visita (TipoDocumento, NumeroDocumento, FechaHora, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
                VALUES (?, ?, date_trunc('second', localtimestamp), ?, ?, ?, ?)""",
                v.get("tipodocumento"), v.get("numerodocumento"), t(x.estado()), t(x.municipio()), t(x.parroquia()), t(x.hito()));
        return ok("Visita a «" + t(x.hito()) + "» registrada.");
    }

    // ------------------------------------------------------------------ evaluaciones (REQ-A-10) y CON-04

    @GetMapping("/mis-evaluaciones")
    public List<Map<String, Object>> misEvaluaciones() {
        Map<String, Object> v = visitanteActual();
        return filas("""
                SELECT e.CodigoEvaluacion AS codigo, e.FechaEmision AS fecha,
                       CASE WHEN e.NombreRuta IS NOT NULL THEN 'ruta' ELSE 'hito' END AS tipo,
                       coalesce(e.NombreRuta, e.NombreHito) AS elemento,
                       coalesce(e.MunicipioRuta, e.MunicipioHito) AS municipio,
                       e.Calificacion AS calificacion, e.IndiceSeguridad AS seguridad, e.Opinion AS opinion
                FROM evaluacion e
                WHERE e.TipoDocumento = ? AND e.NumeroDocumento = ?
                ORDER BY e.FechaEmision DESC, e.CodigoEvaluacion DESC""", v.get("tipodocumento"), v.get("numerodocumento"));
    }

    public record Evaluacion(String tipo, String estado, String municipio, String parroquia, String nombre,
                             Integer calificacion, Integer seguridad, String opinion) { }

    /** RR-A-09 (trigger de 04a): solo se acepta si el visitante completó la ruta o visitó el hito. */
    @PostMapping("/evaluaciones")
    public Map<String, Object> evaluar(@RequestBody Evaluacion e) {
        Map<String, Object> v = visitanteActual();
        if ("ruta".equals(e.tipo())) {
            jdbc.update("""
                    INSERT INTO evaluacion (Calificacion, IndiceSeguridad, Opinion, TipoDocumento, NumeroDocumento,
                                            EstadoRuta, MunicipioRuta, NombreRuta)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
                    e.calificacion(), e.seguridad(), t(e.opinion()), v.get("tipodocumento"), v.get("numerodocumento"),
                    t(e.estado()), t(e.municipio()), t(e.nombre()));
        } else {
            jdbc.update("""
                    INSERT INTO evaluacion (Calificacion, IndiceSeguridad, Opinion, TipoDocumento, NumeroDocumento,
                                            EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                    e.calificacion(), e.seguridad(), t(e.opinion()), v.get("tipodocumento"), v.get("numerodocumento"),
                    t(e.estado()), t(e.municipio()), t(e.parroquia()), t(e.nombre()));
        }
        return ok("Evaluación de «" + t(e.nombre()) + "» registrada.");
    }

    @DeleteMapping("/evaluaciones/{codigo}")
    public Map<String, Object> eliminarEvaluacion(@PathVariable int codigo) {
        visitanteActual();
        int n = jdbc.update("DELETE FROM evaluacion WHERE CodigoEvaluacion = ?", codigo);
        if (n == 0) throw new IllegalArgumentException("La evaluación no existe o no es tuya.");
        return ok("Evaluación eliminada.");
    }

    /** CON-04 · Valoraciones y observaciones de seguridad de una ruta. */
    @GetMapping("/valoraciones-ruta")
    public List<Map<String, Object>> valoracionesRuta(@RequestParam String estado, @RequestParam String municipio,
                                                      @RequestParam String ruta) {
        return filas("SELECT * FROM fn_con04_valoraciones_ruta(?, ?, ?)", estado, municipio, ruta);
    }

    // ------------------------------------------------------------------ reportes

    @GetMapping("/reportes/{codigo}")
    public List<Map<String, Object>> reporte(@PathVariable String codigo) {
        String sql = REPORTES.get(codigo);
        if (sql == null) throw new IllegalArgumentException("Reporte desconocido: " + codigo);
        return filas(sql);
    }
}