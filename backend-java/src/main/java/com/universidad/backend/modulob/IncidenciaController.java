package com.universidad.backend.modulob;

import static com.universidad.backend.modulob.ApoyoModuloB.*;

import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.universidad.backend.seguridad.ContextoSeguridad;
import com.universidad.backend.seguridad.SesionActual;

/**
 * REQ-B-06, REQ-B-07 y REQ-B-08 (M-43 / M-44) · Ciclo de vida de incidencias y prórrogas · Autoría: Aaron Rojas
 *
 *   · Reporte (REQ-B-06): visitantes y guías reportan en estatus «preliminar»; funcionarios
 *     nacen «activo» y gestionados por sí mismos (triggers RR-B-10 y RR-B-11 en 04b).
 *   · Validación, descarte y cierre (REQ-B-07): exclusivo de rol_funcionario sobre GESTIONA;
 *     activa alertas VA-B-01 y cierre/reapertura automática de tramo ante severidad «crítico».
 *   · Prórrogas inmutables (REQ-B-08 / RE-18 / RR-B-13): exclusivo del funcionario gestor
 *     mientras la incidencia está «activo»; conserva FechaEstimadaResolucion original.
 *   · Sin eliminación física (REQ-B-06 / REQ-B-08).
 */
@RestController
@RequestMapping({"/api/incidencias", "/api/b/incidencias"})
public class IncidenciaController {

    /**
     * Consulta pública equivalente a v_incidencia_detalle para roles sin privilegio sobre
     * tablas internas de gestión institucional (visitante, guía y comercio en 07_seguridad.sql).
     * Respeta RLS pol_inc_publica (activas, resueltas y preliminares reportadas por el propio actor).
     */
    private static final String SQL_VISTA_PUBLICA = """
            (
                SELECT i.NumeroReporte,
                       i.FechaHoraDeteccion,
                       i.FechaEstimadaResolucion,
                       GREATEST(i.FechaEstimadaResolucion, COALESCE(pr.UltimaProrroga, i.FechaEstimadaResolucion)) AS FechaResolucionVigente,
                       pr.TotalProrrogas AS CantidadProrrogas,
                       i.Narrativa,
                       i.Estatus,
                       i.Severidad,
                       CASE WHEN i.NombreHito IS NOT NULL THEN 'hito'::TEXT ELSE 'tramo'::TEXT END AS TipoObjeto,
                       COALESCE(i.NombreHito, v.Nombre || ' (Tramo ' || i.NumeroTramo || ')')::TEXT AS ObjetoAfectado,
                       i.EstadoHito,
                       i.MunicipioHito,
                       i.ParroquiaHito,
                       i.NombreHito,
                       i.CodigoVia,
                       v.Nombre AS NombreVia,
                       i.NumeroTramo,
                       i.IdUsuarioReporta,
                       fn_tipo_actor(i.IdUsuarioReporta)   AS TipoReportante,
                       fn_nombre_actor(i.IdUsuarioReporta) AS NombreReportante,
                       NULL::VARCHAR   AS CedulaFuncionario,
                       NULL::TEXT      AS NombreGestor,
                       NULL::TIMESTAMP AS FechaHoraValidacion,
                       NULL::TIMESTAMP AS FechaHoraCierre
                  FROM incidencia i
                  LEFT JOIN via v ON v.CodigoVia = i.CodigoVia
                  LEFT JOIN LATERAL (
                      SELECT COUNT(*)                    AS TotalProrrogas,
                             MAX(p.NuevaFechaResolucion) AS UltimaProrroga
                        FROM prorroga p
                       WHERE p.NumeroReporte = i.NumeroReporte
                  ) pr ON TRUE
            ) d
            """;

    private final JdbcTemplate jdbc;

    public IncidenciaController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    // =================================================================== DTOs

    public record NuevaIncidencia(
            LocalDateTime fechaHoraDeteccion,
            LocalDateTime fechaEstimadaResolucion,
            String narrativa,
            String severidad,
            HitoClave hito,
            String estadoHito,
            String municipioHito,
            String parroquiaHito,
            String nombreHito,
            String codigoVia,
            Integer numeroTramo
    ) { }

