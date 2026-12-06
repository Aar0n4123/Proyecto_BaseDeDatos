package com.universidad.backend.moduloc;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.format.annotation.DateTimeFormat;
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

import com.universidad.backend.seguridad.ContextoSeguridad;
import com.universidad.backend.seguridad.SesionActual;

/**
 * Módulo C · Operaciones de las pantallas M-03 a M-08, M-20 y M-21 · Autoría: Nadibeth Buiz
 *
 * Complementa a ModuloCController (consultas y reportes) con las altas, cambios y bajas.
 * Reglas de trabajo:
 *   · Siempre consultas parametrizadas («?»): ningún texto del navegador se concatena al SQL.
 *   · Las reglas del negocio NO se repiten en Java: las hacen cumplir los CHECK, las FK y los
 *     triggers de la base (RR-C-xx). Si una se viola, ManejadorErrores devuelve su mensaje.
 *   · Una operación que toca varias tablas va en @Transactional: o se guarda todo o nada.
 *     Al final se ejecuta SET CONSTRAINTS ALL IMMEDIATE para que los triggers diferidos
 *     (RR-C-01, RR-C-04, RR-C-11) avisen aquí mismo con su mensaje.
 *
 * Pendiente de Aaron (seguridad): exigir el token y que el usuario del token sea el dueño del
 * recurso (hoy el id llega en la ruta, como en el resto de la entrega).
 */
@RestController
@RequestMapping("/api/c")
public class ModuloCAccionesController {

    private final JdbcTemplate jdbc;

    public ModuloCAccionesController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    private List<Map<String, Object>> filas(String sql, Object... p) {
        return Filas.normalizar(jdbc.queryForList(sql, p));
    }

    private Map<String, Object> fila(String sql, Object... p) {
        List<Map<String, Object>> r = filas(sql, p);
        if (r.isEmpty()) throw new IllegalArgumentException("No se encontró el registro solicitado.");
        return r.get(0);
    }

    private void verificarReglasDiferidas() {
        jdbc.execute("SET CONSTRAINTS ALL IMMEDIATE");
    }

    private static String t(String s) {
        return s == null ? null : s.trim();
    }

    private static Map<String, Object> ok(String mensaje) {
        return Map.of("exito", true, "mensaje", mensaje);
    }

    // =================================================================== M-03 · Perfil del visitante

    @GetMapping("/visitantes/{idUsuario}/perfil")
    public Map<String, Object> perfil(@PathVariable int idUsuario) {
        Map<String, Object> p = new LinkedHashMap<>(fila("SELECT * FROM visitante WHERE IdUsuario = ?", idUsuario));
        p.put("accesibilidad", jdbc.queryForList(
                "SELECT Especificacion FROM visitante_accesibilidad WHERE (TipoDocumento, NumeroDocumento) = (?, ?) ORDER BY 1",
                String.class, p.get("tipodocumento"), p.get("numerodocumento")));
        p.put("actividad", fila("""
                SELECT (SELECT count(*) FROM credencial c WHERE (c.TipoDocumento, c.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS credenciales,
                       (SELECT count(*) FROM recorrido r  WHERE (r.TipoDocumento, r.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS recorridos,
                       (SELECT count(*) FROM visita x     WHERE (x.TipoDocumento, x.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS visitas,
                       (SELECT count(*) FROM evaluacion e WHERE (e.TipoDocumento, e.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento)) AS evaluaciones
                FROM visitante v WHERE v.IdUsuario = ?""", idUsuario));
        return p;
    }

    public record CambioPerfil(String nombres, String apellidos, String paisOrigen, String idiomaNativo,
                               String telefonoEmergencia, String grupoSanguineo, List<String> accesibilidad) { }

    /** REQ-C-02 U · El documento (la clave) no se cambia; el resto sí. La accesibilidad se reemplaza completa. */
    @PutMapping("/visitantes/{idUsuario}/perfil")
    @Transactional
    public Map<String, Object> guardarPerfil(@PathVariable int idUsuario, @RequestBody CambioPerfil c) {
        int n = jdbc.update("""
                UPDATE visitante SET Nombres = ?, Apellidos = ?, PaisOrigen = ?, IdiomaNativo = ?,
                                     TelefonoEmergencia = ?, GrupoSanguineo = ?
                WHERE IdUsuario = ?""",
                t(c.nombres()), t(c.apellidos()), t(c.paisOrigen()), t(c.idiomaNativo()),
                t(c.telefonoEmergencia()), t(c.grupoSanguineo()), idUsuario);
        if (n == 0) throw new IllegalArgumentException("No existe el visitante.");
        jdbc.update("""
                DELETE FROM visitante_accesibilidad a USING visitante v
                WHERE (a.TipoDocumento, a.NumeroDocumento) = (v.TipoDocumento, v.NumeroDocumento) AND v.IdUsuario = ?""", idUsuario);
        if (c.accesibilidad() != null) {
            for (String a : c.accesibilidad().stream().map(String::trim).filter(s -> !s.isEmpty()).distinct().toList()) {
                jdbc.update("""
                        INSERT INTO visitante_accesibilidad (TipoDocumento, NumeroDocumento, Especificacion)
                        SELECT TipoDocumento, NumeroDocumento, ? FROM visitante WHERE IdUsuario = ?""", a, idUsuario);
            }
        }
        return perfil(idUsuario);
    }

