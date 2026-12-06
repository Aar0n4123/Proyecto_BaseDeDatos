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

import com.universidad.backend.seguridad.JwtServicio;
import com.universidad.backend.seguridad.SesionActual;

import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * Pantallas públicas del módulo C (antes de iniciar sesión) · Autoría: Nadibeth Buiz
 * Integración con Capa 1 y Capa 2 (funciones SECURITY DEFINER y emisión de JWT): Aaron Rojas
 *
 *   M-01 · Cifras reales de la portada del inicio de sesión (fn_publico_estadisticas).
 *   M-02 · Catálogos para formularios (fn_publico_catalogos) y registro de visitante, guía,
 *          comercio e institución (fn_publico_registrar_*), de modo que la cuenta app_rutas
 *          pueda operar con CERO privilegios directos sobre tablas.
 */
@RestController
@RequestMapping("/api/publico")
public class PublicoController {

    private static final TypeReference<Map<String, Object>> TIPO_MAPA = new TypeReference<>() { };

    private final JdbcTemplate jdbc;
    private final JwtServicio jwt;
    private final ObjectMapper mapper;

    public PublicoController(JdbcTemplate jdbc, JwtServicio jwt, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.jwt = jwt;
        this.mapper = mapper;
    }

    private Map<String, Object> conToken(Map<String, Object> filaUsuario) {
        Map<String, Object> u = new LinkedHashMap<>(Filas.normalizar(filaUsuario));
        Integer id = ((Number) u.get("idusuario")).intValue();
        String tipo = String.valueOf(u.get("tipoactor"));
        String rolBd = SesionActual.rolBdDeActor(tipo);
        String identificador = String.valueOf(u.get("identificador"));
        String nombre = String.valueOf(u.get("nombre"));
        JwtServicio.TokenEmitido emitido = jwt.emitir(id, tipo, rolBd, identificador, nombre);
        u.put("rolbd", rolBd);
        u.put("token", emitido.token());
        u.put("expiraen", emitido.expiraEn());
        return u;
    }

    private static String texto(String s) {
        return s == null ? null : s.trim();
    }

    // ------------------------------------------------------------------ M-01

    @GetMapping("/estadisticas")
    public Map<String, Object> estadisticas() {
        return Filas.normalizar(jdbc.queryForMap(
                "SELECT Hitos, Rutas, Estados, Guias, Experiencias FROM fn_publico_estadisticas()"));
    }

    // ------------------------------------------------------------------ M-02 catálogos

    @GetMapping("/catalogos")
    public Map<String, Object> catalogos() {
        String json = jdbc.queryForObject("SELECT fn_publico_catalogos()::text", String.class);
        try {
            return mapper.readValue(json == null ? "{}" : json, TIPO_MAPA);
        } catch (Exception e) {
            throw new IllegalStateException("No se pudieron leer los catálogos públicos.", e);
        }
    }

    // ------------------------------------------------------------------ M-02 registro

    public record RegistroVisitante(String tipoDocumento, String numeroDocumento, String nombres, String apellidos,
                                    String paisOrigen, String idiomaNativo, String telefonoEmergencia,
                                    String grupoSanguineo, List<String> accesibilidad, String clave) { }

    @PostMapping("/registro/visitante")
    @Transactional
    public Map<String, Object> registrarVisitante(@RequestBody RegistroVisitante r) {
        Map<String, Object> u = jdbc.queryForMap(
                "SELECT IdUsuario, TipoActor, Identificador, Nombre FROM fn_publico_registrar_visitante(?, ?, ?, ?, ?, ?, ?, ?, ?::text[], ?)",
                texto(r.tipoDocumento()), texto(r.numeroDocumento()), texto(r.nombres()), texto(r.apellidos()),
                texto(r.paisOrigen()), texto(r.idiomaNativo()), texto(r.telefonoEmergencia()),
                texto(r.grupoSanguineo()), arreglo(r.accesibilidad()), r.clave());
        return conToken(u);
    }

    public record RegistroGuia(String numeroRTN, String codigoLicencia, String nombres, String apellidos,
                               String acreditacion, Integer aniosTrayectoria, java.math.BigDecimal tarifaHoraria,
                               String estadoZona, String municipioZona, List<String> idiomas,
                               List<String> especialidades, String clave) { }

    @PostMapping("/registro/guia")
    @Transactional
    public Map<String, Object> registrarGuia(@RequestBody RegistroGuia r) {
        Map<String, Object> u = jdbc.queryForMap(
                "SELECT IdUsuario, TipoActor, Identificador, Nombre FROM fn_publico_registrar_guia(?, ?, ?, ?, ?, ?, ?, ?, ?, ?::text[], ?::text[], ?)",
                texto(r.numeroRTN()), texto(r.codigoLicencia()), texto(r.nombres()), texto(r.apellidos()),
                texto(r.acreditacion()), r.aniosTrayectoria(), r.tarifaHoraria(), r.estadoZona(), r.municipioZona(),
                arreglo(r.idiomas()), arreglo(r.especialidades()), r.clave());
        return conToken(u);
    }

    public record RegistroComercio(String rif, String razonSocial, String categoria, Integer aforo, String permiso,
                                   String cuenta, String horaApertura, String horaCierre, String clave) { }

    @PostMapping("/registro/comercio")
    @Transactional
    public Map<String, Object> registrarComercio(@RequestBody RegistroComercio r) {
        Map<String, Object> u = jdbc.queryForMap(
                "SELECT IdUsuario, TipoActor, Identificador, Nombre FROM fn_publico_registrar_comercio(?, ?, ?, ?, ?, ?, ?::time, ?::time, ?)",
                texto(r.rif()), texto(r.razonSocial()), texto(r.categoria()), r.aforo(), texto(r.permiso()),
                texto(r.cuenta()), r.horaApertura(), r.horaCierre(), r.clave());
        return conToken(u);
    }

    public record RegistroInstitucion(String rif, String denominacion, String nivel, String decreto, String clave,
                                      String cedulaEnlace, String nombresEnlace, String apellidosEnlace,
                                      String cargoEnlace, String correoEnlace, String claveEnlace) { }

    @PostMapping("/registro/institucion")
    @Transactional
    public Map<String, Object> registrarInstitucion(@RequestBody RegistroInstitucion r) {
        Map<String, Object> u = jdbc.queryForMap(
                "SELECT IdUsuario, TipoActor, Identificador, Nombre FROM fn_publico_registrar_institucion(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                texto(r.rif()), texto(r.denominacion()), r.nivel(), texto(r.decreto()), r.clave(),
                texto(r.cedulaEnlace()), texto(r.nombresEnlace()), texto(r.apellidosEnlace()), texto(r.cargoEnlace()),
                texto(r.correoEnlace()), r.claveEnlace());
        return conToken(u);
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
