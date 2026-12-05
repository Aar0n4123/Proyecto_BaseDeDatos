package com.universidad.backend.moduloc;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Pantallas públicas del módulo C (antes de iniciar sesión) · Autoría: Nadibeth Buiz
 *
 *   M-01 · Cifras reales de la portada del inicio de sesión.
 *   M-02 · Catálogos para los formularios y registro de visitante, guía, comercio e institución
 *          (REQ-C-01 a REQ-C-05). Cada registro llama a una función de la base que crea la
 *          cuenta y el actor en la misma transacción; las reglas (RR-C-01, RR-C-11, CHECK de
 *          RIF, cédula, cuenta, etc.) las hace cumplir PostgreSQL.
 *   El funcionario no se registra solo: lo da de alta su institución (REQ-C-09).
 */
@RestController
@RequestMapping("/api/publico")
public class PublicoController {

    private final JdbcTemplate jdbc;

    public PublicoController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    private List<String> lista(String sql) {
        return jdbc.queryForList(sql, String.class);
    }

    /** Si una regla diferida (RR-C-01, RR-C-11) falla, que falle aquí y no al confirmar. */
    private void verificarReglasDiferidas() {
        jdbc.execute("SET CONSTRAINTS ALL IMMEDIATE");
    }

    private Map<String, Object> usuario(Integer id) {
        return Filas.normalizar(jdbc.queryForMap(
                "SELECT IdUsuario, TipoActor, Identificador, Nombre FROM v_usuario_actor WHERE IdUsuario = ?", id));
    }

    private static String texto(String s) {
        return s == null ? null : s.trim();
    }

    // ------------------------------------------------------------------ M-01

    @GetMapping("/estadisticas")
    public Map<String, Object> estadisticas() {
        return Filas.normalizar(jdbc.queryForMap("""
                SELECT (SELECT count(*) FROM hito)    AS hitos,
                       (SELECT count(*) FROM ruta)    AS rutas,
                       (SELECT count(*) FROM estado)  AS estados,
                       (SELECT count(*) FROM guia)    AS guias,
                       (SELECT count(*) FROM experiencia WHERE CURRENT_DATE BETWEEN FechaActivacion AND FechaVencimiento) AS experiencias"""));
    }

    // ------------------------------------------------------------------ M-02 catálogos

    @GetMapping("/catalogos")
    public Map<String, Object> catalogos() {
        Map<String, Object> c = new LinkedHashMap<>();
        Map<String, List<String>> territorio = new LinkedHashMap<>();
        jdbc.queryForList("SELECT NombreEstado, NombreMunicipio FROM municipio ORDER BY 1, 2").forEach(f ->
                territorio.computeIfAbsent(String.valueOf(f.get("nombreestado")), k -> new java.util.ArrayList<>())
                          .add(String.valueOf(f.get("nombremunicipio"))));
        c.put("territorio", territorio);
        c.put("idiomas", lista("SELECT DISTINCT Idioma FROM guia_idioma UNION SELECT DISTINCT IdiomaNativo FROM visitante ORDER BY 1"));
        c.put("especialidades", lista("SELECT DISTINCT Especialidad FROM guia_especialidad ORDER BY 1"));
        c.put("acreditaciones", lista("SELECT DISTINCT Acreditacion FROM guia ORDER BY 1"));
        c.put("categorias", lista("SELECT DISTINCT CategoriaComercial FROM comercio ORDER BY 1"));
        c.put("tipologias", lista("SELECT DISTINCT Tipologia FROM servicio ORDER BY 1"));
        c.put("paises", lista("SELECT DISTINCT PaisOrigen FROM visitante ORDER BY 1"));
        c.put("niveles", List.of("nacional", "estadal", "municipal", "parroquial"));
        c.put("gruposSanguineos", List.of("A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"));
        return c;
    }

    // ------------------------------------------------------------------ M-02 registro

    public record RegistroVisitante(String tipoDocumento, String numeroDocumento, String nombres, String apellidos,
                                    String paisOrigen, String idiomaNativo, String telefonoEmergencia,
                                    String grupoSanguineo, List<String> accesibilidad, String clave) { }