    /** REQ-C-02 D (condicionado) · Solo si no tiene actividad; las FK RESTRICT lo impiden de todas formas. */
    @DeleteMapping("/visitantes/{idUsuario}")
    @Transactional
    public Map<String, Object> eliminarVisitante(@PathVariable int idUsuario) {
        jdbc.update("DELETE FROM visitante WHERE IdUsuario = ?", idUsuario);
        jdbc.update("DELETE FROM usuario WHERE IdUsuario = ?", idUsuario);
        verificarReglasDiferidas();
        return ok("Perfil eliminado.");
    }

    // =================================================================== M-04 · Guías para una ruta

    @GetMapping("/rutas/detalle")
    public Map<String, Object> detalleRuta(@RequestParam String estado, @RequestParam String municipio, @RequestParam String ruta) {
        return fila("""
                SELECT r.NombreEstado, r.NombreMunicipio, r.NombreRuta, r.NivelDificultad,
                       to_char(r.MejorHorarioInicio, 'HH24:MI') AS MejorHorarioInicio,
                       CASE WHEN EXISTS (SELECT 1 FROM ruta_fija f WHERE (f.NombreEstado, f.NombreMunicipio, f.NombreRuta) = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta))
                            THEN 'fija' ELSE 'dinámica' END AS Tipo,
                       (SELECT count(*) FROM etapa e WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta) = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)) AS Etapas,
                       (SELECT coalesce(sum(e.TiempoTraslado + e.TiempoPermanencia), 0) FROM etapa e
                        WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta) = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)) AS MinutosTotales,
                       (SELECT string_agg(c.NombreCategoria, ', ') FROM clasifica_ruta c
                        WHERE (c.EstadoRuta, c.MunicipioRuta, c.NombreRuta) = (r.NombreEstado, r.NombreMunicipio, r.NombreRuta)) AS Categorias
                FROM ruta r WHERE (r.NombreEstado, r.NombreMunicipio, r.NombreRuta) = (?, ?, ?)""", estado, municipio, ruta);
    }

    /** VA-C-02 enriquecido para M-04: la búsqueda de la base + calificación y experiencias (REP-C-03). */
    @GetMapping("/guias/para-ruta")
    public List<Map<String, Object>> guiasParaRuta(@RequestParam String estado, @RequestParam String municipio,
                                                   @RequestParam String ruta, @RequestParam String idioma,
                                                   @RequestParam(required = false) String especialidad) {
        return filas("""
                SELECT b.*, g.IdUsuario, g.EstadoZona, g.MunicipioZona, g.Acreditacion,
                       d.CalificacionPromedio, d.ExperienciasTotales, d.Evaluaciones
                FROM fn_vac02_buscar_guias(?, ?, ?, ?, ?) b
                JOIN guia g ON (g.NumeroRTN, g.CodigoLicencia) = (b.NumeroRTN, b.CodigoLicencia)
                LEFT JOIN v_rep_c03_desempeno_guias d ON (d.NumeroRTN, d.CodigoLicencia) = (b.NumeroRTN, b.CodigoLicencia)
                ORDER BY b.Posicion""",
                estado, municipio, ruta, idioma, especialidad == null || especialidad.isBlank() ? null : especialidad);
    }

    /** REQ-C-03 R · Ficha completa de un guía. */
    @GetMapping("/guias/{rtn}/{licencia}/ficha")
    public Map<String, Object> fichaGuia(@PathVariable String rtn, @PathVariable String licencia) {
        Map<String, Object> f = new LinkedHashMap<>(fila("""
                SELECT g.*, d.CalificacionPromedio, d.Evaluaciones, d.ExperienciasTotales, d.ExperienciasVigentes
                FROM guia g LEFT JOIN v_rep_c03_desempeno_guias d USING (NumeroRTN, CodigoLicencia)
                WHERE (g.NumeroRTN, g.CodigoLicencia) = (?, ?)""", rtn, licencia));
        f.put("idiomas", jdbc.queryForList("SELECT Idioma FROM guia_idioma WHERE (NumeroRTN, CodigoLicencia) = (?, ?) ORDER BY 1", String.class, rtn, licencia));
        f.put("especialidades", jdbc.queryForList("SELECT Especialidad FROM guia_especialidad WHERE (NumeroRTN, CodigoLicencia) = (?, ?) ORDER BY 1", String.class, rtn, licencia));
        f.put("rutas", filas("""
                SELECT a.EstadoRuta, a.MunicipioRuta, a.NombreRuta FROM adscrito_a a
                WHERE (a.NumeroRTN, a.CodigoLicencia) = (?, ?) ORDER BY a.NombreRuta""", rtn, licencia));
        f.put("servicios", filas("""
                SELECT s.CodigoServicio, s.NombreServicio, s.Tipologia, s.Precio FROM servicio s
                JOIN guia g ON g.IdUsuario = s.IdUsuarioOferente
                WHERE (g.NumeroRTN, g.CodigoLicencia) = (?, ?) ORDER BY s.NombreServicio""", rtn, licencia));
        return f;
    }

