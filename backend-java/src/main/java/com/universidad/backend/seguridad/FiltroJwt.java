package com.universidad.backend.seguridad;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import tools.jackson.databind.ObjectMapper;

/**
 * Filtro de autenticación JWT y control de acceso por rol (Capa 1) · Autoría: Aaron Rojas
 *
 * Se ejecuta en toda petición HTTP hacia /api/**:
 *   1. Extrae la IP real del cliente para la bitácora.
 *   2. Permite pasar rutas públicas (/api/auth/login, /api/publico/**) sin token.
 *   3. En toda ruta protegida, valida «Authorization: Bearer <token>» (HS256, 8 h).
 *   4. Aplica la matriz de autorización por rol y titularidad (AutorizacionReglas).
 *   5. Propaga SesionActual a ContextoSeguridad para que DataSourceSeguridadConfig ejecute SET ROLE.
 *   6. Limpia siempre el ThreadLocal al terminar la petición.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class FiltroJwt extends OncePerRequestFilter {

    private final JwtServicio jwt;
    private final ObjectMapper mapper;

    public FiltroJwt(JwtServicio jwt, ObjectMapper mapper) {
        this.jwt = jwt;
        this.mapper = mapper;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        String ip = extraerIp(req);
        ContextoSeguridad.fijarIp(ip);
        try {
            if (AutorizacionReglas.esPublica(req)) {
                chain.doFilter(req, res);
                return;
            }
            String token = extraerBearer(req);
            SesionActual sesion = jwt.verificar(token, ip);
            AutorizacionReglas.verificar(req, sesion);
            ContextoSeguridad.fijar(sesion);
            chain.doFilter(req, res);
        } catch (ErrorSeguridad e) {
            escribirError(res, e);
        } finally {
            ContextoSeguridad.limpiar();
        }
    }

    private void escribirError(HttpServletResponse res, ErrorSeguridad e) throws IOException {
        res.setStatus(e.getEstado().value());
        res.setCharacterEncoding(StandardCharsets.UTF_8.name());
        res.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(res.getWriter(), Map.of("error", e.getMessage()));
    }

    private static String extraerBearer(HttpServletRequest req) {
        String h = req.getHeader("Authorization");
        if (h != null && h.regionMatches(true, 0, "Bearer ", 0, 7)) {
            return h.substring(7).trim();
        }
        return null;
    }

    public static String extraerIp(HttpServletRequest req) {
        String xff = req.getHeader("X-Forwarded-For");
        if (xff != null && !xff.isBlank()) {
            return xff.split(",")[0].trim();
        }
        return req.getRemoteAddr();
    }
}
