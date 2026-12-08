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
 * REQ-B-01 (M-38) · Gestión de la Red Vial: Nodos Viales, Vías y Tramos · Autoría: Aaron Rojas
 *
 *   · Lectura: disponible para los 6 roles operativos (consulta v_tramo_con_desnivel con
 *     Desnivel y PendientePorcentaje derivados según RE-27 / D-10).
 *   · Escritura (altas, cambios y bajas): exclusiva de rol_admin (Capa 1 + Capa 2).
 *   · Transaccionalidad: las altas y ediciones de vías y tramos ejecutan
 *     «SET CONSTRAINTS ALL IMMEDIATE» para verificar en el acto los triggers diferidos
 *     RR-B-05 (a: toda vía tiene >= 1 tramo; b: todo tramo tiene >= 1 modo permitido;
 *     c: toda parada conserva >= 1 tramo) y RR-B-14 (a: parada activa con tramo transitable).
 */
@RestController
@RequestMapping({"/api/red-vial", "/api/b/red-vial"})
public class RedVialController {

    private final JdbcTemplate jdbc;

    public RedVialController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    // =================================================================== DTOs

    public record SolicitudNodo(
            String codigoNodo,
            BigDecimal latitud,
            BigDecimal longitud,
            BigDecimal elevacion
    ) { }

    public record SolicitudTramo(
            String codigoVia,
            Integer numeroTramo,
            BigDecimal longitud,
            String estadoOperativo,
            String trazado,
            String condicionTerreno,
            String codigoNodoInicio,
            String codigoNodoFin,
            List<String> modosPermitidos
    ) { }

    public record SolicitudVia(
            String codigoVia,
            String nombre,
            String tipo,
            List<SolicitudTramo> tramos
    ) { }

    // =================================================================== NODOS VIALES (B-11)

    @GetMapping("/nodos")
    public List<Map<String, Object>> listarNodos() {
        return filas(jdbc, """
                SELECT n.CodigoNodo,
                       n.Latitud,
                       n.Longitud,
                       n.Elevacion,
                       (SELECT COUNT(*) FROM tramo t
                         WHERE t.CodigoNodoInicio = n.CodigoNodo
                            OR t.CodigoNodoFin    = n.CodigoNodo) AS TramosConectados
                  FROM nodo_vial n
                 ORDER BY n.CodigoNodo""");
    }

    @GetMapping("/nodos/{codigoNodo}")
    public Map<String, Object> obtenerNodo(@PathVariable String codigoNodo) {
        String cod = requerido(codigoNodo, "codigoNodo").toUpperCase();
        Map<String, Object> nodo = new LinkedHashMap<>(fila(jdbc,
                "SELECT CodigoNodo, Latitud, Longitud, Elevacion FROM nodo_vial WHERE CodigoNodo = ?", cod));
        nodo.put("tramos", filas(jdbc, """
                SELECT * FROM v_tramo_con_desnivel
                 WHERE CodigoNodoInicio = ? OR CodigoNodoFin = ?
                 ORDER BY CodigoVia, NumeroTramo""", cod, cod));
        return nodo;
    }

    @PostMapping("/nodos")
    public Map<String, Object> crearNodo(@RequestBody SolicitudNodo s) {
        String cod = requerido(s.codigoNodo(), "codigoNodo").toUpperCase();
        jdbc.update("""
                INSERT INTO nodo_vial (CodigoNodo, Latitud, Longitud, Elevacion)
                VALUES (?, ?, ?, ?)""",
                cod, s.latitud(), s.longitud(), s.elevacion());
        return ok("Nodo vial " + cod + " registrado.", "nodo", obtenerNodo(cod));
    }

    @PutMapping("/nodos/{codigoNodo}")
    public Map<String, Object> actualizarNodo(@PathVariable String codigoNodo, @RequestBody SolicitudNodo s) {
        String cod = requerido(codigoNodo, "codigoNodo").toUpperCase();
        int n = jdbc.update("""
                UPDATE nodo_vial
                   SET Latitud = ?, Longitud = ?, Elevacion = ?
                 WHERE CodigoNodo = ?""",
                s.latitud(), s.longitud(), s.elevacion(), cod);
        if (n == 0) {
            throw new IllegalArgumentException("No existe el nodo vial «" + cod + "».");
        }
        return ok("Nodo vial " + cod + " actualizado.", "nodo", obtenerNodo(cod));
    }

