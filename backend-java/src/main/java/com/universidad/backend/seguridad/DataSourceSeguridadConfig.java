package com.universidad.backend.seguridad;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.sql.Statement;

import javax.sql.DataSource;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.BeansException;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.datasource.DelegatingDataSource;

/**
 * Puente Capa 1 → Capa 2 y Capa 3 · Autoría: Aaron Rojas
 *
 * Envuelve el DataSource (HikariCP) para que TODA conexión usada por cualquier módulo
 * (A, B, C o Auditoría — con o sin @Transactional):
 *   1. Ejecute «SET ROLE rol_<actor>» según el token JWT vigente (validado contra lista blanca).
 *   2. Fije las variables de sesión «app.id_usuario», «app.tipo_actor», «app.identificador»,
 *      «app.rol_bd» y «app.ip_cliente» que consumen las políticas RLS y el trigger de bitácora.
 *   3. Al cerrar la conexión (devolverla al pool), ejecute SIEMPRE «RESET ROLE» y limpie
 *      las variables de sesión para impedir cualquier fuga de permisos entre peticiones.
 */
@Configuration
public class DataSourceSeguridadConfig implements BeanPostProcessor {

    private static final Logger LOG = LoggerFactory.getLogger(DataSourceSeguridadConfig.class);

    private final boolean activarSetRole;

    public DataSourceSeguridadConfig(
            @Value("${app.seguridad.bd.activar-set-role:true}") boolean activarSetRole) {
        this.activarSetRole = activarSetRole;
    }

    @Override
    public Object postProcessAfterInitialization(Object bean, String beanName) throws BeansException {
        if (bean instanceof DataSource ds && !(bean instanceof DataSourceConRol)) {
            return new DataSourceConRol(ds, activarSetRole);
        }
        return bean;
    }

    private static final class DataSourceConRol extends DelegatingDataSource {

        private final boolean activarSetRole;

        DataSourceConRol(DataSource destino, boolean activarSetRole) {
            super(destino);
            this.activarSetRole = activarSetRole;
        }

        @Override
        public Connection getConnection() throws SQLException {
            return preparar(super.getConnection());
        }

        @Override
        public Connection getConnection(String username, String password) throws SQLException {
            return preparar(super.getConnection(username, password));
        }

        private Connection preparar(Connection real) throws SQLException {
            if (!activarSetRole) {
                return real;
            }
            SesionActual sesion = ContextoSeguridad.actual();
            String ip = ContextoSeguridad.ipActual();
            if (sesion == null && (ip == null || ip.isBlank())) {
                return real;
            }

            try {
                if (sesion != null) {
                    aplicarContexto(real, sesion);
                } else {
                    aplicarSoloIp(real, ip);
                }
            } catch (SQLException e) {
                // Si falla la preparación, se cierra la conexión real para no filtrarla al pool.
                try {
                    real.close();
                } catch (SQLException cierre) {
                    e.addSuppressed(cierre);
                }
                throw e;
            }

            return envolverParaResetAlCerrar(real);
        }

        private static void aplicarContexto(Connection conn, SesionActual s) throws SQLException {
            if (!SesionActual.ROLES_BD_VALIDOS.contains(s.rolBd())) {
                throw new SQLException("Rol de base de datos no autorizado: " + s.rolBd());
            }
            // Lista blanca estricta verificada arriba: no hay concatenación de datos del usuario.
            try (Statement st = conn.createStatement()) {
                st.execute("SET ROLE " + s.rolBd());
            }
            try (PreparedStatement ps = conn.prepareStatement("""
                    SELECT set_config('app.id_usuario', ?, false),
                           set_config('app.tipo_actor', ?, false),
                           set_config('app.identificador', ?, false),
                           set_config('app.rol_bd', ?, false),
                           set_config('app.ip_cliente', ?, false)""")) {
                ps.setString(1, s.idUsuario() == null ? "" : String.valueOf(s.idUsuario()));
                ps.setString(2, texto(s.tipoActor()));
                ps.setString(3, texto(s.identificador()));
                ps.setString(4, texto(s.rolBd()));
                ps.setString(5, texto(s.ipCliente()));
                ps.execute();
            }
        }

        private static void aplicarSoloIp(Connection conn, String ip) throws SQLException {
            try (PreparedStatement ps = conn.prepareStatement("SELECT set_config('app.ip_cliente', ?, false)")) {
                ps.setString(1, texto(ip));
                ps.execute();
            }
        }

        private static void limpiarContexto(Connection conn) {
            try {
                if (conn.isClosed()) return;
                if (!conn.getAutoCommit()) {
                    try {
                        conn.rollback();
                    } catch (SQLException ignored) {
                        // Si ya estaba en estado limpio o sin transacción pendiente, se continúa.
                    }
                }
                try (Statement st = conn.createStatement()) {
                    st.execute("RESET ROLE");
                    st.execute("""
                            SELECT set_config('app.id_usuario', '', false),
                                   set_config('app.tipo_actor', '', false),
                                   set_config('app.identificador', '', false),
                                   set_config('app.rol_bd', '', false),
                                   set_config('app.ip_cliente', '', false)""");
                }
            } catch (SQLException e) {
                LOG.warn("No se pudo ejecutar RESET ROLE al devolver la conexión al pool: {}", e.getMessage());
            }
        }

        private static Connection envolverParaResetAlCerrar(Connection real) {
            return (Connection) Proxy.newProxyInstance(
                    Connection.class.getClassLoader(),
                    new Class<?>[] { Connection.class },
                    (proxy, method, args) -> {
                        if ("close".equals(method.getName())) {
                            limpiarContexto(real);
                            real.close();
                            return null;
                        }
                        if ("unwrap".equals(method.getName()) && args != null && args.length == 1
                                && args[0] == Connection.class) {
                            return real;
                        }
                        try {
                            return method.invoke(real, args);
                        } catch (InvocationTargetException e) {
                            throw e.getTargetException();
                        }
                    });
        }

        private static String texto(String v) {
            return v == null ? "" : v;
        }
    }
}