    public record ValidacionIncidencia(
            String severidad,
            LocalDateTime fechaEstimadaResolucion,
            String narrativa
    ) { }

    public record NuevaProrroga(
            LocalDateTime nuevaFechaResolucion,
            String justificacion
    ) { }

    // =================================================================== LECTURA

    @GetMapping
    public List<Map<String, Object>> listar(
            @RequestParam(required = false) String estatus,
            @RequestParam(required = false) String severidad,
            @RequestParam(required = false) String tipoObjeto,
            @RequestParam(required = false) String codigoVia,
            @RequestParam(required = false) Integer numeroTramo,
            @RequestParam(required = false) String estadoHito,
            @RequestParam(required = false) Boolean soloMias) {

        SesionActual sesion = ContextoSeguridad.exigir();
        String fuente = tieneAccesoGestion(sesion) ? "v_incidencia_detalle d" : SQL_VISTA_PUBLICA;

        StringBuilder sql = new StringBuilder("SELECT d.* FROM ").append(fuente).append(" WHERE 1=1 ");
        List<Object> params = new ArrayList<>();

        if (conTexto(estatus)) {
            sql.append(" AND LOWER(d.Estatus) = LOWER(?) ");
            params.add(estatus.trim());
        }
        if (conTexto(severidad)) {
            sql.append(" AND LOWER(d.Severidad) = LOWER(?) ");
            params.add(severidad.trim());
        }
        if (conTexto(tipoObjeto)) {
            sql.append(" AND LOWER(d.TipoObjeto) = LOWER(?) ");
            params.add(tipoObjeto.trim());
        }
        if (conTexto(codigoVia)) {
            sql.append(" AND UPPER(d.CodigoVia) = UPPER(?) ");
            params.add(codigoVia.trim());
        }
        if (numeroTramo != null) {
            sql.append(" AND d.NumeroTramo = ? ");
            params.add(numeroTramo);
        }
        if (conTexto(estadoHito)) {
            sql.append(" AND LOWER(d.EstadoHito) = LOWER(?) ");
            params.add(estadoHito.trim());
        }
        if (Boolean.TRUE.equals(soloMias)) {
            if (sesion.esRol("funcionario")) {
                sql.append(" AND d.CedulaFuncionario = ? ");
                params.add(sesion.identificador());
            } else if (!sesion.esRol("admin")) {
                sql.append(" AND d.IdUsuarioReporta = ? ");
                params.add(sesion.idUsuario());
            }
        }

        sql.append(" ORDER BY d.FechaHoraDeteccion DESC, d.NumeroReporte DESC");
        return filas(jdbc, sql.toString(), params.toArray());
    }

    @GetMapping("/{numeroReporte}")
    public Map<String, Object> obtener(@PathVariable int numeroReporte) {
        SesionActual sesion = ContextoSeguridad.exigir();
        String fuente = tieneAccesoGestion(sesion) ? "v_incidencia_detalle d" : SQL_VISTA_PUBLICA;
        Map<String, Object> detalle = new LinkedHashMap<>(fila(jdbc,
                "SELECT d.* FROM " + fuente + " WHERE d.NumeroReporte = ?", numeroReporte));
        detalle.put("prorrogas", listarProrrogas(numeroReporte));
        return detalle;
    }

    @GetMapping("/{numeroReporte}/prorrogas")
    public List<Map<String, Object>> listarProrrogas(@PathVariable int numeroReporte) {
        return filas(jdbc, """
                SELECT NumeroProrroga, NuevaFechaResolucion, Justificacion
                  FROM prorroga
                 WHERE NumeroReporte = ?
                 ORDER BY NumeroProrroga ASC""", numeroReporte);
    }

    // =================================================================== REQ-B-06 · REPORTAR INCIDENCIA