    @DeleteMapping("/nodos/{codigoNodo}")
    public Map<String, Object> eliminarNodo(@PathVariable String codigoNodo) {
        String cod = requerido(codigoNodo, "codigoNodo").toUpperCase();
        int n = jdbc.update("DELETE FROM nodo_vial WHERE CodigoNodo = ?", cod);
        if (n == 0) {
            throw new IllegalArgumentException("No existe el nodo vial «" + cod + "».");
        }
        return ok("Nodo vial " + cod + " eliminado.");
    }

    // =================================================================== VÍAS (B-07)

    @GetMapping("/vias")
    public List<Map<String, Object>> listarVias(@RequestParam(required = false) String tipo) {
        if (conTexto(tipo)) {
            return filas(jdbc, """
                    SELECT v.CodigoVia, v.Nombre, v.Tipo,
                           COUNT(t.NumeroTramo) AS TotalTramos,
                           COALESCE(SUM(t.Longitud), 0)::NUMERIC(12,2) AS LongitudTotalMetros,
                           COUNT(*) FILTER (WHERE t.EstadoOperativo = 'habilitado')     AS TramosHabilitados,
                           COUNT(*) FILTER (WHERE t.EstadoOperativo = 'cierre parcial') AS TramosCierreParcial,
                           COUNT(*) FILTER (WHERE t.EstadoOperativo = 'cierre total')   AS TramosCierreTotal
                      FROM via v
                      LEFT JOIN tramo t ON t.CodigoVia = v.CodigoVia
                     WHERE LOWER(v.Tipo) = LOWER(?)
                     GROUP BY v.CodigoVia, v.Nombre, v.Tipo
                     ORDER BY v.CodigoVia""", tipo.trim());
        }
        return filas(jdbc, """
                SELECT v.CodigoVia, v.Nombre, v.Tipo,
                       COUNT(t.NumeroTramo) AS TotalTramos,
                       COALESCE(SUM(t.Longitud), 0)::NUMERIC(12,2) AS LongitudTotalMetros,
                       COUNT(*) FILTER (WHERE t.EstadoOperativo = 'habilitado')     AS TramosHabilitados,
                       COUNT(*) FILTER (WHERE t.EstadoOperativo = 'cierre parcial') AS TramosCierreParcial,
                       COUNT(*) FILTER (WHERE t.EstadoOperativo = 'cierre total')   AS TramosCierreTotal
                  FROM via v
                  LEFT JOIN tramo t ON t.CodigoVia = v.CodigoVia
                 GROUP BY v.CodigoVia, v.Nombre, v.Tipo
                 ORDER BY v.CodigoVia""");
    }

    @GetMapping("/vias/{codigoVia}")
    public Map<String, Object> obtenerVia(@PathVariable String codigoVia) {
        String cod = requerido(codigoVia, "codigoVia").toUpperCase();
        Map<String, Object> via = new LinkedHashMap<>(fila(jdbc,
                "SELECT CodigoVia, Nombre, Tipo FROM via WHERE CodigoVia = ?", cod));
        via.put("tramos", filas(jdbc,
                "SELECT * FROM v_tramo_con_desnivel WHERE CodigoVia = ? ORDER BY NumeroTramo", cod));
        return via;
    }

    /**
     * Alta transaccional de una vía junto con su(s) tramo(s) inicial(es) y modos permitidos.
     * RR-B-05 (a y b) exige al menos 1 tramo en la vía y al menos 1 modo permitido en cada tramo.
     */
    @PostMapping("/vias")
    @Transactional
    public Map<String, Object> crearVia(@RequestBody SolicitudVia s) {
        String cod = requerido(s.codigoVia(), "codigoVia").toUpperCase();
        jdbc.update("INSERT INTO via (CodigoVia, Nombre, Tipo) VALUES (?, ?, ?)",
                cod, requerido(s.nombre(), "nombre"), requerido(s.tipo(), "tipo"));

        if (s.tramos() != null) {
            int correlativo = 1;
            for (SolicitudTramo t : s.tramos()) {
                int num = t.numeroTramo() != null ? t.numeroTramo() : correlativo;
                insertarTramoConModos(cod, num, t);
                correlativo = Math.max(correlativo + 1, num + 1);
            }
        }

        verificarReglasDiferidas(jdbc);
        return ok("Vía " + cod + " creada con éxito.", "via", obtenerVia(cod));
    }

