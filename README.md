# RutasVenezuela

Plataforma web de turismo cultural para Venezuela: hitos, rutas fijas y dinámicas, red vial y transporte, incidencias, guías locales, comercios, experiencias promocionales y boletería digital con validación por código QR.

**Segunda entrega · Sistemas de Bases de Datos (INFO-02012) · UCAB · NRC 17392 · Grupo 5 · 8 de diciembre de 2026**

| Integrante | Módulo y responsabilidades |
|---|---|
| **Nadibeth Buiz** | Coordinación e integración · Módulo C (actores, comercio y boletería) · frontend (estructura, diseño y componente de tablas) · documentación de autoría |
| **Stephany Trias** | Módulo A (territorio, hitos y experiencia del visitante) · preparación de la defensa |
| **Aaron Rojas** | Módulo B (rutas, red vial, transporte e incidencias) · repositorio · seguridad y auditoría (los tres módulos) |

---

## 1. Arquitectura

```
Navegador (Vue 3 + TypeScript, puerto 5173)
   │  /api/**  con «Authorization: Bearer <JWT>»
   ▼
Spring Boot 4 (Java 21, puerto 8081) ── FiltroJwt → reglas por rol y titularidad
   │  JdbcTemplate, consultas parametrizadas; en cada conexión: SET ROLE rol_<actor>
   ▼
PostgreSQL 17 en Supabase (PL/pgSQL)
   · 48 tablas · 106 triggers · 101 funciones · 5 procedimientos · 32 vistas · 40 índices secundarios
   · reglas de negocio en CHECK, FK y triggers · seguridad por fila · bitácora inmutable
```

La lógica del negocio vive en la base de datos: la aplicación no repite reglas, solo llama a las funciones y vistas y muestra el mensaje que devuelve el gestor cuando una regla se viola (por ejemplo, `RR-C-09: el canje está fuera del horario…`).

## 2. Ambiente de desarrollo único y requisitos previos

Todo el equipo desarrolla y despliega sobre un **ambiente único y estandarizado**:

- **SGBD:** **PostgreSQL 17** hospedado en **Supabase** (zona horaria `America/Caracas`, conexión TLS `sslmode=require`, extensiones `pgcrypto` y `pg_cron`). El esquema completo vive en `database/*.sql` y Hibernate se mantiene en `ddl-auto=validate` para no alterar tablas ni restricciones.
- **Backend:** **Java 21+** (JDK, no JRE; con un JRE Maven falla con «No compiler is provided») + **Spring Boot 4.2.0** con Maven Wrapper (`mvnw` / `mvnw.cmd`).
- **Frontend:** **Node.js 22+** (`^22.18.0 || >=24.12.0`) con npm, **Vue 3.5**, **TypeScript 6** y **Vite 8**.
- **Arranque rápido:** Windows para `iniciar.bat` (en otros sistemas se arrancan backend y frontend por separado, ver 4.4).

## 3. Base de datos: orden de ejecución

Ejecutar en el **SQL Editor de Supabase**, en este orden, cada archivo completo:

