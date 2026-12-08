package com.universidad.backend.seguridad;

import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.universidad.backend.moduloc.Filas;

/**
 * Capa 3 · API de consulta de la Bitácora de Auditoría · Autoría: Aaron Rojas
 *
 * Acceso exclusivo para rol_admin y rol_auditor (exigido tanto por FiltroJwt como por
 * PostgreSQL mediante SET ROLE + privilegios + RLS). Solo expone endpoints GET (lectura);
 * la bitácora es inmutable por privilegios y por trigger en la base de datos.
 */
@RestController
@RequestMapping("/api/auditoria")
public class AuditoriaController {

    private static final Map<String, String> ORDENES_VALIDOS = Map.ofEntries(
            Map.entry("idbitacora", "IdBitacora"),
            Map.entry("fechahora", "FechaHora"),
            Map.entry("modulo", "Modulo"),
            Map.entry("tablaafectada", "TablaAfectada"),
            Map.entry("operacion", "Operacion"),
            Map.entry("identificador", "Identificador"),
            Map.entry("tipoactor", "TipoActor"),
            Map.entry("rolbd", "RolBD"),
            Map.entry("ipcliente", "IpCliente"),
            Map.entry("claveregistro", "ClaveRegistro")
    );

    private final JdbcTemplate jdbc;

    public AuditoriaController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Consulta filtrada, ordenada y paginada de bitacora_auditoria (consultas 100 % parametrizadas). */
    @GetMapping("/bitacora")
    public Map<String, Object> listar(
            @RequestParam(required = false) String modulo,
            @RequestParam(required = false) String tabla,
            @RequestParam(required = false) String operacion,
            @RequestParam(required = false) String tipoActor,
            @RequestParam(required = false) String identificador,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate desde,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate hasta,
            @RequestParam(required = false) String texto,
            @RequestParam(required = false) String orden,
            @RequestParam(required = false) String direccion,
            @RequestParam(defaultValue = "1") int pagina,
            @RequestParam(defaultValue = "25") int tamano) {

        int pag = Math.max(1, pagina);
        int lim = Math.min(200, Math.max(5, tamano));
        int offset = (pag - 1) * lim;

        StringBuilder where = new StringBuilder(" WHERE 1=1 ");
        List<Object> params = new ArrayList<>();

        if (conTexto(modulo)) {
            where.append(" AND Modulo = ? ");
            params.add(modulo.trim());
        }
        if (conTexto(tabla)) {
            where.append(" AND TablaAfectada = ? ");
            params.add(tabla.trim());
        }
        if (conTexto(operacion)) {
            where.append(" AND Operacion = ? ");
            params.add(operacion.trim().toUpperCase());
        }
        if (conTexto(tipoActor)) {
            where.append(" AND TipoActor = ? ");
            params.add(tipoActor.trim().toLowerCase());
        }
        if (conTexto(identificador)) {
            where.append(" AND Identificador ILIKE ? ");
            params.add("%" + identificador.trim() + "%");
        }
        if (desde != null) {
            where.append(" AND FechaHora >= ? ");
            params.add(Timestamp.valueOf(desde.atStartOfDay()));
        }
        if (hasta != null) {
            where.append(" AND FechaHora < ? ");
            params.add(Timestamp.valueOf(hasta.plusDays(1).atStartOfDay()));
        }
        if (conTexto(texto)) {
            String patron = "%" + texto.trim() + "%";
            where.append("""
                     AND (Detalle ILIKE ?
                          OR ClaveRegistro ILIKE ?
                          OR Identificador ILIKE ?
                          OR TablaAfectada ILIKE ?
                          OR COALESCE(DatosAntes::text, '') ILIKE ?
                          OR COALESCE(DatosDespues::text, '') ILIKE ?)
                    """);
            for (int i = 0; i < 6; i++) params.add(patron);
        }

        Long total = jdbc.queryForObject(
                "SELECT count(*) FROM v_bitacora_auditoria" + where,
                Long.class,
                params.toArray());

        List<Object> paramsPag = new ArrayList<>(params);
        paramsPag.add(lim);
        paramsPag.add(offset);

        String clausulaOrden = construirClausulaOrden(orden, direccion);

        List<Map<String, Object>> filas = Filas.normalizar(jdbc.queryForList("""
                SELECT IdBitacora, FechaHora, Modulo, TablaAfectada, Operacion,
                       IdUsuarioApp, TipoActor, Identificador, RolBD, UsuarioBD, IpCliente,
                       ClaveRegistro, DatosAntes::text AS DatosAntes, DatosDespues::text AS DatosDespues,
                       Detalle
                  FROM v_bitacora_auditoria
                """ + where + clausulaOrden + " LIMIT ? OFFSET ?",
                paramsPag.toArray()));

        Map<String, Object> salida = new LinkedHashMap<>();
        salida.put("filas", filas);
        salida.put("total", total == null ? 0L : total);
        salida.put("pagina", pag);
        salida.put("tamano", lim);
        return salida;
    }

    /** Construye ORDER BY únicamente con columnas de la lista blanca (cero interpolación libre). */
    static String construirClausulaOrden(String orden, String direccion) {
        String clave = conTexto(orden) ? orden.trim().toLowerCase() : "fechahora";
        String columna = ORDENES_VALIDOS.getOrDefault(clave, "FechaHora");
        String dir = "asc".equalsIgnoreCase(direccion == null ? "" : direccion.trim()) ? "ASC" : "DESC";
        if ("IdBitacora".equals(columna)) {
            return " ORDER BY IdBitacora " + dir;
        }
        return " ORDER BY " + columna + " " + dir + " NULLS LAST, IdBitacora " + dir;
    }

    /** Indicadores de auditoría y catálogos disponibles para los selectores de filtros. */
    @GetMapping("/resumen")
    public Map<String, Object> resumen() {
        Map<String, Object> kpis = Filas.normalizar(jdbc.queryForMap("""
                SELECT count(*) AS total,
                       count(*) FILTER (WHERE Operacion = 'INSERT') AS altas,
                       count(*) FILTER (WHERE Operacion = 'UPDATE') AS cambios,
                       count(*) FILTER (WHERE Operacion = 'DELETE') AS borrados,
                       count(*) FILTER (WHERE Operacion = 'LOGIN_OK') AS loginsexitosos,
                       count(*) FILTER (WHERE Operacion = 'LOGIN_FALLIDO') AS loginsfallidos,
                       count(*) FILTER (WHERE FechaHora >= LOCALTIMESTAMP - INTERVAL '24 hours') AS ultimas24h,
                       max(FechaHora) AS ultimoEvento
                  FROM v_bitacora_auditoria"""));

        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("kpis", kpis);
        resp.put("modulos", jdbc.queryForList(
                "SELECT DISTINCT Modulo FROM v_bitacora_auditoria ORDER BY 1", String.class));
        resp.put("tablas", jdbc.queryForList(
                "SELECT DISTINCT TablaAfectada FROM v_bitacora_auditoria ORDER BY 1", String.class));
        resp.put("actores", jdbc.queryForList(
                "SELECT DISTINCT TipoActor FROM v_bitacora_auditoria WHERE TipoActor IS NOT NULL ORDER BY 1", String.class));
        resp.put("operaciones", List.of("INSERT", "UPDATE", "DELETE", "LOGIN_OK", "LOGIN_FALLIDO"));
        resp.put("generadoEn", LocalDateTime.now().toString());
        return resp;
    }

    private static boolean conTexto(String s) {
        return s != null && !s.isBlank();
    }
}
