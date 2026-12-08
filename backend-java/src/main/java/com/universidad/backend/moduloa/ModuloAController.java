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
                               NombreHito AS hito, Latitud AS latitud, Longitud AS longitud, Elevacion AS elevacion,
                               AlturaEnEstructura AS alturaenestructura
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

    // ------------------------------------------------------------------ M-22 · división territorial (REQ-A-01 a 03)

    /** Fuerza en este momento los triggers diferidos (RR-A-01, RR-A-02) para devolver un mensaje claro. */
    private void verificarReglasDiferidas() {
        jdbc.execute("SET CONSTRAINTS ALL IMMEDIATE");
    }

    @GetMapping("/territorio")
    public List<Map<String, Object>> territorio() {
        return filas("""
                SELECT p.NombreEstado AS estado, p.NombreMunicipio AS municipio, p.NombreParroquia AS parroquia,
                       (SELECT count(*) FROM hito h
                         WHERE (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia)
                             = (p.NombreEstado, p.NombreMunicipio, p.NombreParroquia)) AS hitos,
                       (SELECT count(*) FROM ruta r
                         WHERE (r.NombreEstado, r.NombreMunicipio) = (p.NombreEstado, p.NombreMunicipio)) AS rutasmunicipio
                FROM parroquia p
                ORDER BY 1, 2, 3""");
    }

    public record Territorio(String nivel, String estado, String municipio, String parroquia, String nuevo) { }

    /**
     * RR-A-01 y RR-A-02 (triggers diferidos de 04a): todo estado tiene al menos un municipio y todo
     * municipio al menos una parroquia. Por eso un estado nuevo se registra junto con su primer
     * municipio y su primera parroquia, en la misma transacción.
     */
    @PostMapping("/territorio")
    @Transactional
    public Map<String, Object> crearTerritorio(@RequestBody Territorio x) {
        exigir("REQ-A-01: solo el administrador modifica la división territorial.", "admin");
        String nivel = String.valueOf(x.nivel());
        if (t(x.estado()) == null || t(x.estado()).isEmpty() || t(x.municipio()) == null || t(x.municipio()).isEmpty()
                || t(x.parroquia()) == null || t(x.parroquia()).isEmpty())
            throw new IllegalArgumentException("Indica estado, municipio y parroquia.");
        switch (nivel) {
            case "estado" -> {
                jdbc.update("INSERT INTO estado (NombreEstado) VALUES (?)", t(x.estado()));
                jdbc.update("INSERT INTO municipio (NombreEstado, NombreMunicipio) VALUES (?, ?)", t(x.estado()), t(x.municipio()));
            }
            case "municipio" -> jdbc.update("INSERT INTO municipio (NombreEstado, NombreMunicipio) VALUES (?, ?)",
                    t(x.estado()), t(x.municipio()));
            case "parroquia" -> { }
            default -> throw new IllegalArgumentException("Nivel desconocido: " + nivel);
        }
        jdbc.update("INSERT INTO parroquia (NombreEstado, NombreMunicipio, NombreParroquia) VALUES (?, ?, ?)",
                t(x.estado()), t(x.municipio()), t(x.parroquia()));
        verificarReglasDiferidas();
        return ok(switch (nivel) {
            case "estado" -> "Estado «" + t(x.estado()) + "» registrado con su municipio y su parroquia.";
            case "municipio" -> "Municipio «" + t(x.municipio()) + "» registrado con su parroquia.";
            default -> "Parroquia «" + t(x.parroquia()) + "» registrada.";
        });
    }

    /** Renombrar: ON UPDATE CASCADE propaga el nombre nuevo a municipios, parroquias, hitos, rutas, etc. */
    @PutMapping("/territorio")
    @Transactional
    public Map<String, Object> renombrarTerritorio(@RequestBody Territorio x) {
        exigir("REQ-A-01: solo el administrador modifica la división territorial.", "admin");
        String nuevo = t(x.nuevo());
        if (nuevo == null || nuevo.isEmpty()) throw new IllegalArgumentException("Escribe el nombre nuevo.");
        int n = switch (String.valueOf(x.nivel())) {
            case "estado" -> jdbc.update("UPDATE estado SET NombreEstado = ? WHERE NombreEstado = ?", nuevo, x.estado());
            case "municipio" -> jdbc.update("UPDATE municipio SET NombreMunicipio = ? WHERE NombreEstado = ? AND NombreMunicipio = ?",
                    nuevo, x.estado(), x.municipio());
            case "parroquia" -> jdbc.update("""
                    UPDATE parroquia SET NombreParroquia = ?
                    WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ?""",
                    nuevo, x.estado(), x.municipio(), x.parroquia());
            default -> throw new IllegalArgumentException("Nivel desconocido: " + x.nivel());
        };
        if (n == 0) throw new IllegalArgumentException("No se encontró lo que quieres renombrar.");
        verificarReglasDiferidas();
        return ok("Renombrado a «" + nuevo + "». El cambio se propagó a todo lo que dependía de ese nombre (ON UPDATE CASCADE).");
    }

    /**
     * Regla de borrado: municipio y parroquia se borran en cascada desde su padre, pero un hito
     * (ON DELETE RESTRICT), una ruta o un guía con zona impiden borrar el territorio que los contiene.
     */
    @DeleteMapping("/territorio")
    @Transactional
    public Map<String, Object> eliminarTerritorio(@RequestParam String nivel, @RequestParam String estado,
                                                  @RequestParam(required = false) String municipio,
                                                  @RequestParam(required = false) String parroquia) {
        exigir("REQ-A-01: solo el administrador modifica la división territorial.", "admin");
        int n = switch (nivel) {
            case "estado" -> jdbc.update("DELETE FROM estado WHERE NombreEstado = ?", estado);
            case "municipio" -> jdbc.update("DELETE FROM municipio WHERE NombreEstado = ? AND NombreMunicipio = ?", estado, municipio);
            case "parroquia" -> jdbc.update("DELETE FROM parroquia WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ?",
                    estado, municipio, parroquia);
            default -> throw new IllegalArgumentException("Nivel desconocido: " + nivel);
        };
        if (n == 0) throw new IllegalArgumentException("No se encontró lo que quieres eliminar.");
        verificarReglasDiferidas();
        return ok("Eliminado.");
    }

    // ------------------------------------------------------------------ M-25 · catálogo de categorías (REQ-A-05)

    @GetMapping("/categorias")
    public List<Map<String, Object>> categorias() {
        return filas("""
                SELECT c.NombreCategoria AS categoria, c.Descripcion AS descripcion,
                       (SELECT count(*) FROM clasifica_hito ch WHERE ch.NombreCategoria = c.NombreCategoria) AS hitos,
                       (SELECT count(*) FROM clasifica_ruta cr WHERE cr.NombreCategoria = c.NombreCategoria) AS rutas
                FROM categoria c
                ORDER BY c.NombreCategoria""");
    }

    public record Categoria(String original, String categoria, String descripcion) { }

    @PostMapping("/categorias")
    public Map<String, Object> crearCategoria(@RequestBody Categoria c) {
        exigir("REQ-A-05: solo el administrador gestiona las categorías.", "admin");
        jdbc.update("INSERT INTO categoria (NombreCategoria, Descripcion) VALUES (?, ?)", t(c.categoria()), t(c.descripcion()));
        return ok("Categoría «" + t(c.categoria()) + "» registrada.");
    }

    /** Si cambia el nombre, ON UPDATE CASCADE lo propaga a clasifica_hito y clasifica_ruta. */
    @PutMapping("/categorias")
    public Map<String, Object> editarCategoria(@RequestBody Categoria c) {
        exigir("REQ-A-05: solo el administrador gestiona las categorías.", "admin");
        int n = jdbc.update("UPDATE categoria SET NombreCategoria = ?, Descripcion = ? WHERE NombreCategoria = ?",
                t(c.categoria()), t(c.descripcion()), c.original());
        if (n == 0) throw new IllegalArgumentException("La categoría no existe.");
        return ok("Categoría «" + t(c.categoria()) + "» actualizada.");
    }

    /** ON DELETE RESTRICT: no se borra una categoría que todavía clasifica hitos o rutas. */
    @DeleteMapping("/categorias")
    public Map<String, Object> eliminarCategoria(@RequestParam String categoria) {
        exigir("REQ-A-05: solo el administrador gestiona las categorías.", "admin");
        int n = jdbc.update("DELETE FROM categoria WHERE NombreCategoria = ?", categoria);
        if (n == 0) throw new IllegalArgumentException("La categoría no existe.");
        return ok("Categoría «" + categoria + "» eliminada.");
    }

    // ------------------------------------------------------------------ M-28 · anclajes de realidad aumentada (REQ-A-07)

    @GetMapping("/anclajes")
    public List<Map<String, Object>> anclajes(@RequestParam String estado, @RequestParam String municipio,
                                              @RequestParam String parroquia, @RequestParam String hito) {
        return filas("""
                SELECT NumeroAnclaje AS numero, IdRecurso3D AS recurso, RadioActivacion AS radio, Escala AS escala,
                       Latitud AS latitud, Longitud AS longitud, AltitudSuelo AS altitud,
                       Azimut AS azimut, Inclinacion AS inclinacion, Rotacion AS rotacion
                FROM anclaje_ra
                WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ? AND NombreHito = ?
                ORDER BY NumeroAnclaje""", estado, municipio, parroquia, hito);
    }

    public record Anclaje(String estado, String municipio, String parroquia, String hito, Integer numero, String recurso,
                          BigDecimal radio, BigDecimal escala, BigDecimal latitud, BigDecimal longitud,
                          BigDecimal altitud, BigDecimal azimut, BigDecimal inclinacion, BigDecimal rotacion) { }

    /** El número de anclaje lo asigna el trigger trg_anclaje_numero (correlativo por hito, 04a). */
    @PostMapping("/anclajes")
    public Map<String, Object> crearAnclaje(@RequestBody Anclaje a) {
        exigir("REQ-A-07: solo el administrador gestiona los anclajes de realidad aumentada.", "admin");
        Integer numero = jdbc.queryForObject("""
                INSERT INTO anclaje_ra (NombreEstado, NombreMunicipio, NombreParroquia, NombreHito, IdRecurso3D,
                                        RadioActivacion, Escala, Latitud, Longitud, AltitudSuelo, Azimut, Inclinacion, Rotacion)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                RETURNING NumeroAnclaje""", Integer.class,
                t(a.estado()), t(a.municipio()), t(a.parroquia()), t(a.hito()), t(a.recurso()), a.radio(), a.escala(),
                a.latitud(), a.longitud(), a.altitud(), a.azimut(), a.inclinacion(), a.rotacion());
        return ok("Anclaje n.º " + numero + " registrado para «" + t(a.hito()) + "».");
    }

    @PutMapping("/anclajes")
    public Map<String, Object> editarAnclaje(@RequestBody Anclaje a) {
        exigir("REQ-A-07: solo el administrador gestiona los anclajes de realidad aumentada.", "admin");
        int n = jdbc.update("""
                UPDATE anclaje_ra SET IdRecurso3D = ?, RadioActivacion = ?, Escala = ?, Latitud = ?, Longitud = ?,
                                      AltitudSuelo = ?, Azimut = ?, Inclinacion = ?, Rotacion = ?
                WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ? AND NombreHito = ? AND NumeroAnclaje = ?""",
                t(a.recurso()), a.radio(), a.escala(), a.latitud(), a.longitud(), a.altitud(), a.azimut(), a.inclinacion(),
                a.rotacion(), t(a.estado()), t(a.municipio()), t(a.parroquia()), t(a.hito()), a.numero());
        if (n == 0) throw new IllegalArgumentException("El anclaje no existe.");
        return ok("Anclaje n.º " + a.numero() + " actualizado.");
    }

    @DeleteMapping("/anclajes")
    public Map<String, Object> eliminarAnclaje(@RequestParam String estado, @RequestParam String municipio,
                                               @RequestParam String parroquia, @RequestParam String hito,
                                               @RequestParam int numero) {
        exigir("REQ-A-07: solo el administrador gestiona los anclajes de realidad aumentada.", "admin");
        int n = jdbc.update("""
                DELETE FROM anclaje_ra
                WHERE NombreEstado = ? AND NombreMunicipio = ? AND NombreParroquia = ? AND NombreHito = ? AND NumeroAnclaje = ?""",
                estado, municipio, parroquia, hito, numero);
        if (n == 0) throw new IllegalArgumentException("El anclaje no existe.");
        return ok("Anclaje n.º " + numero + " eliminado.");
    }

    // ------------------------------------------------------------------ M-29 · VA-A-04 «¿Estará abierto cuando llegue?»

    private static final String SQL_LLEGADAS = """
            WITH et AS (
                -- desfase = minutos desde la salida hasta llegar a la etapa: traslados de las etapas
                -- 1..n más las permanencias de las etapas anteriores (suma acumulada con ventana)
                SELECT e.NumeroOrden, e.TiempoTraslado, e.TiempoPermanencia, e.EstadoHito, e.MunicipioHito,
                       e.ParroquiaHito, e.NombreHito, e.CodigoParada,
                       (sum(e.TiempoTraslado + e.TiempoPermanencia) OVER (ORDER BY e.NumeroOrden) - e.TiempoPermanencia)::int AS desfase
                FROM etapa e
                WHERE e.NombreEstado = ? AND e.NombreMunicipio = ? AND e.NombreRuta = ?
            ), ll AS (
                SELECT et.*, (?::date + ?::time) + make_interval(mins => et.desfase) AS llegada FROM et
            )
            SELECT ll.NumeroOrden AS orden, ll.NombreHito AS hito, ll.CodigoParada AS parada,
                   ll.desfase, ll.TiempoTraslado AS traslado, ll.TiempoPermanencia AS permanencia, ll.llegada,
                   (ARRAY['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])[extract(isodow FROM ll.llegada)::int] AS dia,
                   h.EstadoOperativo AS estadooperativo, h.LibreAcceso AS libreacceso,
                   (SELECT string_agg(to_char(v.HoraApertura, 'HH24:MI') || '-' || to_char(v.HoraCierre, 'HH24:MI'), ',' ORDER BY v.HoraApertura)
                      FROM hito_horario_visita v
                     WHERE (v.NombreEstado, v.NombreMunicipio, v.NombreParroquia, v.NombreHito)
                         = (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
                       AND v.DiaSemana = (ARRAY['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])[extract(isodow FROM ll.llegada)::int]
                   ) AS horario
            FROM ll
            LEFT JOIN hito h ON (h.NombreEstado, h.NombreMunicipio, h.NombreParroquia, h.NombreHito)
                              = (ll.EstadoHito, ll.MunicipioHito, ll.ParroquiaHito, ll.NombreHito)
            ORDER BY ll.NumeroOrden""";

    /** Franjas «HH:MM-HH:MM,...» en minutos del día. */
    private static List<int[]> franjas(Object horario) {
        List<int[]> r = new java.util.ArrayList<>();
        if (horario == null || horario.toString().isBlank()) return r;
        for (String f : horario.toString().split(",")) {
            String[] p = f.split("-");
            r.add(new int[] { LocalTime.parse(p[0]).toSecondOfDay() / 60, LocalTime.parse(p[1]).toSecondOfDay() / 60 });
        }
        return r;
    }

    /** null si el hito está abierto toda la visita; si no, el motivo. */
    private static String motivoCerrado(Map<String, Object> e, int salidaMin) {
        if (e.get("hito") == null) return null;                                   // parada de transporte
        if (!"disponible".equals(e.get("estadooperativo"))) return "No disponible (" + e.get("estadooperativo") + ")";
        if (Boolean.TRUE.equals(e.get("libreacceso"))) return null;
        List<int[]> fr = franjas(e.get("horario"));
        if (fr.isEmpty()) return "No abre ese día";
        int llega = salidaMin + ((Number) e.get("desfase")).intValue();
        int sale = llega + ((Number) e.get("permanencia")).intValue();
        for (int[] f : fr) if (llega >= f[0] && sale <= f[1]) return null;
        for (int[] f : fr) if (llega < f[0] && sale > f[0]) return "Llegas antes de que abra";
        for (int[] f : fr) if (llega >= f[0] && llega < f[1]) return "Cierra antes de que termines la visita";
        return llega < fr.get(0)[0] ? "Llegas antes de que abra" : "Ya habrá cerrado";
    }

    @GetMapping("/abierto-al-llegar")
    public Map<String, Object> abiertoAlLlegar(@RequestParam String estado, @RequestParam String municipio,
                                              @RequestParam String ruta, @RequestParam java.time.LocalDate fecha,
                                              @RequestParam LocalTime salida) {
        List<Map<String, Object>> etapas = filas(SQL_LLEGADAS, estado, municipio, ruta, fecha, salida);
        if (etapas.isEmpty()) throw new IllegalArgumentException("La ruta no tiene etapas registradas.");
        int salidaMin = salida.toSecondOfDay() / 60;
        int cerrados = 0;
        for (Map<String, Object> e : etapas) {
            String m = motivoCerrado(e, salidaMin);
            e.put("situacion", e.get("hito") == null ? "Parada de transporte" : m == null ? "Abierto" : m);
            e.put("abierto", m == null);
            if (m != null) cerrados++;
        }
        // Sugerencia: la hora de salida del mismo día, cada 5 minutos, más cercana a la pedida con todos los hitos
        // abiertos (los días de la semana se toman de la salida pedida; los hitos no disponibles no tienen arreglo).
        String sugerencia = null;
        if (cerrados > 0 && etapas.stream().noneMatch(e -> e.get("hito") != null && !"disponible".equals(e.get("estadooperativo")))) {
            Integer mejor = null;
            for (int s = 0; s < 24 * 60; s += 5) {
                final int sal = s;
                if (etapas.stream().allMatch(e -> motivoCerrado(e, sal) == null)
                        && (mejor == null || Math.abs(s - salidaMin) < Math.abs(mejor - salidaMin))) mejor = s;
            }
            if (mejor != null) sugerencia = LocalTime.ofSecondOfDay(mejor * 60L).toString();
        }
        Map<String, Object> r = new java.util.LinkedHashMap<>();
        r.put("etapas", etapas);
        r.put("cerrados", cerrados);
        r.put("sugerencia", sugerencia);
        return r;
    }

    // ------------------------------------------------------------------ M-31 · VA-A-02 check-in por cercanía

    /**
     * Hitos a menos de «radio» metros del teléfono. Distancia horizontal con Haversine (solo
     * NUMERIC, sin extensiones espaciales) y diferencia de altura contra la elevación del hito más
     * su altura dentro de la estructura, que separa hitos de un mismo edificio.
     */
    @GetMapping("/hitos-cercanos")
    public List<Map<String, Object>> hitosCercanos(@RequestParam double latitud, @RequestParam double longitud,
                                                   @RequestParam double elevacion,
                                                   @RequestParam(defaultValue = "50") double radio) {
        return filas("""
                SELECT * FROM (
                    SELECT h.NombreEstado AS estado, h.NombreMunicipio AS municipio, h.NombreParroquia AS parroquia,
                           h.NombreHito AS hito, h.EstadoOperativo AS estadooperativo,
                           round((2 * 6371000 * asin(sqrt(
                                 power(sin(radians(h.Latitud::float8 - ?) / 2), 2)
                               + cos(radians(?)) * cos(radians(h.Latitud::float8))
                               * power(sin(radians(h.Longitud::float8 - ?) / 2), 2))))::numeric, 1) AS distanciam,
                           round((h.Elevacion + coalesce(h.AlturaEnEstructura, 0) - ?::numeric), 1) AS diferenciaalturam
                    FROM hito h
                ) c
                WHERE sqrt(power(c.distanciam, 2) + power(c.diferenciaalturam, 2)) <= ?
                ORDER BY sqrt(power(c.distanciam, 2) + power(c.diferenciaalturam, 2))""",
                latitud, latitud, longitud, elevacion, radio);
    }

    // ------------------------------------------------------------------ reportes

    @GetMapping("/reportes/{codigo}")
    public List<Map<String, Object>> reporte(@PathVariable String codigo) {
        String sql = REPORTES.get(codigo);
        if (sql == null) throw new IllegalArgumentException("Reporte desconocido: " + codigo);
        return filas(sql);
    }
}