| # | Archivo | Contenido | Autoría |
|---|---|---|---|
| 1 | `database/00_reinicio.sql` | Borra el esquema anterior (solo para reinstalar desde cero) | Aaron Rojas |
| 2 | `database/01_modulo_a_stephany.sql` | DDL del módulo A con CHECK de dominio | Stephany Trias |
| 3 | `database/02_modulo_b_aaron.sql` | DDL del módulo B | Aaron Rojas |
| 4 | `database/03_modulo_c_nadibeth.sql` | DDL del módulo C | Nadibeth Buiz |
| 5 | `database/04a_triggers_stephany.sql` | FK entre módulos y triggers del módulo A (RR-A-01 a RR-A-08, VA-A-01) | Stephany Trias |
| 6 | `database/04b_triggers_aaron.sql` | FK entre módulos y triggers del módulo B (RR-B-03 a RR-B-14, REQ-B-08) | Aaron Rojas |
| 7 | `database/04c_triggers_nadibeth.sql` | Triggers del módulo C, login con bcrypt, canje (VA-C-01) y vencimiento (VA-C-04) | Nadibeth Buiz |
| 8 | `database/05_datos_prueba.sql` | Datos del módulo A | Stephany Trias |
| 9 | `database/05b_datos_modulos_b_c.sql` | Datos de los módulos B y C | Nadibeth Buiz |
| 10 | `database/06a_vistas_consultas.sql` | Atributos derivados, las 7 consultas complejas y el valor agregado (secciones A, B y C) | Los tres, por sección |
| 11 | `database/06b_reportes.sql` | Los 14 reportes como vistas (secciones A, B y C) | Los tres, por sección |
| 12 | `database/06c_web_modulo_c.sql` | Funciones de la web del módulo C (registro, emisión de credenciales) y VA-C-04 diario con pg_cron | Nadibeth Buiz |
| 13 | `database/07_seguridad.sql` | Roles, cuentas, privilegios, seguridad por fila y bitácora de auditoría | Aaron Rojas |
| 14 | `database/08a_indices_procedimientos_modulo_a.sql` | Módulo A: 8 índices secundarios, procedimiento con cursor explícito (`sp_cerrar_recorridos_inactivos`) y nombres PK_/AK_/FK_/DOM_/EXP_ | Stephany Trias |
| 15 | `database/08b_indices_procedimientos_modulo_b.sql` | Módulo B: 12 índices secundarios (FKs, parciales y bandeja) y 2 procedimientos (`sp_notificar_afectados_incidencia` con cursor explícito y `sp_registrar_prorroga_incidencia`) | Aaron Rojas |
| 16 | `database/08c_indices_procedimientos_modulo_c.sql` | Módulo C: 15 índices (compuestos, basados en función y parcial), procedimientos con cursor explícito (`sp_vencer_credenciales`, `sp_cancelar_credenciales_hito`), división relacional y nombres PK_/AK_/FK_/DOM_/EXP_ | Nadibeth Buiz |

> **Suite de pruebas opcional (sin residuos):** `database/09b_pruebas_modulo_b.sql` ejecuta 61 comprobaciones positivas y negativas del Módulo B y Seguridad dentro de una subtransacción que se revierte automáticamente al terminar (`APROBADO · 61/61`).

**Verificación** (al terminar, en el SQL Editor):

```sql
SELECT (SELECT count(*) FROM pg_tables WHERE schemaname = 'public')                        AS tablas,         -- 48
       (SELECT count(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid
         WHERE NOT t.tgisinternal AND c.relnamespace = 'public'::regnamespace)              AS triggers,       -- 106
       (SELECT count(*) FROM pg_proc WHERE pronamespace = 'public'::regnamespace
           AND prokind = 'f')                                                               AS funciones,      -- 101
       (SELECT count(*) FROM pg_proc WHERE pronamespace = 'public'::regnamespace
           AND prokind = 'p')                                                               AS procedimientos, -- 5
       (SELECT count(*) FROM pg_views WHERE schemaname = 'public')                          AS vistas,         -- 32
       (SELECT count(*) FROM pg_indexes WHERE schemaname = 'public'
           AND indexname LIKE 'idx_%')                                                      AS indices;        -- 40
```

Se recomienda fijar la zona horaria de Venezuela para que horarios, canjes y vencimientos usen la hora local:

```sql
ALTER DATABASE postgres SET timezone TO 'America/Caracas';
```

### Datos de prueba

80 hitos con 283 horarios, 12 estados, 34 municipios, 95 parroquias, 25 eventos, 40 anclajes de realidad aumentada, 17 rutas (11 fijas y 6 dinámicas) con 57 etapas, 74 tramos, 15 paradas, 40 visitantes, 12 guías, 12 comercios, 6 instituciones, 14 funcionarios, 25 servicios, 12 experiencias, 88 recorridos, 270 visitas, 149 evaluaciones, 62 credenciales, 14 incidencias y 37 notificaciones. Todos los datos cumplen las reglas de los tres módulos.

## 4. Puesta en marcha

### 4.1 Backend

1. Crear `backend-java/src/main/resources/application.properties` (**no se sube a GitHub**; está en `.gitignore`):

   ```properties
   server.port=8081
   spring.datasource.url=jdbc:postgresql://<host-del-pooler-de-supabase>:5432/postgres?prepareThreshold=0&sslmode=require
   spring.datasource.username=app_rutas.<project_ref>
   spring.datasource.password=<contraseña>
   spring.jpa.hibernate.ddl-auto=validate
   # Seguridad (Aaron Rojas): secreto del JWT (mínimo 32 caracteres) y SET ROLE por petición
   app.seguridad.jwt.secreto=<secreto-largo>
   app.seguridad.jwt.expiracion-horas=8
   app.seguridad.bd.activar-set-role=true
   ```

