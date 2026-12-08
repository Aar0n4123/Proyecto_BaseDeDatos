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

```text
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

La lógica del negocio vive en la base de datos: la aplicación no repite reglas, solo invoca las funciones y vistas y muestra el mensaje que devuelve el gestor cuando una regla se viola (por ejemplo, `RR-C-09: el canje está fuera del horario…`).

---

## 2. Ambiente de desarrollo único y requisitos previos

Todo el equipo desarrolla y despliega sobre un **ambiente único y estandarizado**:

- **SGBD:** **PostgreSQL 17** hospedado en **Supabase** (zona horaria `America/Caracas`, conexión cifrada TLS `sslmode=require`, extensiones `pgcrypto` y `pg_cron`). El esquema completo vive en `database/*.sql` y Hibernate se mantiene en `ddl-auto=validate` para no alterar tablas ni restricciones.
- **Backend:** **Java 21+** (**JDK**, no JRE; con un JRE Maven falla con *«No compiler is provided»*) + **Spring Boot 4.2.0** con Maven Wrapper incluido (`mvnw.cmd` / `mvnw`; **no hace falta instalar Maven manualmente**).
- **Frontend:** **Node.js 22+** (`^22.18.0 || >=24.12.0`) con **npm**, **Vue 3.5**, **TypeScript 6** y **Vite 8**.
- **Navegador web moderno:** Chrome, Edge o Firefox actualizado (y acceso a Internet para conectar con Supabase y descargar dependencias la primera vez).
- **Git** (opcional si descarga el proyecto como `.zip` desde GitHub).

### Comprobar que los requisitos están instalados

Antes de comenzar, abra una terminal (PowerShell / Símbolo del sistema en Windows, o Terminal en macOS/Linux) y ejecute:

```bash
java -version
javac -version
node -v
npm -v
```

Debe ver **Java 21** (o superior) tanto en `java` como en `javac`, y **Node v22.18+** (o v24.12+). Si falta alguno:
- **Java 21 JDK:** descargar de [Adoptium (Eclipse Temurin JDK 21)](https://adoptium.net/) y asegurarse de que `JAVA_HOME` apunte al JDK.
- **Node.js 22+ LTS:** descargar de [nodejs.org](https://nodejs.org/) (incluye `npm`).

---

## 3. Guía paso a paso para desplegar y ejecutar la aplicación

> **Resumen rápido (2 minutos):** si desea probar la aplicación inmediatamente contra la base de datos ya desplegada y poblada por el equipo en Supabase, solo necesita seguir los **Pasos 1, 3, 4, 5 y 6** (en el Paso 2 elija la **Opción A**). Si además desea montar o reinstalar la base de datos desde cero en un proyecto Supabase propio, siga también la **Opción B** del Paso 2.

### Paso 1 · Descargar el proyecto

**Con Git:**

```bash
git clone https://github.com/Aar0n4123/Proyecto_BaseDeDatos.git
cd Proyecto_BaseDeDatos
```

**Sin Git (archivo ZIP):** descargue el repositorio en `.zip` desde GitHub, descomprímalo y abra una terminal dentro de la carpeta `Proyecto_BaseDeDatos`.

---

### Paso 2 · Base de datos (PostgreSQL 17 en Supabase)

#### Opción A · Usar la base de datos del equipo ya desplegada (recomendada para evaluación rápida)

<<<<<<< HEAD
La base de datos completa (esquema, triggers, datos de prueba, vistas, reportes, seguridad e índices) ya está desplegada y lista en Supabase, y la plantilla `backend-java/src/main/resources/application.properties.example` ya incluye la URL del pooler y el usuario `app_rutas`. Solo deberá colocar la contraseña compartida en privado por el equipo en el **Paso 3**. **Pase directamente al Paso 3.**
=======
La base de datos completa (esquema, triggers, datos de prueba, vistas, reportes, seguridad e índices) ya está desplegada y lista en Supabase, y la plantilla `backend-java/src/main/resources/application.properties.example` ya incluye la URL del pooler, el usuario `app_rutas` y la contraseña de conexión. **Pase directamente al Paso 3.**
>>>>>>> b2dda14ca661b670c201f27241518207f02ee7e7

#### Opción B · Desplegar la base de datos desde cero en un proyecto Supabase propio (o reinstalarla)

1. Inicie sesión en [Supabase](https://supabase.com/) y cree un proyecto nuevo (PostgreSQL 17).
2. *(Opcional, recomendado para el vencimiento automático diario `VA-C-04`)* Active la extensión **`pg_cron`** en **Database → Extensions → buscar `pg_cron` → Enable**. *(La extensión `pgcrypto` la activa automáticamente el script `00_reinicio.sql`.)*
3. Abra el **SQL Editor** de Supabase y ejecute **cada archivo completo, uno por uno, en el orden exacto de la tabla**:

| # | Archivo | Contenido | Autoría |
|---|---|---|---|
| 1 | `database/00_reinicio.sql` | Borra el esquema anterior (solo para reinstalar desde cero), habilita `pgcrypto` y fija zona horaria `America/Caracas` | Aaron Rojas |
| 2 | `database/01_modulo_a_stephany.sql` | DDL del módulo A con CHECK de dominio | Stephany Trias |
| 3 | `database/02_modulo_b_aaron.sql` | DDL del módulo B | Aaron Rojas |
| 4 | `database/03_modulo_c_nadibeth.sql` | DDL del módulo C | Nadibeth Buiz |
| 5 | `database/04a_triggers_stephany.sql` | FK entre módulos y triggers del módulo A (RR-A-01 a RR-A-08, VA-A-01) | Stephany Trias |
| 6 | `database/04b_triggers_aaron.sql` | FK entre módulos y triggers del módulo B (RR-B-03 a RR-B-14, REQ-B-08) | Aaron Rojas |
| 7 | `database/04c_triggers_nadibeth.sql` | Triggers del módulo C, login con bcrypt, canje (VA-C-01) y vencimiento (VA-C-04) | Nadibeth Buiz |
| 8 | `database/05_datos_prueba.sql` | Datos del módulo A | Stephany Trias |
| 9 | `database/05b_datos_modulos_b_c.sql` | Datos de los módulos B y C (y recorridos/visitas/evaluaciones del módulo A) | Nadibeth Buiz |
| 10 | `database/06a_vistas_consultas.sql` | Atributos derivados, las 7 consultas complejas y el valor agregado (secciones A, B y C) | Los tres, por sección |
| 11 | `database/06b_reportes.sql` | Los 14 reportes como vistas (secciones A, B y C) | Los tres, por sección |
| 12 | `database/06c_web_modulo_c.sql` | Funciones de la web del módulo C (registro, emisión de credenciales) y VA-C-04 diario con `pg_cron` | Nadibeth Buiz |
| 13 | `database/07_seguridad.sql` | Roles, cuenta `app_rutas`, cuentas `admin`/`auditor`, privilegios, RLS y bitácora de auditoría | Aaron Rojas |
| 14 | `database/08a_indices_procedimientos_modulo_a.sql` | Módulo A: 8 índices secundarios, procedimiento con cursor explícito (`sp_cerrar_recorridos_inactivos`) y nombres PK_/AK_/FK_/DOM_/EXP_ | Stephany Trias |
| 15 | `database/08b_indices_procedimientos_modulo_b.sql` | Módulo B: 12 índices secundarios (FKs, parciales y bandeja) y 2 procedimientos (`sp_notificar_afectados_incidencia` con cursor explícito y `sp_registrar_prorroga_incidencia`) | Aaron Rojas |
| 16 | `database/08c_indices_procedimientos_modulo_c.sql` | Módulo C: 15 índices (compuestos, basados en función y parcial), procedimientos con cursor explícito (`sp_vencer_credenciales`, `sp_cancelar_credenciales_hito`), división relacional y nombres PK_/AK_/FK_/DOM_/EXP_ | Nadibeth Buiz |

> **Suite de pruebas SQL opcional (sin residuos):** `database/09b_pruebas_modulo_b.sql` ejecuta **64 comprobaciones** positivas y negativas del Módulo B y Seguridad dentro de una subtransacción que se revierte automáticamente al terminar (`0` residuos en tablas y bitácora).

4. **Verificación de objetos en el SQL Editor** (ejecutar al finalizar el script #16):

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

5. **Zona horaria local:** `00_reinicio.sql` configura `America/Caracas` automáticamente (con respaldo sobre el rol si Supabase restringe `ALTER DATABASE`). Puede confirmarlo con `SHOW timezone;` o reforzarlo con:

```sql
ALTER DATABASE postgres SET timezone TO 'America/Caracas';
```

6. **Datos de conexión del nuevo proyecto:**
<<<<<<< HEAD
   - El script `07_seguridad.sql` crea la cuenta de aplicación **`app_rutas`**. Antes de ejecutarlo (o inmediatamente después), asigne una contraseña segura sustituyendo `AQUI_VA_LA_CONTRASEÑA` o ejecutando:
     ```sql
     ALTER ROLE app_rutas WITH PASSWORD 'tu_contraseña_segura_larga';
     ```
=======
   - El script `07_seguridad.sql` crea la cuenta de aplicación **`app_rutas`** con clave inicial `AppRutasVzla2026!Segura` (puede cambiarla en cualquier momento con `ALTER ROLE app_rutas WITH PASSWORD 'nueva_clave';`).
>>>>>>> b2dda14ca661b670c201f27241518207f02ee7e7
   - En el panel de Supabase vaya a **Connect → Connection string → Session Pooler** y anote el **host del pooler** (ej. `aws-1-us-east-2.pooler.supabase.com`) y el **`project_ref`** (el identificador después del punto en `postgres.<project_ref>`). Los usará en el Paso 3.

#### Datos de prueba precargados

80 hitos con 283 horarios, 12 estados, 34 municipios, 95 parroquias, 25 eventos, 40 anclajes de realidad aumentada, 17 rutas (11 fijas y 6 dinámicas) con 57 etapas, 74 tramos, 15 paradas, 40 visitantes, 12 guías, 12 comercios, 6 instituciones, 14 funcionarios, 25 servicios, 12 experiencias, 88 recorridos, 270 visitas, 149 evaluaciones, 62 credenciales, 14 incidencias y 37 notificaciones. Todos los datos cumplen las reglas de los tres módulos.

---

### Paso 3 · Configurar el backend (`application.properties`)

El backend lee su configuración desde `backend-java/src/main/resources/application.properties` (ignorado por Git). Solo debe **copiar la plantilla `application.properties.example`** que ya viene lista en esa misma carpeta:

**En Windows (PowerShell):**
```powershell
Copy-Item backend-java\src\main\resources\application.properties.example backend-java\src\main\resources\application.properties
```

**En Windows (Símbolo del sistema / CMD):**
```cmd
copy backend-java\src\main\resources\application.properties.example backend-java\src\main\resources\application.properties
```

**En macOS / Linux:**
```bash
cp backend-java/src/main/resources/application.properties.example backend-java/src/main/resources/application.properties
```

*(También puede duplicar el archivo manualmente desde el Explorador de archivos y renombrar la copia a `application.properties`.)*

Contenido de referencia de `application.properties`:

```properties
spring.application.name=backend
server.port=8081

# Conexión cifrada (TLS/SSL) a PostgreSQL de Supabase (Shared Pooler)
# Capa 2: usar la cuenta app_rutas (sin permisos propios; Spring ejecuta SET ROLE por petición).
spring.datasource.url=jdbc:postgresql://<host-del-pooler-de-supabase>:5432/postgres?prepareThreshold=0&sslmode=require
spring.datasource.username=app_rutas.<project_ref>
<<<<<<< HEAD
spring.datasource.password=AQUI_VA_LA_CONTRASEÑA
=======
spring.datasource.password=<contraseña_app_rutas>
>>>>>>> b2dda14ca661b670c201f27241518207f02ee7e7
spring.datasource.driver-class-name=org.postgresql.Driver

# Configuración de JPA / Hibernate (el esquema se gestiona en database/*.sql)
spring.jpa.database-platform=org.hibernate.dialect.PostgreSQLDialect
spring.jpa.hibernate.ddl-auto=validate
spring.jpa.show-sql=false

# Capa 1 · Token JWT (HS256, expiración de 8 horas) y activación de SET ROLE en BD
app.seguridad.jwt.secreto=CAMBIAR-POR-CLAVE-SECRETA-DE-AL-MENOS-32-CARACTERES-2026!
app.seguridad.jwt.expiracion-horas=8
app.seguridad.bd.activar-set-role=true
```

<<<<<<< HEAD
- **Si usó la Opción A (base de datos del equipo):** abra `application.properties` y reemplace únicamente `AQUI_VA_LA_CONTRASEÑA` en `spring.datasource.password` por la contraseña compartida en privado por el equipo (nunca se sube al repositorio; opcionalmente puede cambiar `app.seguridad.jwt.secreto` por cualquier texto de mínimo 32 caracteres).
- **Si usó la Opción B (su propio proyecto Supabase):** edite `spring.datasource.url`, `spring.datasource.username` (`app_rutas.<su_project_ref>`) y `spring.datasource.password` con los datos del Paso 2.
=======
- **Si usó la Opción A (base de datos del equipo):** el archivo copiado desde `application.properties.example` **ya funciona tal cual**, sin editar nada (opcionalmente puede cambiar `app.seguridad.jwt.secreto` por cualquier texto de mínimo 32 caracteres).
- **Si usó la Opción B (su propio proyecto Supabase):** edite únicamente `spring.datasource.url`, `spring.datasource.username` (`app_rutas.<su_project_ref>`) y `spring.datasource.password` con los datos del Paso 2.
>>>>>>> b2dda14ca661b670c201f27241518207f02ee7e7

---

### Paso 4 · Instalar dependencias del frontend

Desde la carpeta raíz `Proyecto_BaseDeDatos`, ejecute una sola vez:

```bash
cd frontend-vue
npm install
cd ..
```

Esto instala Vue 3, Vue Router, Axios, TypeScript, Vite y **jsQR** (lector de códigos QR del validador).

---

### Paso 5 · Ejecutar la aplicación (Backend + Frontend)

#### Forma 1 · Arranque automático en Windows (recomendada)

Una vez completados los **Pasos 3 y 4**, haga **doble clic en `iniciar.bat`** (o ejecute `.\iniciar.bat` desde la terminal en la raíz del proyecto).

Se abrirán **dos ventanas de consola**:
1. **Backend Java** (puerto `8081`): la primera vez descarga las dependencias Maven automáticamente (puede tardar 1–2 minutos). Está listo cuando aparece `Started BackendApplication in ... seconds`.
2. **Frontend Vue** (puerto `5173`): está listo cuando aparece `Local: http://localhost:5173/`.

#### Forma 2 · Arranque manual en dos terminales (Windows, macOS o Linux)

**Windows (PowerShell):**
- Terminal 1 (Backend):
  ```powershell
  cd backend-java
  .\mvnw.cmd spring-boot:run
  ```
- Terminal 2 (Frontend):
  ```powershell
  cd frontend-vue
  npm run dev
  ```

**macOS / Linux:**
- Terminal 1 (Backend):
  ```bash
  cd backend-java
  chmod +x mvnw
  ./mvnw spring-boot:run
  ```
- Terminal 2 (Frontend):
  ```bash
  cd frontend-vue
  npm run dev
  ```

> Vite redirige automáticamente todas las peticiones `/api/**` al puerto `8081` (`frontend-vue/vite.config.ts`), por lo que no se requiere configuración adicional de CORS.

---

### Paso 6 · Abrir y comprobar la aplicación

1. Con ambas consolas activas, abra en su navegador: **http://localhost:5173**
2. En la pantalla de inicio de sesión puede elegir cualquier rol (Visitante, Guía, Comercio, Institución, Funcionario, Administrador o Auditor) y hacer clic en **«Usar cuenta de prueba»** o ingresar manualmente una de las cuentas de la sección 4.
3. **Verificación rápida sugerida:**
   - Como **Visitante**: explorar hitos (`Módulo A`), rutas/calculadora/accesibilidad (`Módulo B`), guías y credenciales QR (`Módulo C`), e incidencias/notificaciones.
   - Como **Administrador** (`admin`): gestionar red vial/paradas/rutas fijas, consultar los 14 reportes estratégicos (`REP-A-01..05`, `REP-B-01..04`, `REP-C-01..05`) y revisar la **Bitácora de auditoría** (`/auditoria/bitacora`).
   - Como **Auditor** (`auditor`): comprobar el acceso restringido exclusivo a la Bitácora de auditoría.

### Comandos opcionales de pruebas y compilación

- **Pruebas unitarias del backend (seguridad + módulo B):**
  ```powershell
  cd backend-java
  .\mvnw.cmd test          # En macOS/Linux: ./mvnw test
  ```
- **Chequeo de tipos y compilación de producción del frontend (`dist/`):**
  ```bash
  cd frontend-vue
  npm run build
  ```

---

## 4. Cuentas de demostración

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

En modo desarrollo, el enlace **«Usar cuenta de prueba»** del login rellena la cuenta del tipo elegido. Las cuentas internas de administrador y auditor (tabla `cuenta_sistema`, `07_seguridad.sql`) acceden a la bitácora de auditoría; además, `admin` gestiona hitos, red vial, paradas y rutas fijas y consulta los reportes estratégicos.

---

## 5. Requerimientos implementados

### 5.1 Las 7 consultas complejas (`06a_vistas_consultas.sql`)

| Consulta | Objeto en la base | Autoría |
|---|---|---|
| CON-01 Ficha integral de un hito y rutas que lo incluyen | `fn_con01_ficha_hito` | Stephany Trias |
| CON-02 Rutas por categoría y territorio | `fn_con02_rutas_por_categoria_territorio` | Aaron Rojas |
| CON-03 Servicios a lo largo de una ruta | `fn_con03_servicios_en_ruta` | Aaron Rojas |
| CON-04 Valoraciones, seguridad y comentarios de una ruta | `fn_con04_valoraciones_ruta` | Stephany Trias |
| CON-05 Recursos de realidad aumentada cercanos (Haversine) | `fn_con05_recursos_ra_cercanos` | Stephany Trias |
| CON-06 Paradas de una ruta y estado de las vías adyacentes | `fn_con06_paradas_y_estado_vial_ruta` | Aaron Rojas |
| CON-07 Autenticidad de credenciales y experiencias vigentes | `fn_con07_validar_credencial`, `fn_con07_experiencias_vigentes`, `fn_con07_experiencias_de_credencial` | Nadibeth Buiz |

### 5.2 Valor agregado

| Módulo A (Stephany) | Módulo B (Aaron) | Módulo C (Nadibeth) |
|---|---|---|
| VA-A-01 Aviso de hitos no disponibles (trigger) | VA-B-01 Centro de notificaciones | VA-C-01 Canje en un paso (`fn_canjear_credencial`) |
| VA-A-02 Agenda cultural por territorio | VA-B-02 Calculadora dinámica de ruta | VA-C-02 Buscador de guías por idioma |
| VA-A-03 Hitos disponibles por categoría | VA-B-03 Búsqueda de rutas accesibles | VA-C-03 Experiencias sugeridas al iniciar un recorrido |
| VA-A-04 Historial del visitante | | VA-C-04 Vencimiento automático de credenciales (`pg_cron`) |
| | | VA-C-05 Bandeja del funcionario |

### 5.3 Los 14 reportes (`06b_reportes.sql`)

| Módulo A (Stephany) | Módulo B (Aaron) | Módulo C (Nadibeth) |
|---|---|---|
| REP-A-01 Conservación de hitos | REP-B-01 Incidencias por región | REP-C-01 Afluencia y recaudación por hito |
| REP-A-02 Ranking de evaluaciones | REP-B-02 Transitabilidad de tramos | REP-C-02 Demanda de servicios |
| REP-A-03 Afluencia de visitas | REP-B-03 Estado de paradas | REP-C-03 Desempeño de guías |
| REP-A-04 Eventos por región y mes | REP-B-04 Demanda de rutas | REP-C-04 Perfil de visitantes y accesibilidad |
| REP-A-05 Recorridos completados y abandonados | | REP-C-05 Control de validaciones |

En la web, cada reporte de los módulos **A** (`REP-A-01..05`, plantilla `ReporteA.vue`), **B** (`REP-B-01..04`) y **C** (`REP-C-01..05`) comparte el marco `ReporteMarco.vue` con filtros, indicadores, gráfico, fila de totales, «Descargar ficha» (ficha técnica en HTML con fuente, filtros y datos), CSV y «Exportar PDF».

### 5.4 Pantallas web del módulo A (Stephany Trias)

Backend: `moduloa/ModuloAController.java` (`/api/a/**`). Frontend: `views/a/`.

| Pantalla | Rol | Qué hace |
|---|---|---|
| Explorar / Hitos (`HitosView.vue`) | Visitante, institución, admin | Tabla de hitos con filtros; ficha integral **CON-01**; modelos 3D cercanos **CON-05** (Haversine); CRUD de hitos solo para el administrador (REQ-A-03) |
| Agenda cultural / Eventos (`EventosView.vue`) | Visitante (lectura), institución y admin (CRUD) | Eventos con su hito sede (REQ-A-06, `se_celebra_en`) |
| Mis recorridos (`RecorridosView.vue`) | Visitante | Iniciar una ruta y terminarla como completada o abandonada (REQ-A-08) |
| Mis visitas (`VisitasView.vue`) | Visitante | Registrar el paso por un hito (REQ-A-09) |
| Valoraciones (`ValoracionesView.vue`) | Visitante | Evaluar rutas completadas o hitos visitados (RR-A-09) y **CON-04** valoraciones de una ruta |
| REP-A-01 a REP-A-05 (`reportes/RepA0x.vue`) | Admin, institución, guía | Filtros por territorio, indicadores, top 5 y tabla |

### 5.5 Pantallas web del módulo C (Nadibeth Buiz)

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

### 5.6 Pantallas web del módulo B y auditoría (Aaron Rojas)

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

---

## 6. Seguridad y auditoría (Aaron Rojas)

1. **Aplicación:** login con el identificador natural del actor; la contraseña se verifica dentro de la base con bcrypt (`fn_autenticar`, `fn_login_sistema`); token JWT HS256 de 8 horas; cada endpoint exige su rol y que el recurso pertenezca al usuario.
2. **Base de datos:** un rol por actor más `rol_admin` y `rol_auditor`; la cuenta de la aplicación (`app_rutas`, `NOINHERIT`) ejecuta `SET ROLE` al rol del usuario en cada petición; privilegios por tabla, columna, vista y función; seguridad por fila (RLS) en 30 tablas; API automática de Supabase cerrada (`REVOKE ALL` a `PUBLIC`, `anon` y `authenticated`).
3. **Auditoría:** `bitacora_auditoria` registra cada alta, cambio y borrado de las 46 tablas del negocio y cada intento de login; es inmutable por privilegios y por trigger.

---

## 7. Estructura del repositorio

```text
Proyecto_BaseDeDatos/
├── database/                      scripts SQL en orden de ejecución (00 → 08c + 09b opcional)
├── backend-java/
│   ├── mvnw / mvnw.cmd            Maven Wrapper (no requiere instalar Maven)
│   └── src/main/
│       ├── java/com/universidad/backend/
│       │   ├── moduloa/           ModuloAController
│       │   ├── modulob/           ApoyoModuloB, RedVialController, ParadaController, RutaController,
│       │   │                      IncidenciaController, NotificacionController, ConsultasBController,
│       │   │                      ReportesBController
│       │   ├── moduloc/           AuthController, PublicoController, ModuloCController,
│       │   │                      ModuloCAccionesController, ManejadorErrores, Filas
│       │   └── seguridad/         FiltroJwt, JwtServicio, AutorizacionReglas, DataSourceSeguridadConfig,
│       │                          ContextoSeguridad, SesionActual, ErrorSeguridad, AuditoriaController
│       └── resources/
│           └── application.properties.example   plantilla de conexión a Supabase y JWT
├── frontend-vue/
│   ├── vite.config.ts             proxy /api → http://localhost:8081
│   └── src/
│       ├── api/                   cliente HTTP con interceptor Bearer JWT
│       ├── components/            TablaDatos, gráficos, QR, modal, tarjetas y modales/paneles b/
│       ├── config/                menú por rol y catálogo de los 14 reportes (A, B y C)
│       ├── layouts/               marco con menú lateral, barra superior y campana de notificaciones
│       ├── lib/                   generador de QR, formatos y utilidades del Módulo B (moduloB.ts)
│       ├── router/                rutas y control de acceso por rol
│       ├── stores/                sesión y avisos
│       └── views/                 pantallas (a/ módulo A, b/ módulo B, c/ módulo C,
│                                  seguridad/ bitácora, reportes/ REP-A, REP-B y REP-C)
└── iniciar.bat                    arranque automático en Windows (Backend 8081 + Frontend 5173)
```

---

## 8. Solución de problemas

| Síntoma | Solución |
|---|---|
| «No compiler is provided in this environment» | Instalar un **JDK 21+** (no solo JRE) y apuntar la variable `JAVA_HOME` a esa carpeta |
| El backend falla al iniciar diciendo que falta `spring.datasource.url` o no conecta a la BD | Verificar que exista `backend-java/src/main/resources/application.properties` (copiado desde `application.properties.example`, Paso 3) y que haya conexión a Internet hacia Supabase |
| El frontend falla al ejecutar `iniciar.bat` o no encuentra `vite` / `jsqr` | Ejecutar `npm install` dentro de `frontend-vue/` (Paso 4) antes de correr `iniciar.bat` |
| Error «Port 8081 was already in use» o Vite cambia del puerto 5173 | Cerrar otra instancia previa del backend/frontend abierta en consola y volver a arrancar |
| «Failed to resolve import …» en el navegador | Verificar que el repositorio se descargó completo y reiniciar el servidor frontend |
| «Falta el token de autenticación» o vuelve al login | La sesión venció (8 h) o quedó guardada de una versión anterior; iniciar sesión de nuevo |
| «Permiso denegado por las políticas de seguridad» | Es la seguridad por fila (RLS): ese rol o usuario no tiene permiso para ver o modificar ese dato |
| Canje o compra «fuera de horario» a una hora válida | Confirmar que la base de datos tiene la zona horaria `America/Caracas` (Paso 2, punto 5) |
| La cámara del validador QR no abre | Dar permiso de cámara al navegador; funciona en `http://localhost:5173` o bajo HTTPS |