    // =================================================================== M-05 · Panel del oferente

    @GetMapping("/oferentes/{idUsuario}/panel")
    public Map<String, Object> panel(@PathVariable int idUsuario) {
        String tipo = jdbc.queryForObject("SELECT fn_tipo_actor(?)", String.class, idUsuario);
        Map<String, Object> p = new LinkedHashMap<>();
        p.put("tipo", tipo);
        switch (tipo == null ? "" : tipo) {
            case "comercio" -> p.put("ficha", fila("""
                    SELECT RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario,
                           to_char(HoraApertura, 'HH24:MI') AS HoraApertura, to_char(HoraCierre, 'HH24:MI') AS HoraCierre,
                           right(CuentaBancaria, 4) AS CuentaUltimos4
                    FROM comercio WHERE IdUsuario = ?""", idUsuario));
            case "guia" -> p.put("ficha", fila("""
                    SELECT NumeroRTN, CodigoLicencia, Nombres, Apellidos, Acreditacion, AniosTrayectoria, TarifaHoraria,
                           EstadoZona, MunicipioZona FROM guia WHERE IdUsuario = ?""", idUsuario));
            case "institucion" -> p.put("ficha", fila("""
                    SELECT i.RIFInstitucion, i.DenominacionOficial, i.NivelTerritorial, i.DecretoAdscripcion, i.CedulaEnlace,
                           f.Nombres || ' ' || f.Apellidos AS Enlace
                    FROM institucion i JOIN funcionario f ON f.CedulaFuncionario = i.CedulaEnlace WHERE i.IdUsuario = ?""", idUsuario));
            default -> throw new IllegalArgumentException("El usuario no es un oferente (comercio, guía o institución).");
        }
        p.put("kpis", fila("""
                SELECT (SELECT count(*) FROM servicio WHERE IdUsuarioOferente = ?) AS servicios,
                       (SELECT count(*) FROM experiencia e
                         WHERE e.RIFComercio = (SELECT RIFComercio FROM comercio WHERE IdUsuario = ?)
                            OR (e.NumeroRTN, e.CodigoLicencia) = (SELECT NumeroRTN, CodigoLicencia FROM guia WHERE IdUsuario = ?)) AS experiencias,
                       (SELECT count(*) FROM credencial WHERE IdUsuarioValidador = ? AND FechaHoraProgramada::date = CURRENT_DATE) AS porvalidarhoy,
                       (SELECT count(*) FROM credencial WHERE IdUsuarioValidador = ? AND FechaHoraProgramada::date = CURRENT_DATE AND Estatus = 'canjeado') AS canjeadashoy,
                       (SELECT coalesce(sum(c.MontoAbonado), 0) FROM credencial c JOIN servicio s USING (CodigoServicio)
                         WHERE s.IdUsuarioOferente = ? AND c.Estatus IN ('emitido', 'canjeado')
                           AND date_trunc('month', c.FechaHoraProgramada) = date_trunc('month', CURRENT_DATE)) AS abonadomes,
                       (SELECT coalesce(sum(c.MontoAbonado), 0) FROM credencial c JOIN servicio s USING (CodigoServicio)
                         WHERE s.IdUsuarioOferente = ? AND c.Estatus IN ('emitido', 'canjeado')
                           AND date_trunc('month', c.FechaHoraProgramada) = date_trunc('month', CURRENT_DATE) - INTERVAL '1 month') AS abonadomesanterior""",
                idUsuario, idUsuario, idUsuario, idUsuario, idUsuario, idUsuario, idUsuario));
        return p;
    }

    /** REQ-C-06 R · Servicios del oferente con su uso (en experiencias / reservado / sin uso). */
    @GetMapping("/oferentes/{idUsuario}/servicios")
    public List<Map<String, Object>> serviciosOferente(@PathVariable int idUsuario) {
        return filas("""
                SELECT s.*, v.EnExperiencias, v.Reservas,
                       (SELECT count(*) FROM credencial c WHERE c.CodigoServicio = s.CodigoServicio AND c.Estatus = 'emitido') AS ReservasPendientes
                FROM servicio s JOIN v_servicio_oferente v USING (CodigoServicio)
                WHERE s.IdUsuarioOferente = ? ORDER BY s.CodigoServicio""", idUsuario);
    }

    public record Servicio(String codigoServicio, String nombreServicio, String tipologia, String descripcion,
                           BigDecimal precio, BigDecimal latitud, BigDecimal longitud, BigDecimal elevacion,
                           Integer idUsuarioOferente) { }

    /** REQ-C-06 C · RR-C-13 (solo comercio, guía o institución) lo verifica su trigger. */
    @PostMapping("/servicios")
    public Map<String, Object> crearServicio(@RequestBody Servicio s) {
        SesionActual sesion = ContextoSeguridad.exigir();
        Integer idOferente = sesion.esRol("admin") ? s.idUsuarioOferente() : sesion.idUsuario();
        jdbc.update("""
                INSERT INTO servicio (CodigoServicio, NombreServicio, Tipologia, Descripcion, Precio, Latitud, Longitud, Elevacion, IdUsuarioOferente)
                VALUES (upper(?), ?, ?, ?, ?, ?, ?, ?, ?)""",
                t(s.codigoServicio()), t(s.nombreServicio()), t(s.tipologia()), t(s.descripcion()), s.precio(),
                s.latitud(), s.longitud(), s.elevacion(), idOferente);
        return ok("Servicio " + t(s.codigoServicio()).toUpperCase() + " publicado.");
    }