2. La contraseña de la base se comparte por mensaje privado, nunca en el repositorio ni en capturas.

### 4.2 Frontend

```bash
cd frontend-vue
npm install
```

Instala Vue, Vue Router, Axios y **jsQR** (lector de códigos QR del validador).

### 4.3 Arrancar todo (Windows)

Doble clic en `iniciar.bat`: abre el backend (puerto 8081) y el frontend (puerto 5173). Luego abrir **http://localhost:5173**.

### 4.4 Arrancar por separado

```bash
cd backend-java && ./mvnw spring-boot:run      # Windows: mvnw.cmd spring-boot:run
cd frontend-vue && npm run dev
```

Vite redirige `/api` al puerto 8081 (`vite.config.ts`).

## 5. Cuentas de demostración

Contraseña de todas las cuentas de actores: **`Rutas2026`**.

| Actor | Cómo entra | Cuenta |
|---|---|---|
| Visitante | Cédula | `18765432` (Ana Karina Pérez Rondón) |
| Guía | RTN + código de licencia | `RTN-0100231` + `LIC-DC-0451` (Alejandro Ugueto Blanco) |
| Comercio | RIF | `J-40123456-7` (Café Imperial del Centro C.A.) |
| Institución | RIF | `G-20003456-1` (Instituto del Patrimonio Cultural) |
| Funcionario | Cédula | `V-19456321` (Héctor Salazar Uzcátegui) |
| Administrador | Usuario interno | `admin` / `AdminRutas2026` |
| Auditor | Usuario interno | `auditor` / `AuditorRutas2026` |

En modo desarrollo, el enlace «Usar cuenta de prueba» del login rellena la cuenta del tipo elegido. Las cuentas internas de administrador y auditor (tabla `cuenta_sistema`, `07_seguridad.sql`) acceden a la bitácora de auditoría; además, `admin` gestiona la red vial, paradas y rutas fijas del Módulo B y consulta los reportes estratégicos.

## 6. Requerimientos implementados

### 6.1 Las 7 consultas complejas (`06a_vistas_consultas.sql`)

| Consulta | Objeto en la base | Autoría |
|---|---|---|
| CON-01 Ficha integral de un hito y rutas que lo incluyen | `fn_con01_ficha_hito` | Stephany Trias |
| CON-02 Rutas por categoría y territorio | `fn_con02_rutas_por_categoria_territorio` | Aaron Rojas |
| CON-03 Servicios a lo largo de una ruta | `fn_con03_servicios_en_ruta` | Aaron Rojas |
| CON-04 Valoraciones, seguridad y comentarios de una ruta | `fn_con04_valoraciones_ruta` | Stephany Trias |
| CON-05 Recursos de realidad aumentada cercanos (Haversine) | `fn_con05_recursos_ra_cercanos` | Stephany Trias |
| CON-06 Paradas de una ruta y estado de las vías adyacentes | `fn_con06_paradas_y_estado_vial_ruta` | Aaron Rojas |
| CON-07 Autenticidad de credenciales y experiencias vigentes | `fn_con07_validar_credencial`, `fn_con07_experiencias_vigentes`, `fn_con07_experiencias_de_credencial` | Nadibeth Buiz |

### 6.2 Valor agregado

| Módulo A (Stephany) | Módulo B (Aaron) | Módulo C (Nadibeth) |
|---|---|---|
| VA-A-01 Aviso de hitos no disponibles (trigger) | VA-B-01 Centro de notificaciones | VA-C-01 Canje en un paso (`fn_canjear_credencial`) |
| VA-A-02 Agenda cultural por territorio | VA-B-02 Calculadora dinámica de ruta | VA-C-02 Buscador de guías por idioma |
| VA-A-03 Hitos disponibles por categoría | VA-B-03 Búsqueda de rutas accesibles | VA-C-03 Experiencias sugeridas al iniciar un recorrido |
| VA-A-04 Historial del visitante | | VA-C-04 Vencimiento automático de credenciales (pg_cron) |
| | | VA-C-05 Bandeja del funcionario |

### 6.3 Los 14 reportes (`06b_reportes.sql`)

