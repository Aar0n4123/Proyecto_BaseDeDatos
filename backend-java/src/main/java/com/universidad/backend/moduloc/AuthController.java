package com.universidad.backend.moduloc;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import jakarta.servlet.http.HttpServletRequest;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.universidad.backend.seguridad.ContextoSeguridad;
import com.universidad.backend.seguridad.FiltroJwt;
import com.universidad.backend.seguridad.JwtServicio;
import com.universidad.backend.seguridad.SesionActual;

/**
 * REQ-C-01 · Inicio de sesión con JWT (8 h) y auditoría · Autoría: Nadibeth Buiz (base) / Aaron Rojas (Capa 1 y 3)
 *
 * El actor se identifica con su identificador natural y su contraseña:
 *   visitante   → id1 = tipo de documento, id2 = número de documento
 *   guía        → id1 = número RTN,        id2 = código de licencia
 *   comercio    → id1 = RIF
 *   institución → id1 = RIF
 *   funcionario → id1 = cédula
 *   admin       → id1 = usuario interno
 *   auditor     → id1 = usuario interno
 *
 * La contraseña NO se compara en Java: se llama a fn_login_sistema (07_seguridad.sql),
 * que delega en fn_autenticar (04c) con bcrypt dentro de la base y registra cada intento
 * (exitoso o fallido) en bitacora_auditoria. Al autenticar, Spring emite un token JWT
 * firmado (HS256) con expiración de 8 horas.
 */
@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private static final List<String> TIPOS = List.of(
            "visitante", "guia", "comercio", "institucion", "funcionario", "admin", "auditor");

    private final JdbcTemplate jdbc;
    private final JwtServicio jwt;

    public AuthController(JdbcTemplate jdbc, JwtServicio jwt) {
        this.jdbc = jdbc;
        this.jwt = jwt;
    }

    public record SolicitudLogin(String tipoActor, String id1, String id2, String clave) { }

    @PostMapping("/login")
    public ResponseEntity<Map<String, Object>> login(@RequestBody SolicitudLogin s, HttpServletRequest req) {
        if (s.tipoActor() == null || !TIPOS.contains(s.tipoActor().trim().toLowerCase())) {
            throw new IllegalArgumentException("Tipo de actor no válido.");
        }
        if (s.id1() == null || s.id1().isBlank() || s.clave() == null || s.clave().isBlank()) {
            throw new IllegalArgumentException("Escribe tu identificador y tu contraseña.");
        }
        String tipo = s.tipoActor().trim().toLowerCase();
        String id1 = s.id1().trim();
        String id2 = s.id2() == null || s.id2().isBlank() ? null : s.id2().trim();
        String ip = FiltroJwt.extraerIp(req);

        Map<String, Object> fila = jdbc.queryForMap(
                "SELECT Exito, IdUsuario, TipoActor, RolBD, Identificador, Nombre FROM fn_login_sistema(?, ?, ?, ?, ?)",
                tipo, s.clave(), id1, id2, ip);

        boolean exito = Boolean.TRUE.equals(fila.get("exito"));
        if (!exito) {
            // Mismo mensaje para «no existe» y «clave incorrecta»: no se revela qué cuentas existen.
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED)
                    .body(Map.of("error", "Identificador o contraseña incorrectos."));
        }

        Integer idUsuario = ((Number) fila.get("idusuario")).intValue();
        String tipoActor = String.valueOf(fila.get("tipoactor"));
        String rolBd = String.valueOf(fila.get("rolbd"));
        String identificador = String.valueOf(fila.get("identificador"));
        String nombre = String.valueOf(fila.get("nombre"));

        JwtServicio.TokenEmitido emitido = jwt.emitir(idUsuario, tipoActor, rolBd, identificador, nombre);

        Map<String, Object> respuesta = new LinkedHashMap<>();
        respuesta.put("idusuario", idUsuario);
        respuesta.put("tipoactor", tipoActor);
        respuesta.put("rolbd", rolBd);
        respuesta.put("identificador", identificador);
        respuesta.put("nombre", nombre);
        respuesta.put("token", emitido.token());
        respuesta.put("expiraen", emitido.expiraEn());
        return ResponseEntity.ok(respuesta);
    }

    /** Devuelve los datos de la sesión vigente verificada desde el token JWT. */
    @GetMapping("/yo")
    public Map<String, Object> yo() {
        SesionActual s = ContextoSeguridad.exigir();
        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("idusuario", s.idUsuario());
        resp.put("tipoactor", s.tipoActor());
        resp.put("rolbd", s.rolBd());
        resp.put("identificador", s.identificador());
        resp.put("nombre", s.nombre());
        resp.put("expiraen", s.expiraEn());
        return resp;
    }
}
