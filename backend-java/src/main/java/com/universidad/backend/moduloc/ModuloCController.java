package com.universidad.backend.moduloc;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.jdbc.core.JdbcTemplate;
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
 * Módulo C · Actores, comercio y boletería · Autoría: Nadibeth Buiz
 *
 * Expone a la web las vistas, consultas (CON-07, VA-C-01/02/03/05) y reportes (REP-C)
 * creados en 06a_vistas_consultas.sql y 06b_reportes.sql. Toda la lógica está en la
 * base de datos; este controlador solo la llama con consultas parametrizadas («?»).
 *
 * Vistas y reportes se piden por un nombre corto que se traduce con una lista blanca
 * (VISTAS, REPORTES): nunca se concatena en el SQL un texto que venga del navegador.
 */
@RestController
@RequestMapping("/api/c")
public class ModuloCController {

    /** Nombre corto → SELECT de la vista (con su orden por defecto). */
    private static final Map<String, String> VISTAS = Map.of(
            "usuarios",             "SELECT * FROM v_usuario_actor ORDER BY TipoActor, Nombre",
            "visitantes",           "SELECT * FROM v_visitante_perfil ORDER BY Apellidos, Nombres",
            "guias",                "SELECT * FROM v_guia_ficha ORDER BY Apellidos, Nombres",
            "comercios",            "SELECT * FROM v_comercio_ficha ORDER BY RazonSocial",
            "instituciones",        "SELECT * FROM v_institucion_funcionarios ORDER BY DenominacionOficial",
            "servicios",            "SELECT * FROM v_servicio_oferente ORDER BY Tipologia, NombreServicio",
            "experiencias",         "SELECT * FROM v_experiencia_detalle ORDER BY EstadoVigencia DESC, Titulo",
            "credenciales",         "SELECT * FROM v_credencial_detalle ORDER BY FechaHoraProgramada DESC",
            "credenciales-del-dia", "SELECT * FROM v_credenciales_del_dia ORDER BY Validador, HoraProgramada");

    /** REP-C-01 a REP-C-05 (06b_reportes.sql). */
    private static final Map<String, String> REPORTES = Map.of(
            "rep-c-01", "SELECT * FROM v_rep_c01_afluencia_hito ORDER BY Mes DESC, MontoRecaudado DESC",
            "rep-c-02", "SELECT * FROM v_rep_c02_demanda_servicios ORDER BY Periodo DESC, MontoAbonado DESC",
            "rep-c-03", "SELECT * FROM v_rep_c03_desempeno_guias ORDER BY ExperienciasTotales DESC, CalificacionPromedio DESC NULLS LAST",
            "rep-c-04", "SELECT * FROM v_rep_c04_perfil_visitantes ORDER BY Visitantes DESC",
            "rep-c-05", "SELECT * FROM v_rep_c05_control_validaciones ORDER BY Fecha DESC, Asignadas DESC");

    private final JdbcTemplate jdbc;

    public ModuloCController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    private List<Map<String, Object>> filas(String sql, Object... parametros) {
        return Filas.normalizar(jdbc.queryForList(sql, parametros));
    }

    // ------------------------------------------------------------------ vistas y reportes

    @GetMapping("/vistas/{nombre}")
    public List<Map<String, Object>> vista(@PathVariable String nombre) {
        String sql = VISTAS.get(nombre);
        if (sql == null) throw new IllegalArgumentException("Vista desconocida: " + nombre);
        return filas(sql);
    }

    @GetMapping("/reportes/{codigo}")
    public List<Map<String, Object>> reporte(@PathVariable String codigo) {
        String sql = REPORTES.get(codigo);
        if (sql == null) throw new IllegalArgumentException("Reporte desconocido: " + codigo);
        return filas(sql);
    }

    // ------------------------------------------------------------------ datos del usuario conectado

    /** M-07 · Credenciales del visitante (REQ-C-08 R). */
    @GetMapping("/usuarios/{idUsuario}/credenciales")
    public List<Map<String, Object>> credencialesDelVisitante(@PathVariable int idUsuario) {
        return filas("""
                SELECT d.* FROM v_credencial_detalle d
                JOIN visitante v ON (v.TipoDocumento, v.NumeroDocumento) = (d.TipoDocumento, d.NumeroDocumento)
                WHERE v.IdUsuario = ? ORDER BY d.FechaHoraProgramada DESC""", idUsuario);
    }

    /** M-08 · Credenciales que un validador tiene asignadas para hoy (REQ-C-08 R). */
    @GetMapping("/usuarios/{idUsuario}/credenciales-del-dia")
    public List<Map<String, Object>> credencialesDelValidador(@PathVariable int idUsuario) {
        return filas("SELECT * FROM v_credenciales_del_dia WHERE IdUsuarioValidador = ? ORDER BY HoraProgramada", idUsuario);
    }

    /** M-05 · Servicios publicados por un oferente (REQ-C-06 R). */
    @GetMapping("/usuarios/{idUsuario}/servicios")
    public List<Map<String, Object>> serviciosDelOferente(@PathVariable int idUsuario) {
        return filas("SELECT * FROM v_servicio_oferente WHERE IdUsuarioOferente = ? ORDER BY NombreServicio", idUsuario);
    }