| Módulo A (Stephany) | Módulo B (Aaron) | Módulo C (Nadibeth) |
|---|---|---|
| REP-A-01 Conservación de hitos | REP-B-01 Incidencias por región | REP-C-01 Afluencia y recaudación por hito |
| REP-A-02 Ranking de evaluaciones | REP-B-02 Transitabilidad de tramos | REP-C-02 Demanda de servicios |
| REP-A-03 Afluencia de visitas | REP-B-03 Estado de paradas | REP-C-03 Desempeño de guías |
| REP-A-04 Eventos por región y mes | REP-B-04 Demanda de rutas | REP-C-04 Perfil de visitantes y accesibilidad |
| REP-A-05 Recorridos completados y abandonados | | REP-C-05 Control de validaciones |

En la web, cada reporte de los módulos **A** (`REP-A-01..05`, plantilla `ReporteA.vue`), **B** (`REP-B-01..04`) y **C** (`REP-C-01..05`) comparte el marco `ReporteMarco.vue` con filtros, indicadores, gráfico, fila de totales, «Descargar ficha» (ficha técnica en HTML con fuente, filtros y datos), CSV y «Exportar PDF».

### 6.4 Pantallas web del módulo A (Stephany Trias)

Backend: `moduloa/ModuloAController.java` (`/api/a/**`). Frontend: `views/a/`.

| Pantalla | Rol | Qué hace |
|---|---|---|
| Explorar / Hitos (`HitosView.vue`) | Visitante, institución, admin | Tabla de hitos con filtros; ficha integral **CON-01**; modelos 3D cercanos **CON-05** (Haversine); CRUD de hitos solo para el administrador (REQ-A-03) |
| Agenda cultural / Eventos (`EventosView.vue`) | Visitante (lectura), institución y admin (CRUD) | Eventos con su hito sede (REQ-A-06, `se_celebra_en`) |
| Mis recorridos (`RecorridosView.vue`) | Visitante | Iniciar una ruta y terminarla como completada o abandonada (REQ-A-08) |
| Mis visitas (`VisitasView.vue`) | Visitante | Registrar el paso por un hito (REQ-A-09) |
| Valoraciones (`ValoracionesView.vue`) | Visitante | Evaluar rutas completadas o hitos visitados (RR-A-09) y **CON-04** valoraciones de una ruta |
| REP-A-01 a REP-A-05 (`reportes/RepA0x.vue`) | Admin, institución, guía | Filtros por territorio, indicadores, top 5 y tabla |

### 6.5 Pantallas web del módulo C (prototipos de la primera entrega)

| Pantalla | Qué hace |
|---|---|
| M-01 Inicio de sesión | Por tipo de actor; ilustración del Salto Ángel con la guacamaya que sigue el puntero |
| M-02 Registro | Visitante, guía, comercio e institución con su enlace (3 pasos) |
| M-03 Mi perfil | Datos del visitante, accesibilidad y actividad |
| M-04 Guías para tu ruta | VA-C-02 con ficha del guía |
| M-05 Panel del oferente | Ficha, indicadores, CRUD de servicios y experiencias |
| M-06 Nueva experiencia | Ruta, guía, hitos y servicios con reglas en vivo |
| M-07 Credenciales | Compra, listado y QR de cada credencial |
| M-08 Validador | Escaneo con cámara o código y canje en un paso |
| M-15 a M-19 | Reportes REP-C-01 a REP-C-05 |
| M-20 Funcionarios y enlace | CRUD de funcionarios y designación del enlace |
| M-21 Bandeja | Confirmar, descartar, prorrogar y cerrar incidencias |

Componente reutilizable `TablaDatos.vue`: búsqueda, orden por columna, paginado, CSV y PDF.

### 6.6 Pantallas web del módulo B y auditoría (Aaron Rojas)