    /** REQ-C-06 U · El código (clave) y el oferente no cambian. */
    @PutMapping("/servicios/{codigo}")
    public Map<String, Object> editarServicio(@PathVariable String codigo, @RequestBody Servicio s) {
        int n = jdbc.update("""
                UPDATE servicio SET NombreServicio = ?, Tipologia = ?, Descripcion = ?, Precio = ?,
                                    Latitud = ?, Longitud = ?, Elevacion = ?
                WHERE CodigoServicio = ?""",
                t(s.nombreServicio()), t(s.tipologia()), t(s.descripcion()), s.precio(), s.latitud(), s.longitud(),
                s.elevacion(), codigo);
        if (n == 0) throw new IllegalArgumentException("No existe el servicio " + codigo + ".");
        return ok("Servicio " + codigo + " actualizado.");
    }

    /** REQ-C-06 D · Las FK RESTRICT impiden borrar un servicio incluido en experiencias o con credenciales. */
    @DeleteMapping("/servicios/{codigo}")
    public Map<String, Object> eliminarServicio(@PathVariable String codigo) {
        int n = jdbc.update("DELETE FROM servicio WHERE CodigoServicio = ?", codigo);
        if (n == 0) throw new IllegalArgumentException("No existe el servicio " + codigo + ".");
        return ok("Servicio " + codigo + " eliminado.");
    }

    /** REQ-C-07 R · Experiencias que promueve un comercio o dirige un guía (con su vigencia). */
    @GetMapping("/oferentes/{idUsuario}/experiencias")
    public List<Map<String, Object>> experienciasOferente(@PathVariable int idUsuario) {
        return filas("""
                SELECT d.* FROM v_experiencia_detalle d
                JOIN experiencia e ON (e.Titulo, e.FechaActivacion) = (d.Titulo, d.FechaActivacion)
                WHERE e.RIFComercio = (SELECT RIFComercio FROM comercio WHERE IdUsuario = ?)
                   OR (e.NumeroRTN, e.CodigoLicencia) = (SELECT NumeroRTN, CodigoLicencia FROM guia WHERE IdUsuario = ?)
                ORDER BY CASE d.EstadoVigencia WHEN 'vigente' THEN 1 WHEN 'próxima' THEN 2 ELSE 3 END, d.FechaActivacion DESC""",
                idUsuario, idUsuario);
    }

    // =================================================================== M-06 · Nueva experiencia

    @GetMapping("/rutas/etapas")
    public List<Map<String, Object>> etapas(@RequestParam String estado, @RequestParam String municipio, @RequestParam String ruta) {
        return filas("""
                SELECT e.NumeroOrden, e.EstadoHito, e.MunicipioHito, e.ParroquiaHito, e.NombreHito, e.CodigoParada,
                       p.Nombre AS NombreParada
                FROM etapa e LEFT JOIN parada p ON p.CodigoParada = e.CodigoParada
                WHERE (e.NombreEstado, e.NombreMunicipio, e.NombreRuta) = (?, ?, ?) ORDER BY e.NumeroOrden""",
                estado, municipio, ruta);
    }

    @GetMapping("/rutas/guias")
    public List<Map<String, Object>> guiasDeRuta(@RequestParam String estado, @RequestParam String municipio, @RequestParam String ruta) {
        return filas("""
                SELECT g.NumeroRTN, g.CodigoLicencia, g.Nombres || ' ' || g.Apellidos AS Guia, g.IdUsuario
                FROM adscrito_a a JOIN guia g USING (NumeroRTN, CodigoLicencia)
                WHERE (a.EstadoRuta, a.MunicipioRuta, a.NombreRuta) = (?, ?, ?) ORDER BY g.Apellidos""",
                estado, municipio, ruta);
    }

    public record HitoRef(String estado, String municipio, String parroquia, String nombre) { }

    public record NuevaExperiencia(String titulo, LocalDate fechaActivacion, LocalDate fechaVencimiento, String descripcion,
                                   BigDecimal precioTotal, Integer cupoMaximo, BigDecimal porcentajeDescuento,
                                   String codigoPromocional, String rifComercio, String numeroRTN, String codigoLicencia,
                                   String estadoRuta, String municipioRuta, String nombreRuta,
                                   List<HitoRef> hitos, List<String> servicios) { }