    @PutMapping("/vias/{codigoVia}")
    public Map<String, Object> actualizarVia(@PathVariable String codigoVia, @RequestBody SolicitudVia s) {
        String cod = requerido(codigoVia, "codigoVia").toUpperCase();
        int n = jdbc.update("UPDATE via SET Nombre = ?, Tipo = ? WHERE CodigoVia = ?",
                requerido(s.nombre(), "nombre"), requerido(s.tipo(), "tipo"), cod);
        if (n == 0) {
            throw new IllegalArgumentException("No existe la vía «" + cod + "».");
        }
        return ok("Vía " + cod + " actualizada.", "via", obtenerVia(cod));
    }

    @DeleteMapping("/vias/{codigoVia}")
    @Transactional
    public Map<String, Object> eliminarVia(@PathVariable String codigoVia) {
        String cod = requerido(codigoVia, "codigoVia").toUpperCase();
        int n = jdbc.update("DELETE FROM via WHERE CodigoVia = ?", cod);
        if (n == 0) {
            throw new IllegalArgumentException("No existe la vía «" + cod + "».");
        }
        verificarReglasDiferidas(jdbc);
        return ok("Vía " + cod + " eliminada.");
    }

    // =================================================================== TRAMOS (B-08 / B-09 · v_tramo_con_desnivel)

    @GetMapping("/tramos")
    public List<Map<String, Object>> listarTramos(
            @RequestParam(required = false) String codigoVia,
            @RequestParam(required = false) String estadoOperativo,
            @RequestParam(required = false) String trazado,
            @RequestParam(required = false) String modo) {

        StringBuilder sql = new StringBuilder("SELECT * FROM v_tramo_con_desnivel t WHERE 1=1 ");
        List<Object> params = new ArrayList<>();

        if (conTexto(codigoVia)) {
            sql.append(" AND UPPER(t.CodigoVia) = UPPER(?) ");
            params.add(codigoVia.trim());
        }
        if (conTexto(estadoOperativo)) {
            sql.append(" AND LOWER(t.EstadoOperativo) = LOWER(?) ");
            params.add(estadoOperativo.trim());
        }
        if (conTexto(trazado)) {
            sql.append(" AND LOWER(t.Trazado) = LOWER(?) ");
            params.add(trazado.trim());
        }
        if (conTexto(modo)) {
            sql.append("""
                     AND EXISTS (
                         SELECT 1 FROM tramo_modo_permitido m
                          WHERE (m.CodigoVia, m.NumeroTramo) = (t.CodigoVia, t.NumeroTramo)
                            AND LOWER(m.ModoPermitido) = LOWER(?)
                     )
                    """);
            params.add(modo.trim());
        }

        sql.append(" ORDER BY t.CodigoVia, t.NumeroTramo");
        return filas(jdbc, sql.toString(), params.toArray());
    }

    @GetMapping("/tramos/{codigoVia}/{numeroTramo}")
    public Map<String, Object> obtenerTramo(@PathVariable String codigoVia, @PathVariable int numeroTramo) {
        String cod = requerido(codigoVia, "codigoVia").toUpperCase();
        Map<String, Object> tramo = new LinkedHashMap<>(fila(jdbc,
                "SELECT * FROM v_tramo_con_desnivel WHERE CodigoVia = ? AND NumeroTramo = ?", cod, numeroTramo));
        tramo.put("modos", jdbc.queryForList("""
                SELECT ModoPermitido FROM tramo_modo_permitido
                 WHERE CodigoVia = ? AND NumeroTramo = ?
                 ORDER BY ModoPermitido""", String.class, cod, numeroTramo));
        return tramo;
    }

    @PostMapping("/tramos")
    @Transactional
    public Map<String, Object> crearTramo(@RequestBody SolicitudTramo s) {
        String cod = requerido(s.codigoVia(), "codigoVia").toUpperCase();
        return guardarNuevoTramo(cod, s);
    }

    @PostMapping("/vias/{codigoVia}/tramos")
    @Transactional
    public Map<String, Object> crearTramoEnVia(@PathVariable String codigoVia, @RequestBody SolicitudTramo s) {
        String cod = requerido(codigoVia, "codigoVia").toUpperCase();
        return guardarNuevoTramo(cod, s);
    }