| Pantalla | Ruta / Qué hace |
|---|---|
| M-10 Explorador de rutas | `/b/rutas` · Consulta `CON-02` por categoría, estado y municipio |
| M-11 Servicios en ruta | `/b/rutas` · Consulta `CON-03` por tipología, radio Haversine y etapa actual |
| M-14 Paradas y estado vial | `/b/rutas` · Consulta `CON-06` de paradas de una ruta y tramos adyacentes |
| M-38 Red vial | `/b/red-vial` · CRUD de nodos 3D, vías (con tramo inicial `RR-B-05`) y tramos con desnivel/modos (`REQ-B-01`) |
| M-39 Paradas y transbordos | `/b/red-vial` · CRUD de paradas (`v_parada_estado`), `DisponibleTransbordo`, tramos asociados e hitos cercanos (`REQ-B-02`) |
| M-40 / M-41 Rutas fijas y dinámicas | `/b/rutas` · CRUD transaccional de rutas fijas (`admin`), rutas dinámicas (`visitante`) y editor de etapas + `transita` (`REQ-B-03..05`) |
| M-42 Calculadora de ruta | `/b/rutas` · `VA-B-02` con duración, distancia, costo base y desglose acumulado etapa por etapa |
| M-43 / M-44 Incidencias y prórrogas | `/b/incidencias` · Reporte hito/tramo, validación, cierre, descarte y prórrogas inmutables crecientes (`REQ-B-06..08`, sin borrado físico) |
| M-45 Centro de notificaciones | `/b/notificaciones` · Bandeja `VA-B-01` por usuario (y vista global `admin`), filtros y marcado individual/masivo sincronizado con la cabecera |
| M-46 Rutas accesibles | `/b/rutas` · Búsqueda avanzada `VA-B-03` por equipamiento de paradas, trazado accesible y modos permitidos |
| M-47 a M-50 Reportes B | `/reportes/rep-b-01` a `/reportes/rep-b-04` · Reportes estratégicos `REP-B-01` a `REP-B-04` |
| Bitácora de auditoría | `/auditoria/bitacora` · Exclusiva `admin` y `auditor`: KPIs, filtros combinables, ordenamiento en servidor, comparador Antes vs. Después, CSV y PDF |

## 7. Seguridad y auditoría (Aaron Rojas)

1. **Aplicación:** login con el identificador natural del actor; la contraseña se verifica dentro de la base con bcrypt (`fn_autenticar`, `fn_login_sistema`); token JWT HS256 de 8 horas; cada endpoint exige su rol y que el recurso sea del usuario.
2. **Base de datos:** un rol por actor más `rol_admin` y `rol_auditor`; la cuenta de la aplicación hace `SET ROLE` al rol del usuario en cada petición; privilegios por tabla, columna, vista y función; seguridad por fila (RLS) en 30 tablas; API automática de Supabase cerrada.
3. **Auditoría:** `bitacora_auditoria` registra cada alta, cambio y borrado de las 46 tablas del negocio y cada intento de login; es inmutable por privilegios y por trigger.

## 8. Estructura del repositorio

```
Proyecto_BaseDeDatos/
├── database/            scripts SQL en orden de ejecución (sección 3)
├── backend-java/
│   └── src/main/java/com/universidad/backend/
│       ├── modulob/     ApoyoModuloB, RedVialController, ParadaController, RutaController,
│       │                IncidenciaController, NotificacionController, ConsultasBController,
│       │                ReportesBController
│       ├── moduloc/     AuthController, PublicoController, ModuloCController,
│       │                ModuloCAccionesController, ManejadorErrores, Filas
│       └── seguridad/   FiltroJwt, JwtServicio, AutorizacionReglas, DataSourceSeguridadConfig,
│                        ContextoSeguridad, SesionActual, ErrorSeguridad, AuditoriaController
├── frontend-vue/src/
│   ├── api/             cliente HTTP con el token
│   ├── components/      TablaDatos, gráficos, QR, modal, tarjetas y modales/paneles b/
│   ├── config/          menú por rol y catálogo de reportes (B y C)
│   ├── layouts/         marco con menú lateral, barra superior y campana de notificaciones
│   ├── lib/             generador de QR, formatos y utilidades del Módulo B (moduloB.ts)
│   ├── router/          rutas y control de acceso por rol
│   ├── stores/          sesión y avisos
│   └── views/           pantallas (b/ módulo B, c/ módulo C, seguridad/ bitácora, reportes/ REP-B y REP-C)
└── iniciar.bat
```

## 9. Solución de problemas

| Síntoma | Solución |
|---|---|
| «No compiler is provided in this environment» | Instalar un JDK 21+ y apuntar `JAVA_HOME` a él |
| «Failed to resolve import …» en el navegador | Falta un archivo en `frontend-vue/src`; reemplazar la carpeta completa y reiniciar `iniciar.bat` |
| «Falta el token de autenticación» o vuelve al login | La sesión venció (8 h) o es anterior a la seguridad; iniciar sesión de nuevo |
| «Permiso denegado por las políticas de seguridad» | Es la seguridad por fila: ese usuario no puede ver o cambiar ese dato |
| Canje o compra «fuera de horario» a una hora válida | Fijar la zona horaria de la base (sección 3) |
| La cámara del validador no abre | Dar permiso de cámara al navegador; funciona en `localhost` o https |