    /** REQ-C-07 C · Experiencia con sus hitos y servicios en una sola transacción.
     *  RE-08 y RD-07/08 → CHECK; RE-05 (al menos un hito o servicio) → RR-C-04 diferido;
     *  RE-09 (cada hito es etapa de la ruta) → RR-C-06. */
    @PostMapping("/experiencias")
    @Transactional
    public Map<String, Object> crearExperiencia(@RequestBody NuevaExperiencia x) {
        String promo = x.codigoPromocional() == null || x.codigoPromocional().isBlank() ? null : x.codigoPromocional().trim().toUpperCase();
        String rif = x.rifComercio() == null || x.rifComercio().isBlank() ? null : x.rifComercio().trim();
        jdbc.update("""
                INSERT INTO experiencia (Titulo, FechaActivacion, Descripcion, PrecioTotal, CupoMaximo, PorcentajeDescuento,
                                         FechaVencimiento, CodigoPromocional, RIFComercio, NumeroRTN, CodigoLicencia,
                                         EstadoRuta, MunicipioRuta, NombreRuta)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                t(x.titulo()), x.fechaActivacion(), t(x.descripcion()), x.precioTotal(), x.cupoMaximo(),
                x.porcentajeDescuento() == null ? BigDecimal.ZERO : x.porcentajeDescuento(), x.fechaVencimiento(),
                promo, rif, x.numeroRTN(), x.codigoLicencia(), x.estadoRuta(), x.municipioRuta(), x.nombreRuta());
        if (x.hitos() != null) {
            for (HitoRef h : x.hitos()) {
                jdbc.update("""
                        INSERT INTO incluye_hito (Titulo, FechaActivacion, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito)
                        VALUES (?, ?, ?, ?, ?, ?)""", t(x.titulo()), x.fechaActivacion(), h.estado(), h.municipio(), h.parroquia(), h.nombre());
            }
        }
        if (x.servicios() != null) {
            for (String s : x.servicios()) {
                jdbc.update("INSERT INTO incluye_servicio (Titulo, FechaActivacion, CodigoServicio) VALUES (?, ?, ?)",
                        t(x.titulo()), x.fechaActivacion(), s);
            }
        }
        verificarReglasDiferidas();
        return ok("Experiencia «" + t(x.titulo()) + "» creada.");
    }

    // =================================================================== M-07 · Compra de credenciales

    @GetMapping("/hitos-con-entrada")
    public List<Map<String, Object>> hitosConEntrada() {
        return filas("SELECT * FROM v_hito_con_entrada ORDER BY NombreEstado, NombreHito");
    }

    @GetMapping("/servicios-reservables")
    public List<Map<String, Object>> serviciosReservables() {
        return filas("""
                SELECT v.CodigoServicio, v.NombreServicio, v.Tipologia, v.Precio, v.TipoOferente, v.Oferente,
                       to_char(c.HoraApertura, 'HH24:MI') AS HoraApertura, to_char(c.HoraCierre, 'HH24:MI') AS HoraCierre
                FROM v_servicio_oferente v LEFT JOIN comercio c ON c.IdUsuario = v.IdUsuarioOferente
                ORDER BY v.NombreServicio""");
    }

    public record NuevaCredencial(int idUsuario, LocalDateTime fechaHora, int beneficiarios, HitoRef hito, String codigoServicio) { }

    /** REQ-C-08 C · La base calcula el monto, asigna el validador (RR-C-02) y revisa el horario (RE-19). */
    @PostMapping("/credenciales")
    public Map<String, Object> emitir(@RequestBody NuevaCredencial n) {
        SesionActual sesion = ContextoSeguridad.exigir();
        int idVisitante = sesion.esRol("admin") ? n.idUsuario() : sesion.idUsuario();
        Map<String, Object> v = fila("SELECT TipoDocumento, NumeroDocumento FROM visitante WHERE IdUsuario = ?", idVisitante);
        HitoRef h = n.hito();
        String codigo = jdbc.queryForObject("SELECT fn_emitir_credencial(?, ?, ?, ?, ?, ?, ?, ?, ?)", String.class,
                v.get("tipodocumento"), v.get("numerodocumento"), n.fechaHora(), n.beneficiarios(),
                h == null ? null : h.estado(), h == null ? null : h.municipio(), h == null ? null : h.parroquia(),
                h == null ? null : h.nombre(), h == null ? n.codigoServicio() : null);
        return fila("SELECT * FROM v_credencial_detalle WHERE CodigoCredencial = ?", codigo);
    }

    // =================================================================== M-08 · Validador

    @GetMapping("/credenciales/{codigo}/experiencias")
    public List<Map<String, Object>> experienciasDeCredencial(@PathVariable String codigo,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate fecha) {
        return filas("SELECT * FROM fn_con07_experiencias_de_credencial(?, ?)",
                codigo.trim().toUpperCase(), fecha == null ? LocalDate.now() : fecha);
    }

    @GetMapping("/credenciales/{codigo}")
    public Map<String, Object> credencial(@PathVariable String codigo) {
        return fila("SELECT * FROM v_credencial_detalle WHERE CodigoCredencial = ?", codigo.trim().toUpperCase());
    }

    // =================================================================== M-20 · Funcionarios y enlace

    @GetMapping("/instituciones/{rif}/ficha")
    public Map<String, Object> fichaInstitucion(@PathVariable String rif) {
        return fila("SELECT * FROM v_institucion_funcionarios WHERE RIFInstitucion = ?", rif);
    }

    @GetMapping("/instituciones/{rif}/funcionarios-detalle")
    public List<Map<String, Object>> funcionariosDetalle(@PathVariable String rif) {
        return filas("""
                SELECT f.CedulaFuncionario, f.Nombres, f.Apellidos, f.Cargo, f.CorreoInstitucional, f.IdUsuario,
                       (f.CedulaFuncionario = i.CedulaEnlace) AS EsEnlace,
                       (SELECT count(*) FROM gestiona g JOIN incidencia x USING (NumeroReporte)
                         WHERE g.CedulaFuncionario = f.CedulaFuncionario AND x.Estatus = 'activo') AS Activas,
                       (SELECT count(*) FROM gestiona g JOIN incidencia x USING (NumeroReporte)
                         WHERE g.CedulaFuncionario = f.CedulaFuncionario AND x.Estatus = 'resuelto') AS Cerradas
                FROM funcionario f JOIN institucion i ON i.RIFInstitucion = f.RIFInstitucion
                WHERE f.RIFInstitucion = ? ORDER BY EsEnlace DESC, f.Apellidos, f.Nombres""", rif);
    }

    public record Funcionario(String cedula, String nombres, String apellidos, String cargo, String correo, String clave) { }

    @PostMapping("/instituciones/{rif}/funcionarios")
    @Transactional
    public Map<String, Object> registrarFuncionario(@PathVariable String rif, @RequestBody Funcionario f) {
        jdbc.queryForObject("SELECT fn_registrar_funcionario(?, ?, ?, ?, ?, ?, ?)", Integer.class,
                rif, t(f.cedula()), t(f.nombres()), t(f.apellidos()), t(f.cargo()), t(f.correo()), f.clave());
        verificarReglasDiferidas();
        return ok("Funcionario " + t(f.cedula()).toUpperCase() + " registrado.");
    }

    @PutMapping("/funcionarios/{cedula}")
    public Map<String, Object> editarFuncionario(@PathVariable String cedula, @RequestBody Funcionario f) {
        int n = jdbc.update("UPDATE funcionario SET Nombres = ?, Apellidos = ?, Cargo = ?, CorreoInstitucional = lower(?) WHERE CedulaFuncionario = ?",
                t(f.nombres()), t(f.apellidos()), t(f.cargo()), t(f.correo()), cedula);
        if (n == 0) throw new IllegalArgumentException("No existe el funcionario " + cedula + ".");
        return ok("Datos de " + cedula + " actualizados.");
    }

    public record Enlace(String cedula) { }

    /** REQ-C-05 U · TIENE_ENLACE (RE-31): exactamente uno; al designar a otro, el anterior deja de serlo.
     *  La FK compuesta (CedulaEnlace, RIFInstitucion) obliga a que el enlace pertenezca a la institución. */
    @PutMapping("/instituciones/{rif}/enlace")
    public Map<String, Object> designarEnlace(@PathVariable String rif, @RequestBody Enlace e) {
        jdbc.update("UPDATE institucion SET CedulaEnlace = ? WHERE RIFInstitucion = ?", e.cedula(), rif);
        return ok("Enlace designado: " + e.cedula() + ".");
    }

    /** REQ-C-09 D · No se puede borrar al enlace (RE-31) ni a quien gestionó incidencias (FK RESTRICT). */
    @DeleteMapping("/funcionarios/{cedula}")
    @Transactional
    public Map<String, Object> eliminarFuncionario(@PathVariable String cedula) {
        Integer esEnlace = jdbc.queryForObject("SELECT count(*) FROM institucion WHERE CedulaEnlace = ?", Integer.class, cedula);
        if (esEnlace != null && esEnlace > 0) {
            throw new IllegalArgumentException("RE-31: " + cedula + " es el enlace de su institución. Designa otro enlace antes de eliminarlo.");
        }
        List<Integer> ids = jdbc.queryForList("SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = ?", Integer.class, cedula);
        if (ids.isEmpty()) throw new IllegalArgumentException("No existe el funcionario " + cedula + ".");
        Integer id = ids.get(0);
        jdbc.update("DELETE FROM funcionario WHERE CedulaFuncionario = ?", cedula);
        jdbc.update("DELETE FROM usuario WHERE IdUsuario = ?", id);
        verificarReglasDiferidas();
        return ok("Funcionario " + cedula + " eliminado.");
    }

    // =================================================================== M-21 · Bandeja del funcionario

    /** VA-C-05 con los datos que muestra cada tarjeta (quién reportó, prórrogas, validación). */
    @GetMapping("/funcionarios/{cedula}/bandeja-detalle")
    public List<Map<String, Object>> bandejaDetalle(@PathVariable String cedula) {
        return filas("""
                SELECT b.*, i.NombreHito, i.CodigoVia, i.NumeroTramo,
                       CASE WHEN i.NombreHito IS NOT NULL THEN 'Hito' ELSE 'Tramo' END AS TipoAfectado,
                       fn_nombre_actor(i.IdUsuarioReporta) AS Reporta, fn_tipo_actor(i.IdUsuarioReporta) AS TipoReporta,
                       (SELECT count(*) FROM prorroga p WHERE p.NumeroReporte = b.NumeroReporte) AS Prorrogas,
                       (SELECT max(g.FechaHoraValidacion) FROM gestiona g WHERE g.NumeroReporte = b.NumeroReporte) AS FechaHoraValidacion
                FROM fn_vac05_bandeja_funcionario(?) b JOIN incidencia i ON i.NumeroReporte = b.NumeroReporte""", cedula);
    }

    public record AccionFuncionario(String cedula, LocalDateTime nuevaFecha, String justificacion) { }

    /** REQ-B-07 · Confirmar un reporte preliminar: el funcionario lo valida (GESTIONA) y pasa a «activo». */
    @PostMapping("/incidencias/{numero}/confirmar")
    @Transactional
    public Map<String, Object> confirmar(@PathVariable int numero, @RequestBody AccionFuncionario a) {
        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.esRol("admin") ? a.cedula() : sesion.identificador();
        int n = jdbc.update("UPDATE incidencia SET Estatus = 'activo' WHERE NumeroReporte = ? AND Estatus = 'preliminar'", numero);
        if (n == 0) throw new IllegalArgumentException("La incidencia " + numero + " ya no está preliminar.");
        jdbc.update("INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion) VALUES (?, ?, LOCALTIMESTAMP)", numero, cedula);
        return ok("Incidencia " + numero + " confirmada: ahora está activa y en tu gestión.");
    }

    /** Descartar un reporte preliminar: queda validado por el funcionario y cerrado en el acto («resuelto»). */
    @PostMapping("/incidencias/{numero}/descartar")
    @Transactional
    public Map<String, Object> descartar(@PathVariable int numero, @RequestBody AccionFuncionario a) {
        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.esRol("admin") ? a.cedula() : sesion.identificador();
        Integer prelim = jdbc.queryForObject("SELECT count(*) FROM incidencia WHERE NumeroReporte = ? AND Estatus = 'preliminar'", Integer.class, numero);
        if (prelim == null || prelim == 0) throw new IllegalArgumentException("La incidencia " + numero + " ya no está preliminar.");
        jdbc.update("INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion) VALUES (?, ?, LOCALTIMESTAMP)", numero, cedula);
        jdbc.update("UPDATE gestiona SET FechaHoraCierre = LOCALTIMESTAMP WHERE NumeroReporte = ? AND CedulaFuncionario = ?", numero, cedula);
        return ok("Reporte " + numero + " descartado y cerrado.");
    }

    /** REQ-B-08 · Prórroga: el trigger de la base numera la prórroga y mueve la fecha estimada. */
    @PostMapping("/incidencias/{numero}/prorroga")
    @Transactional
    public Map<String, Object> prorroga(@PathVariable int numero, @RequestBody AccionFuncionario a) {
        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.esRol("admin") ? a.cedula() : sesion.identificador();
        Integer mia = jdbc.queryForObject("SELECT count(*) FROM gestiona WHERE NumeroReporte = ? AND CedulaFuncionario = ? AND FechaHoraCierre IS NULL",
                Integer.class, numero, cedula);
        if (mia == null || mia == 0) throw new IllegalArgumentException("Solo el funcionario que gestiona la incidencia puede otorgar prórrogas.");
        jdbc.update("INSERT INTO prorroga (NumeroReporte, NuevaFechaResolucion, Justificacion) VALUES (?, ?, ?)",
                numero, a.nuevaFecha(), t(a.justificacion()));
        return ok("Prórroga registrada para la incidencia " + numero + ".");
    }

    /** Cerrar la gestión: el trigger de GESTIONA pasa la incidencia a «resuelto». */
    @PostMapping("/incidencias/{numero}/cerrar")
    public Map<String, Object> cerrar(@PathVariable int numero, @RequestBody AccionFuncionario a) {
        SesionActual sesion = ContextoSeguridad.exigir();
        String cedula = sesion.esRol("admin") ? a.cedula() : sesion.identificador();
        int n = jdbc.update("UPDATE gestiona SET FechaHoraCierre = LOCALTIMESTAMP WHERE NumeroReporte = ? AND CedulaFuncionario = ? AND FechaHoraCierre IS NULL",
                numero, cedula);
        if (n == 0) throw new IllegalArgumentException("No tienes abierta la gestión de la incidencia " + numero + ".");
        return ok("Incidencia " + numero + " cerrada.");
    }

    // =================================================================== Fichas propias (REQ-C-03/04/05/09 U) y contraseña

    @GetMapping("/funcionarios/{cedula}/ficha")
    public Map<String, Object> fichaFuncionario(@PathVariable String cedula) {
        return fila("""
                SELECT f.*, i.DenominacionOficial, (i.CedulaEnlace = f.CedulaFuncionario) AS EsEnlace
                FROM funcionario f JOIN institucion i USING (RIFInstitucion) WHERE f.CedulaFuncionario = ?""", cedula);
    }

    public record CambioComercio(String razonSocial, String categoria, Integer aforo, String permiso, String cuenta,
                                 String horaApertura, String horaCierre) { }

    /** REQ-C-04 U · Si la cuenta llega vacía se conserva la actual (nunca se envía completa al navegador). */
    @PutMapping("/comercios/{rif}")
    public Map<String, Object> editarComercio(@PathVariable String rif, @RequestBody CambioComercio c) {
        int n = jdbc.update("""
                UPDATE comercio SET RazonSocial = ?, CategoriaComercial = ?, Aforo = ?, NumeroPermisoSanitario = ?,
                       CuentaBancaria = coalesce(nullif(?, ''), CuentaBancaria), HoraApertura = ?::time, HoraCierre = ?::time
                WHERE RIFComercio = ?""",
                t(c.razonSocial()), t(c.categoria()), c.aforo(), t(c.permiso()), t(c.cuenta()), c.horaApertura(), c.horaCierre(), rif);
        if (n == 0) throw new IllegalArgumentException("No existe el comercio " + rif + ".");
        return ok("Ficha del comercio actualizada.");
    }

    public record CambioGuia(String nombres, String apellidos, String acreditacion, Integer aniosTrayectoria,
                             BigDecimal tarifaHoraria, String estadoZona, String municipioZona,
                             List<String> idiomas, List<String> especialidades) { }

    /** REQ-C-03 U · Idiomas y especialidades se reemplazan completos; RR-C-11 exige al menos uno de cada uno. */
    @PutMapping("/guias/{rtn}/{licencia}")
    @Transactional
    public Map<String, Object> editarGuia(@PathVariable String rtn, @PathVariable String licencia, @RequestBody CambioGuia g) {
        int n = jdbc.update("""
                UPDATE guia SET Nombres = ?, Apellidos = ?, Acreditacion = ?, AniosTrayectoria = ?, TarifaHoraria = ?,
                                EstadoZona = ?, MunicipioZona = ?
                WHERE (NumeroRTN, CodigoLicencia) = (?, ?)""",
                t(g.nombres()), t(g.apellidos()), t(g.acreditacion()), g.aniosTrayectoria(), g.tarifaHoraria(),
                g.estadoZona(), g.municipioZona(), rtn, licencia);
        if (n == 0) throw new IllegalArgumentException("No existe el guía " + rtn + ".");
        jdbc.update("DELETE FROM guia_idioma WHERE (NumeroRTN, CodigoLicencia) = (?, ?)", rtn, licencia);
        jdbc.update("DELETE FROM guia_especialidad WHERE (NumeroRTN, CodigoLicencia) = (?, ?)", rtn, licencia);
        jdbc.update("INSERT INTO guia_idioma SELECT DISTINCT ?, ?, trim(x) FROM unnest(?::text[]) x WHERE trim(x) <> ''",
                rtn, licencia, PublicoController.arreglo(g.idiomas()));
        jdbc.update("INSERT INTO guia_especialidad SELECT DISTINCT ?, ?, trim(x) FROM unnest(?::text[]) x WHERE trim(x) <> ''",
                rtn, licencia, PublicoController.arreglo(g.especialidades()));
        verificarReglasDiferidas();
        return ok("Ficha del guía actualizada.");
    }

    public record CambioInstitucion(String denominacion, String nivel, String decreto) { }

    @PutMapping("/instituciones/{rif}")
    public Map<String, Object> editarInstitucion(@PathVariable String rif, @RequestBody CambioInstitucion c) {
        int n = jdbc.update("UPDATE institucion SET DenominacionOficial = ?, NivelTerritorial = ?, DecretoAdscripcion = ? WHERE RIFInstitucion = ?",
                t(c.denominacion()), c.nivel(), t(c.decreto()), rif);
        if (n == 0) throw new IllegalArgumentException("No existe la institución " + rif + ".");
        return ok("Ficha de la institución actualizada.");
    }

    public record CambioClave(String actual, String nueva) { }

    /** REQ-C-01 U · fn_seg_cambiar_clave valida titularidad de sesión + bcrypt + mínimo 8 caracteres. */
    @PostMapping("/usuarios/{idUsuario}/clave")
    public Map<String, Object> cambiarClave(@PathVariable int idUsuario, @RequestBody CambioClave c) {
        jdbc.queryForList("SELECT fn_seg_cambiar_clave(?, ?, ?)", idUsuario, c.actual(), c.nueva());
        return ok("Contraseña actualizada.");
    }

    // =================================================================== Reportes (datos auxiliares de los gráficos)

    @GetMapping("/reportes/rep-c-04/necesidades")
    public List<Map<String, Object>> necesidades() {
        return filas("SELECT * FROM v_rep_c04_necesidades ORDER BY Visitantes DESC, Especificacion");
    }

    @GetMapping("/reportes/rep-c-05/horas")
    public List<Map<String, Object>> canjesPorHora() {
        return filas("SELECT * FROM v_rep_c05_canjes_por_hora ORDER BY Fecha, Hora");
    }

    // =================================================================== Notificaciones (lectura; tabla del módulo B)

    @GetMapping("/usuarios/{idUsuario}/notificaciones")
    public List<Map<String, Object>> notificaciones(@PathVariable int idUsuario) {
        return filas("""
                SELECT IdNotificacion, Titulo, Mensaje, FechaHoraEmision, TipoNotificacion, EstatusLectura
                FROM notificacion WHERE IdUsuario = ? ORDER BY FechaHoraEmision DESC LIMIT 12""", idUsuario);
    }

    @PostMapping("/usuarios/{idUsuario}/notificaciones/leidas")
    public Map<String, Object> marcarLeidas(@PathVariable int idUsuario) {
        jdbc.update("UPDATE notificacion SET EstatusLectura = 'leído' WHERE IdUsuario = ? AND EstatusLectura <> 'leído'", idUsuario);
        return ok("Notificaciones marcadas como leídas.");
    }
}