    /** M-20 · Funcionarios de una institución (REQ-C-09 R). */
    @GetMapping("/instituciones/{rif}/funcionarios")
    public List<Map<String, Object>> funcionarios(@PathVariable String rif) {
        return filas("""
                SELECT f.CedulaFuncionario, f.Nombres, f.Apellidos, f.Cargo, f.CorreoInstitucional,
                       (f.CedulaFuncionario = i.CedulaEnlace) AS EsEnlace,
                       (SELECT count(*) FROM gestiona g WHERE g.CedulaFuncionario = f.CedulaFuncionario) AS IncidenciasGestionadas
                FROM funcionario f JOIN institucion i ON i.RIFInstitucion = f.RIFInstitucion
                WHERE f.RIFInstitucion = ? ORDER BY EsEnlace DESC, f.Apellidos""", rif);
    }

    /** Lista de rutas para los selectores de las pantallas (lectura del módulo B). */
    @GetMapping("/rutas")
    public List<Map<String, Object>> rutas() {
        return filas("SELECT NombreEstado, NombreMunicipio, NombreRuta FROM ruta ORDER BY NombreEstado, NombreMunicipio, NombreRuta");
    }

    // ------------------------------------------------------------------ consultas y valor agregado

    /** CON-07 (a) · ¿Es auténtica y válida hoy una credencial? (solo consulta) */
    @GetMapping("/credenciales/{codigo}/validar")
    public Map<String, Object> validarCredencial(@PathVariable String codigo,
                                                 @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate fecha) {
        List<Map<String, Object>> r = fecha == null
                ? filas("SELECT * FROM fn_con07_validar_credencial(?)", codigo.trim().toUpperCase())
                : filas("SELECT * FROM fn_con07_validar_credencial(?, ?)", codigo.trim().toUpperCase(), fecha);
        return r.get(0);
    }

    public record SolicitudCanje(int idUsuarioValidador) { }

    /** VA-C-01 · Canje en un paso: valida y marca canjeada en la misma operación. */
    @PostMapping("/credenciales/{codigo}/canjear")
    public Map<String, Object> canjear(@PathVariable String codigo, @RequestBody SolicitudCanje s) {
        SesionActual sesion = ContextoSeguridad.exigir();
        int idValidador = sesion.esRol("admin") ? s.idUsuarioValidador() : sesion.idUsuario();
        return filas("SELECT * FROM fn_canjear_credencial(?, ?)", codigo.trim().toUpperCase(), idValidador).get(0);
    }

    /** REQ-C-08 U · El visitante cancela una credencial emitida (el trigger impide cancelar otra cosa). */
    @PostMapping("/credenciales/{codigo}/cancelar")
    public Map<String, Object> cancelar(@PathVariable String codigo) {
        int n = jdbc.update("UPDATE credencial SET Estatus = 'cancelado' WHERE CodigoCredencial = ? AND Estatus = 'emitido'",
                codigo.trim().toUpperCase());
        if (n == 0) throw new IllegalArgumentException("Solo se puede cancelar una credencial en estatus «emitido».");
        return Map.of("exito", true, "mensaje", "Credencial " + codigo + " cancelada.");
    }

    /** CON-07 (b) · Experiencias vigentes que aplican a una ruta. */
    @GetMapping("/experiencias-vigentes")
    public List<Map<String, Object>> experienciasVigentes(@RequestParam String estado, @RequestParam String municipio,
                                                          @RequestParam String ruta,
                                                          @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate fecha) {
        return fecha == null
                ? filas("SELECT * FROM fn_con07_experiencias_vigentes(?, ?, ?)", estado, municipio, ruta)
                : filas("SELECT * FROM fn_con07_experiencias_vigentes(?, ?, ?, ?)", estado, municipio, ruta, fecha);
    }

    /** VA-C-02 · Buscador de guías para una ruta, priorizando el idioma del visitante. */
    @GetMapping("/guias/buscar")
    public List<Map<String, Object>> buscarGuias(@RequestParam String estado, @RequestParam String municipio,
                                                 @RequestParam String ruta, @RequestParam String idioma,
                                                 @RequestParam(required = false) String especialidad) {
        return filas("SELECT * FROM fn_vac02_buscar_guias(?, ?, ?, ?, ?)",
                estado, municipio, ruta, idioma, especialidad == null || especialidad.isBlank() ? null : especialidad);
    }

    /** VA-C-03 · Experiencias sugeridas para los recorridos en curso de un visitante. */
    @GetMapping("/usuarios/{idUsuario}/experiencias-sugeridas")
    public List<Map<String, Object>> experienciasSugeridas(@PathVariable int idUsuario) {
        return filas("""
                SELECT r.NombreRuta AS RecorridoEnCurso, s.*
                FROM recorrido r
                JOIN visitante v ON (v.TipoDocumento, v.NumeroDocumento) = (r.TipoDocumento, r.NumeroDocumento)
                CROSS JOIN LATERAL fn_vac03_experiencias_sugeridas(r.TipoDocumento, r.NumeroDocumento, r.FechaHoraInicio) s
                WHERE v.IdUsuario = ? AND r.Estatus = 'en curso'""", idUsuario);
    }

    /** VA-C-05 · Bandeja de trabajo del funcionario (tres secciones). */
    @GetMapping("/funcionarios/{cedula}/bandeja")
    public List<Map<String, Object>> bandeja(@PathVariable String cedula) {
        return filas("SELECT * FROM fn_vac05_bandeja_funcionario(?)", cedula);
    }
}