    @PutMapping("/tramos/{codigoVia}/{numeroTramo}")
    @Transactional
    public Map<String, Object> actualizarTramo(
            @PathVariable String codigoVia,
            @PathVariable int numeroTramo,
            @RequestBody SolicitudTramo s) {

        String cod = requerido(codigoVia, "codigoVia").toUpperCase();
        int n = jdbc.update("""
                UPDATE tramo
                   SET Longitud         = ?,
                       EstadoOperativo  = ?,
                       Trazado          = ?,
                       CondicionTerreno = ?,
                       CodigoNodoInicio = ?,
                       CodigoNodoFin    = ?
                 WHERE CodigoVia = ? AND NumeroTramo = ?""",
                s.longitud(),
                requerido(s.estadoOperativo(), "estadoOperativo"),
                requerido(s.trazado(), "trazado"),
                requerido(s.condicionTerreno(), "condicionTerreno"),
                requerido(s.codigoNodoInicio(), "codigoNodoInicio").toUpperCase(),
                requerido(s.codigoNodoFin(), "codigoNodoFin").toUpperCase(),
                cod, numeroTramo);
        if (n == 0) {
            throw new IllegalArgumentException("No existe el tramo " + cod + " #" + numeroTramo + ".");
        }

        if (s.modosPermitidos() != null) {
            jdbc.update("DELETE FROM tramo_modo_permitido WHERE CodigoVia = ? AND NumeroTramo = ?", cod, numeroTramo);
            for (String modo : listaLimpia(s.modosPermitidos())) {
                jdbc.update("""
                        INSERT INTO tramo_modo_permitido (CodigoVia, NumeroTramo, ModoPermitido)
                        VALUES (?, ?, ?)""", cod, numeroTramo, modo);
            }
        }

        verificarReglasDiferidas(jdbc);
        return ok("Tramo " + cod + " #" + numeroTramo + " actualizado.", "tramo", obtenerTramo(cod, numeroTramo));
    }

    @DeleteMapping("/tramos/{codigoVia}/{numeroTramo}")
    @Transactional
    public Map<String, Object> eliminarTramo(@PathVariable String codigoVia, @PathVariable int numeroTramo) {
        String cod = requerido(codigoVia, "codigoVia").toUpperCase();
        int n = jdbc.update("DELETE FROM tramo WHERE CodigoVia = ? AND NumeroTramo = ?", cod, numeroTramo);
        if (n == 0) {
            throw new IllegalArgumentException("No existe el tramo " + cod + " #" + numeroTramo + ".");
        }
        verificarReglasDiferidas(jdbc);
        return ok("Tramo " + cod + " #" + numeroTramo + " eliminado.");
    }

    // =================================================================== Auxiliares privados

    private Map<String, Object> guardarNuevoTramo(String codigoVia, SolicitudTramo s) {
        int numero;
        if (s.numeroTramo() != null) {
            numero = s.numeroTramo();
        } else {
            Integer sig = jdbc.queryForObject(
                    "SELECT COALESCE(MAX(NumeroTramo), 0) + 1 FROM tramo WHERE CodigoVia = ?",
                    Integer.class, codigoVia);
            numero = sig == null ? 1 : sig;
        }
        insertarTramoConModos(codigoVia, numero, s);
        verificarReglasDiferidas(jdbc);
        return ok("Tramo " + codigoVia + " #" + numero + " registrado.", "tramo", obtenerTramo(codigoVia, numero));
    }

    private void insertarTramoConModos(String codigoVia, int numeroTramo, SolicitudTramo s) {
        jdbc.update("""
                INSERT INTO tramo (
                    CodigoVia, NumeroTramo, Longitud, EstadoOperativo, Trazado,
                    CondicionTerreno, CodigoNodoInicio, CodigoNodoFin
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
                codigoVia,
                numeroTramo,
                s.longitud(),
                requerido(s.estadoOperativo(), "estadoOperativo"),
                requerido(s.trazado(), "trazado"),
                requerido(s.condicionTerreno(), "condicionTerreno"),
                requerido(s.codigoNodoInicio(), "codigoNodoInicio").toUpperCase(),
                requerido(s.codigoNodoFin(), "codigoNodoFin").toUpperCase());

        for (String modo : listaLimpia(s.modosPermitidos())) {
            jdbc.update("""
                    INSERT INTO tramo_modo_permitido (CodigoVia, NumeroTramo, ModoPermitido)
                    VALUES (?, ?, ?)""", codigoVia, numeroTramo, modo);
        }
    }
}