    @PostMapping
    @Transactional
    public Map<String, Object> reportar(@RequestBody NuevaIncidencia s) {
        SesionActual sesion = ContextoSeguridad.exigir();
        if (s.fechaEstimadaResolucion() == null) {
            throw new IllegalArgumentException("El campo «fechaEstimadaResolucion» es obligatorio.");
        }

        String estHito = s.hito() != null ? texto(s.hito().estado()) : texto(s.estadoHito());
        String munHito = s.hito() != null ? texto(s.hito().municipio()) : texto(s.municipioHito());
        String parHito = s.hito() != null ? texto(s.hito().parroquia()) : texto(s.parroquiaHito());
        String nomHito = s.hito() != null ? texto(s.hito().nombre()) : texto(s.nombreHito());
        String codVia  = texto(s.codigoVia());
        if (codVia != null) {
            codVia = codVia.toUpperCase();
        }

        Timestamp deteccion = s.fechaHoraDeteccion() == null ? null : Timestamp.valueOf(s.fechaHoraDeteccion());
        Timestamp estimada  = Timestamp.valueOf(s.fechaEstimadaResolucion());

        Integer num = jdbc.queryForObject("""
                INSERT INTO incidencia (
                    FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad,
                    EstadoHito, MunicipioHito, ParroquiaHito, NombreHito,
                    CodigoVia, NumeroTramo, IdUsuarioReporta
                ) VALUES (COALESCE(?, LOCALTIMESTAMP), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                RETURNING NumeroReporte""",
                Integer.class,
                deteccion,
                estimada,
                requerido(s.narrativa(), "narrativa"),
                requerido(s.severidad(), "severidad"),
                estHito, munHito, parHito, nomHito,
                codVia, s.numeroTramo(),
                sesion.idUsuario());

        if (num == null) {
            throw new IllegalStateException("No se pudo generar el número de reporte de la incidencia.");
        }
        return ok("Incidencia #" + num + " registrada con éxito.", "incidencia", obtener(num));
    }

    // =================================================================== REQ-B-07 · VALIDACIÓN, DESCARTE Y CIERRE (rol_funcionario)

    @PostMapping("/{numeroReporte}/confirmar")
    @Transactional
    public Map<String, Object> confirmar(
            @PathVariable int numeroReporte,
            @RequestBody(required = false) ValidacionIncidencia v) {

        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.identificador();

        Integer prelim = jdbc.queryForObject(
                "SELECT COUNT(*) FROM incidencia WHERE NumeroReporte = ? AND Estatus = 'preliminar'",
                Integer.class, numeroReporte);
        if (prelim == null || prelim == 0) {
            throw new IllegalArgumentException(
                    "La incidencia #" + numeroReporte + " no existe o ya no se encuentra en estatus «preliminar».");
        }

        if (v != null && (conTexto(v.severidad()) || v.fechaEstimadaResolucion() != null || conTexto(v.narrativa()))) {
            Timestamp nuevaEstimada = v.fechaEstimadaResolucion() == null
                    ? null : Timestamp.valueOf(v.fechaEstimadaResolucion());
            jdbc.update("""
                    UPDATE incidencia
                       SET Severidad               = COALESCE(?, Severidad),
                           FechaEstimadaResolucion = COALESCE(?, FechaEstimadaResolucion),
                           Narrativa               = COALESCE(?, Narrativa)
                     WHERE NumeroReporte = ? AND Estatus = 'preliminar'""",
                    texto(v.severidad()),
                    nuevaEstimada,
                    texto(v.narrativa()),
                    numeroReporte);
        }

        // trg_gestiona_activar_incidencia (04b) cambia Estatus de 'preliminar' a 'activo'
        // y dispara trg_incidencia_estado_y_alertas (VA-B-01 + cierre total en tramo crítico).
        jdbc.update("""
                INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion)
                SELECT NumeroReporte, ?, GREATEST(LOCALTIMESTAMP, FechaHoraDeteccion)
                  FROM incidencia
                 WHERE NumeroReporte = ?""",
                cedula, numeroReporte);

        return ok("Incidencia #" + numeroReporte + " validada: ahora se encuentra activa bajo tu gestión.",
                "incidencia", obtener(numeroReporte));
    }