    @PostMapping("/registro/visitante")
    @Transactional
    public Map<String, Object> registrarVisitante(@RequestBody RegistroVisitante r) {
        Integer id = jdbc.queryForObject("SELECT fn_registrar_visitante(?, ?, ?, ?, ?, ?, ?, ?, ?)", Integer.class,
                texto(r.tipoDocumento()), texto(r.numeroDocumento()), texto(r.nombres()), texto(r.apellidos()),
                texto(r.paisOrigen()), texto(r.idiomaNativo()), texto(r.telefonoEmergencia()),
                texto(r.grupoSanguineo()), r.clave());
        if (r.accesibilidad() != null) {
            for (String a : r.accesibilidad().stream().map(String::trim).filter(s -> !s.isEmpty()).distinct().toList()) {
                jdbc.update("INSERT INTO visitante_accesibilidad (TipoDocumento, NumeroDocumento, Especificacion) VALUES (?, ?, ?)",
                        texto(r.tipoDocumento()), texto(r.numeroDocumento()), a);
            }
        }
        verificarReglasDiferidas();
        return usuario(id);
    }

    public record RegistroGuia(String numeroRTN, String codigoLicencia, String nombres, String apellidos,
                               String acreditacion, Integer aniosTrayectoria, java.math.BigDecimal tarifaHoraria,
                               String estadoZona, String municipioZona, List<String> idiomas,
                               List<String> especialidades, String clave) { }

    @PostMapping("/registro/guia")
    @Transactional
    public Map<String, Object> registrarGuia(@RequestBody RegistroGuia r) {
        Integer id = jdbc.queryForObject(
                "SELECT fn_registrar_guia(?, ?, ?, ?, ?, ?, ?, ?, ?, ?::text[], ?::text[], ?)", Integer.class,
                texto(r.numeroRTN()), texto(r.codigoLicencia()), texto(r.nombres()), texto(r.apellidos()),
                texto(r.acreditacion()), r.aniosTrayectoria(), r.tarifaHoraria(), r.estadoZona(), r.municipioZona(),
                arreglo(r.idiomas()), arreglo(r.especialidades()), r.clave());
        verificarReglasDiferidas();
        return usuario(id);
    }

    public record RegistroComercio(String rif, String razonSocial, String categoria, Integer aforo, String permiso,
                                   String cuenta, String horaApertura, String horaCierre, String clave) { }

    @PostMapping("/registro/comercio")
    @Transactional
    public Map<String, Object> registrarComercio(@RequestBody RegistroComercio r) {
        Integer id = jdbc.queryForObject("SELECT fn_registrar_comercio(?, ?, ?, ?, ?, ?, ?::time, ?::time, ?)", Integer.class,
                texto(r.rif()), texto(r.razonSocial()), texto(r.categoria()), r.aforo(), texto(r.permiso()),
                texto(r.cuenta()), r.horaApertura(), r.horaCierre(), r.clave());
        verificarReglasDiferidas();
        return usuario(id);
    }

    public record RegistroInstitucion(String rif, String denominacion, String nivel, String decreto, String clave,
                                      String cedulaEnlace, String nombresEnlace, String apellidosEnlace,
                                      String cargoEnlace, String correoEnlace, String claveEnlace) { }

    @PostMapping("/registro/institucion")
    @Transactional
    public Map<String, Object> registrarInstitucion(@RequestBody RegistroInstitucion r) {
        Integer id = jdbc.queryForObject("SELECT fn_registrar_institucion(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", Integer.class,
                texto(r.rif()), texto(r.denominacion()), r.nivel(), texto(r.decreto()), r.clave(),
                texto(r.cedulaEnlace()), texto(r.nombresEnlace()), texto(r.apellidosEnlace()), texto(r.cargoEnlace()),
                texto(r.correoEnlace()), r.claveEnlace());
        verificarReglasDiferidas();
        return usuario(id);
    }

    /** Lista de Java → literal de arreglo de PostgreSQL ({"a","b"}), escapando comillas. */
    static String arreglo(List<String> valores) {
        if (valores == null) return "{}";
        StringBuilder sb = new StringBuilder("{");
        for (String v : valores) {
            if (v == null || v.isBlank()) continue;
            if (sb.length() > 1) sb.append(',');
            sb.append('"').append(v.trim().replace("\\", "\\\\").replace("\"", "\\\"")).append('"');
        }
        return sb.append('}').toString();
    }
}
