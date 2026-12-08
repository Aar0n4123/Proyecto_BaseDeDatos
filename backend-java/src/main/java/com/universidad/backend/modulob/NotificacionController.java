package com.universidad.backend.modulob;

import static com.universidad.backend.modulob.ApoyoModuloB.*;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.universidad.backend.seguridad.ContextoSeguridad;
import com.universidad.backend.seguridad.SesionActual;

/**
 * VA-B-01 (M-45) · Centro de notificaciones por usuario · Autoría: Aaron Rojas
 *
 * Delega en las funciones de 06a_vistas_consultas.sql:
 *   · fn_vab01_notificaciones_usuario(p_idusuario, p_solo_no_leidas)
 *   · fn_vab01_marcar_notificacion_leida(p_idnotificacion, p_idusuario)
 *   · fn_vab01_marcar_todas_leidas(p_idusuario)
 *
 * La titularidad está blindada tanto en Spring Boot (toma el IdUsuario del token JWT)
 * como en PostgreSQL (RLS pol_notif_propia_sel / pol_notif_propia_upd).
 */
@RestController
@RequestMapping({"/api/notificaciones", "/api/b/notificaciones"})
public class NotificacionController {

    private final JdbcTemplate jdbc;

    public NotificacionController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping
    public List<Map<String, Object>> listar(
            @RequestParam(defaultValue = "false") boolean soloNoLeidas,
            @RequestParam(required = false) Integer idUsuario) {

        SesionActual sesion = ContextoSeguridad.exigir();
        if (sesion.esRol("admin")) {
            if (idUsuario != null) {
                return filas(jdbc, "SELECT * FROM fn_vab01_notificaciones_usuario(?, ?)", idUsuario, soloNoLeidas);
            }
            return filas(jdbc, """
                    SELECT n.IdNotificacion,
                           n.Titulo,
                           n.Mensaje,
                           n.FechaHoraEmision,
                           n.TipoNotificacion,
                           n.EstatusLectura,
                           n.IdUsuario,
                           fn_tipo_actor(n.IdUsuario)   AS TipoActor,
                           fn_nombre_actor(n.IdUsuario) AS Destinatario
                      FROM notificacion n
                     WHERE (? = FALSE OR n.EstatusLectura = 'no leído')
                     ORDER BY (n.EstatusLectura = 'no leído') DESC,
                              n.FechaHoraEmision DESC,
                              n.IdNotificacion DESC
                     LIMIT 200""", soloNoLeidas);
        }

        return filas(jdbc,
                "SELECT * FROM fn_vab01_notificaciones_usuario(?, ?)",
                sesion.idUsuario(), soloNoLeidas);
    }

    @GetMapping("/resumen")
    public Map<String, Object> resumen(@RequestParam(required = false) Integer idUsuario) {
        SesionActual sesion = ContextoSeguridad.exigir();
        if (sesion.esRol("admin") && idUsuario == null) {
            return fila(jdbc, """
                    SELECT COUNT(*) AS Total,
                           COUNT(*) FILTER (WHERE EstatusLectura = 'no leído') AS NoLeidas,
                           COUNT(*) FILTER (WHERE EstatusLectura = 'leído')    AS Leidas
                      FROM notificacion""");
        }
        int idDestino = sesion.esRol("admin") ? idUsuario : sesion.idUsuario();
        return fila(jdbc, """
                SELECT COUNT(*) AS Total,
                       COUNT(*) FILTER (WHERE EstatusLectura = 'no leído') AS NoLeidas,
                       COUNT(*) FILTER (WHERE EstatusLectura = 'leído')    AS Leidas
                  FROM notificacion
                 WHERE IdUsuario = ?""", idDestino);
    }

    @PostMapping("/{idNotificacion}/leer")
    public Map<String, Object> marcarLeidaPost(@PathVariable int idNotificacion) {
        return marcarUnaLeida(idNotificacion);
    }

    @PutMapping("/{idNotificacion}/leer")
    public Map<String, Object> marcarLeidaPut(@PathVariable int idNotificacion) {
        return marcarUnaLeida(idNotificacion);
    }

    @PostMapping("/leer-todas")
    public Map<String, Object> marcarTodasPost() {
        return marcarTodasLeidas();
    }

    @PutMapping("/leer-todas")
    public Map<String, Object> marcarTodasPut() {
        return marcarTodasLeidas();
    }

    private Map<String, Object> marcarUnaLeida(int idNotificacion) {
        SesionActual sesion = ContextoSeguridad.exigir();
        boolean actualizada;
        if (sesion.esRol("admin")) {
            int n = jdbc.update("UPDATE notificacion SET EstatusLectura = 'leído' WHERE IdNotificacion = ?",
                    idNotificacion);
            actualizada = n > 0;
        } else {
            Boolean res = jdbc.queryForObject(
                    "SELECT fn_vab01_marcar_notificacion_leida(?, ?)",
                    Boolean.class, idNotificacion, sesion.idUsuario());
            actualizada = Boolean.TRUE.equals(res);
        }
        if (!actualizada) {
            throw new IllegalArgumentException("No se encontró la notificación #" + idNotificacion + ".");
        }
        return ok("Notificación #" + idNotificacion + " marcada como leída.");
    }

    private Map<String, Object> marcarTodasLeidas() {
        SesionActual sesion = ContextoSeguridad.exigir();
        int total;
        if (sesion.esRol("admin")) {
            total = jdbc.update("UPDATE notificacion SET EstatusLectura = 'leído' WHERE EstatusLectura = 'no leído'");
        } else {
            Integer res = jdbc.queryForObject(
                    "SELECT fn_vab01_marcar_todas_leidas(?)",
                    Integer.class, sesion.idUsuario());
            total = res == null ? 0 : res;
        }
        Map<String, Object> resp = new LinkedHashMap<>(ok("Notificaciones actualizadas."));
        resp.put("actualizadas", total);
        return resp;
    }
}