    @PostMapping("/{numeroReporte}/descartar")
    @Transactional
    public Map<String, Object> descartar(@PathVariable int numeroReporte) {
        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.identificador();

        Integer prelim = jdbc.queryForObject(
                "SELECT COUNT(*) FROM incidencia WHERE NumeroReporte = ? AND Estatus = 'preliminar'",
                Integer.class, numeroReporte);
        if (prelim == null || prelim == 0) {
            throw new IllegalArgumentException(
                    "La incidencia #" + numeroReporte + " no existe o ya no se encuentra en estatus «preliminar».");
        }

        // Al insertar en GESTIONA con FechaHoraCierre poblada, trg_gestiona_activar_incidencia
        // pasa el reporte preliminar directamente a 'resuelto' sin activarlo ni disparar
        // alertas de incidencia verificada.
        jdbc.update("""
                INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion, FechaHoraCierre)
                SELECT NumeroReporte,
                       ?,
                       GREATEST(LOCALTIMESTAMP, FechaHoraDeteccion),
                       GREATEST(LOCALTIMESTAMP, FechaHoraDeteccion)
                  FROM incidencia
                 WHERE NumeroReporte = ?""",
                cedula, numeroReporte);

        return ok("Reporte preliminar #" + numeroReporte + " descartado y cerrado.",
                "incidencia", obtener(numeroReporte));
    }

    @PostMapping("/{numeroReporte}/cerrar")
    @Transactional
    public Map<String, Object> cerrar(@PathVariable int numeroReporte) {
        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.identificador();

        int n = jdbc.update("""
                UPDATE gestiona
                   SET FechaHoraCierre = GREATEST(LOCALTIMESTAMP, FechaHoraValidacion)
                 WHERE NumeroReporte = ?
                   AND CedulaFuncionario = ?
                   AND FechaHoraCierre IS NULL""",
                numeroReporte, cedula);
        if (n == 0) {
            throw new IllegalArgumentException(
                    "No tienes abierta la gestión activa de la incidencia #" + numeroReporte + ".");
        }
        return ok("Incidencia #" + numeroReporte + " cerrada y marcada como resuelta.",
                "incidencia", obtener(numeroReporte));
    }

    // =================================================================== REQ-B-08 · PRÓRROGAS INMUTABLES (rol_funcionario)

    @PostMapping({"/{numeroReporte}/prorrogas", "/{numeroReporte}/prorroga"})
    @Transactional
    public Map<String, Object> registrarProrroga(
            @PathVariable int numeroReporte,
            @RequestBody NuevaProrroga p) {

        if (p.nuevaFechaResolucion() == null) {
            throw new IllegalArgumentException("El campo «nuevaFechaResolucion» es obligatorio.");
        }
        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.identificador();

        Integer gestionMia = jdbc.queryForObject("""
                SELECT COUNT(*) FROM gestiona
                 WHERE NumeroReporte = ?
                   AND CedulaFuncionario = ?
                   AND FechaHoraCierre IS NULL""",
                Integer.class, numeroReporte, cedula);
        if (gestionMia == null || gestionMia == 0) {
            throw new IllegalArgumentException(
                    "REQ-B-08: solo el funcionario que tiene abierta la gestión de la incidencia #"
                            + numeroReporte + " puede registrar prórrogas.");
        }

        // fn_gestionar_prorroga (04b) asigna NumeroProrroga correlativo, valida estatus 'activo'
        // y fechas estrictamente crecientes (RE-18) sin sobrescribir FechaEstimadaResolucion original.
        Integer numProrroga = jdbc.queryForObject("""
                INSERT INTO prorroga (NumeroReporte, NuevaFechaResolucion, Justificacion)
                VALUES (?, ?, ?)
                RETURNING NumeroProrroga""",
                Integer.class,
                numeroReporte,
                Timestamp.valueOf(p.nuevaFechaResolucion()),
                requerido(p.justificacion(), "justificacion"));

        return ok("Prórroga #" + numProrroga + " registrada en la incidencia #" + numeroReporte + ".",
                "incidencia", obtener(numeroReporte));
    }

    private static boolean tieneAccesoGestion(SesionActual sesion) {
        return sesion.esRol("admin", "institucion", "funcionario");
    }
}
