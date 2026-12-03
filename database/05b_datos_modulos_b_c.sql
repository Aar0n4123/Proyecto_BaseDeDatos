-- ============================================================================
-- RutasVenezuela · Grupo 5 · UCAB · NRC 17392
-- 05b_datos_modulos_b_c.sql — Datos de prueba de los módulos B y C
-- y la actividad de los visitantes del módulo A (recorridos, visitas, evaluaciones).
-- Responsable: Nadibeth Buiz (coordinación y carga de datos, jueves 3/12/2026).
-- Requiere: 00–05 ejecutados (estructura completa y datos del módulo A).
-- Todas las cuentas de prueba usan la contraseña de demostración «Rutas2026».
-- Un solo BEGIN/COMMIT: si una regla falla, no queda nada a medias.
-- ============================================================================
SET TIME ZONE 'America/Caracas';
BEGIN;

-- ---------------------------------------------------------------------------
-- MÓDULO C · Instituciones y funcionarios
-- El enlace (FK diferida) se verifica al COMMIT, cuando ya existe el funcionario.
-- ---------------------------------------------------------------------------
INSERT INTO institucion (RIFInstitucion, DenominacionOficial, NivelTerritorial, DecretoAdscripcion, CedulaEnlace, IdUsuario) VALUES
    ('G-20003456-1', 'Instituto del Patrimonio Cultural', 'nacional', 'Decreto N° 1.769, Gaceta Oficial N° 37.199', 'V-10234567', fn_crear_usuario('Rutas2026')),
    ('G-20000135-7', 'Ministerio del Poder Popular para el Turismo', 'nacional', 'Decreto N° 6.711, Gaceta Oficial N° 39.163', 'V-11987654', fn_crear_usuario('Rutas2026')),
    ('G-20001214-3', 'Instituto Nacional de Parques', 'nacional', 'Decreto N° 2.011, Gaceta Oficial N° 31.553', 'V-12765432', fn_crear_usuario('Rutas2026')),
    ('G-20000303-5', 'Alcaldía del Municipio Bolivariano Libertador', 'municipal', 'Ordenanza N° 4.112, Gaceta Municipal N° 3.540', 'V-14321987', fn_crear_usuario('Rutas2026')),
    ('G-20008945-0', 'Corporación Merideña de Turismo', 'estadal', 'Decreto N° 0398, Gaceta Oficial del Estado Mérida N° 1.215', 'V-13579246', fn_crear_usuario('Rutas2026')),
    ('G-20009112-6', 'Protección Civil y Administración de Desastres del Estado Aragua', 'estadal', 'Decreto N° 0742, Gaceta Oficial del Estado Aragua N° 2.083', 'V-11246813', fn_crear_usuario('Rutas2026'));
INSERT INTO funcionario (CedulaFuncionario, Nombres, Apellidos, Cargo, CorreoInstitucional, RIFInstitucion, IdUsuario) VALUES
    ('V-10234567', 'María Alejandra', 'Pérez Lugo', 'Directora de Conservación', 'mperez@ipc.gob.ve', 'G-20003456-1', fn_crear_usuario('Rutas2026')),
    ('V-13456789', 'José Gregorio', 'Linares Rojas', 'Inspector de Patrimonio', 'jlinares@ipc.gob.ve', 'G-20003456-1', fn_crear_usuario('Rutas2026')),
    ('V-15678234', 'Andreína', 'Castillo Mora', 'Analista de Registro Patrimonial', 'acastillo@ipc.gob.ve', 'G-20003456-1', fn_crear_usuario('Rutas2026')),
    ('V-11987654', 'Carlos Eduardo', 'Mendoza Silva', 'Coordinador de Destinos Turísticos', 'cmendoza@mintur.gob.ve', 'G-20000135-7', fn_crear_usuario('Rutas2026')),
    ('V-16543210', 'Yusmary', 'Álvarez Torres', 'Supervisora de Calidad Turística', 'yalvarez@mintur.gob.ve', 'G-20000135-7', fn_crear_usuario('Rutas2026')),
    ('V-12765432', 'Luis Alfonso', 'Guerrero Parra', 'Superintendente de Parques', 'lguerrero@inparques.gob.ve', 'G-20001214-3', fn_crear_usuario('Rutas2026')),
    ('V-17890123', 'Daniela', 'Rivas Quintero', 'Guardaparques Jefe', 'drivas@inparques.gob.ve', 'G-20001214-3', fn_crear_usuario('Rutas2026')),
    ('V-14321987', 'Rafael Antonio', 'Bello Marcano', 'Director de Servicios Urbanos', 'rbello@caracas.gob.ve', 'G-20000303-5', fn_crear_usuario('Rutas2026')),
    ('V-18234765', 'Génesis', 'Ochoa Brito', 'Inspectora de Espacios Públicos', 'gochoa@caracas.gob.ve', 'G-20000303-5', fn_crear_usuario('Rutas2026')),
    ('V-19456321', 'Héctor', 'Salazar Uzcátegui', 'Coordinador de Vialidad', 'hsalazar@caracas.gob.ve', 'G-20000303-5', fn_crear_usuario('Rutas2026')),
    ('V-13579246', 'Mariela', 'Dávila Rangel', 'Gerente de Promoción Turística', 'mdavila@cormetur.gob.ve', 'G-20008945-0', fn_crear_usuario('Rutas2026')),
    ('V-20135792', 'Jesús Manuel', 'Paredes Molina', 'Inspector de Rutas Andinas', 'jparedes@cormetur.gob.ve', 'G-20008945-0', fn_crear_usuario('Rutas2026')),
    ('V-11246813', 'Omar Enrique', 'Hernández Lira', 'Comandante de Operaciones', 'ohernandez@pcaragua.gob.ve', 'G-20009112-6', fn_crear_usuario('Rutas2026')),
    ('V-21357924', 'Karla', 'Villegas Peña', 'Inspectora de Riesgos', 'kvillegas@pcaragua.gob.ve', 'G-20009112-6', fn_crear_usuario('Rutas2026'));

-- ---------------------------------------------------------------------------
-- MÓDULO C · Visitantes (fn_registrar_visitante crea la cuenta con bcrypt)
-- ---------------------------------------------------------------------------
SELECT count(fn_registrar_visitante(t, n, nom, ape, pais, idioma, tel, gs, 'Rutas2026')) AS visitantes_registrados
FROM (VALUES
    ('cédula', 'V-18765432', 'Ana Karina', 'Pérez Rondón', 'Venezuela', 'español', '+58 412-5000000', 'O+'),
    ('cédula', 'V-20456789', 'Luis Miguel', 'González Bastidas', 'Venezuela', 'español', '+58 414-5013711', 'A+'),
    ('cédula', 'V-16234098', 'María Gabriela', 'Rodríguez Peña', 'Venezuela', 'español', '+58 424-5027422', 'O-'),
    ('cédula', 'V-22345671', 'José Antonio', 'Hernández Mujica', 'Venezuela', 'español', '+58 416-5041133', 'B+'),
    ('cédula', 'V-25678123', 'Valentina', 'Martínez Ochoa', 'Venezuela', 'español', '+58 426-5054844', 'A-'),
    ('cédula', 'V-14987321', 'Pedro Rafael', 'Sánchez Linares', 'Venezuela', 'español', '+58 412-5068555', 'O+'),
    ('cédula', 'V-27123456', 'Daniela Alejandra', 'Ramírez Colmenares', 'Venezuela', 'español', '+58 414-5082266', 'AB+'),
    ('cédula', 'V-19876543', 'Carlos Alberto', 'Torres Maldonado', 'Venezuela', 'español', '+58 424-5095977', 'O+'),
    ('cédula', 'V-23456098', 'Andrea Carolina', 'Flores Briceño', 'Venezuela', 'español', '+58 416-5109688', 'A+'),
    ('cédula', 'V-12543876', 'Jorge Luis', 'Díaz Villalobos', 'Venezuela', 'español', '+58 426-5123399', 'B-'),
    ('cédula', 'V-26789012', 'Gabriela', 'Morales Urdaneta', 'Venezuela', 'español', '+58 412-5137110', 'O+'),
    ('cédula', 'V-21098765', 'Miguel Ángel', 'Rojas Fermín', 'Venezuela', 'español', '+58 414-5150821', 'A+'),
    ('cédula', 'V-17654321', 'Rosa Elena', 'Vargas Guédez', 'Venezuela', 'español', '+58 424-5164532', 'O+'),
    ('cédula', 'V-28901234', 'Samuel David', 'Castillo Arteaga', 'Venezuela', 'español', '+58 416-5178243', 'AB-'),
    ('cédula', 'V-15432109', 'Carmen Teresa', 'Medina Salcedo', 'Venezuela', 'español', '+58 426-5191954', 'B+'),
    ('cédula', 'V-24567890', 'Ricardo José', 'Navarro Quintero', 'Venezuela', 'español', '+58 412-5205665', 'O-'),
    ('cédula', 'V-29012345', 'Isabella', 'Contreras Albornoz', 'Venezuela', 'español', '+58 414-5219376', 'A+'),
    ('cédula', 'V-13210987', 'Francisco Javier', 'Guerra Montilla', 'Venezuela', 'español', '+58 424-5233087', 'O+'),
    ('cédula', 'V-26543210', 'Mariana', 'Suárez Paredes', 'Venezuela', 'español', '+58 416-5246798', 'A-'),
    ('cédula', 'V-20987612', 'Eduardo Enrique', 'Blanco Hidalgo', 'Venezuela', 'español', '+58 426-5260509', 'B+'),
    ('cédula', 'V-18345670', 'Yelitza', 'Marcano Rivas', 'Venezuela', 'español', '+58 412-5274220', 'O+'),
    ('cédula', 'V-22678901', 'Alejandro', 'Fernández Lugo', 'Venezuela', 'español', '+58 414-5287931', 'AB+'),
    ('cédula', 'E-84123456', 'Lucía', 'Gómez Restrepo', 'Colombia', 'español', '+58 424-5301642', 'O+'),
    ('cédula', 'E-82345671', 'Manuel', 'Da Silva Pestana', 'Portugal', 'portugués', '+58 416-5315353', 'A+'),
    ('pasaporte', 'AV1234567', 'Santiago', 'Ortiz Cárdenas', 'Colombia', 'español', '+58 426-5329064', 'O+'),
    ('pasaporte', 'PAB345678', 'Elena', 'Martín Ruiz', 'España', 'español', '+58 412-5342775', 'A+'),
    ('pasaporte', 'YA7654321', 'Giulia', 'Bianchi', 'Italia', 'italiano', '+58 414-5356486', 'B+'),
    ('pasaporte', 'FT2345678', 'Rafael', 'Souza Lima', 'Brasil', 'portugués', '+58 424-5370197', 'O+'),
    ('pasaporte', 'C01X23456', 'Lukas', 'Schneider', 'Alemania', 'alemán', '+58 416-5383908', 'A-'),
    ('pasaporte', '567812345', 'Emily', 'Johnson', 'Estados Unidos', 'inglés', '+58 426-5397619', 'O+'),
    ('pasaporte', '19AB45678', 'Camille', 'Dubois', 'Francia', 'francés', '+58 412-5411330', 'AB+'),
    ('pasaporte', 'AAE123456', 'Martín', 'Fernández Acosta', 'Argentina', 'español', '+58 414-5425041', 'O+'),
    ('pasaporte', 'P12345678', 'Javiera', 'Muñoz Soto', 'Chile', 'español', '+58 424-5438752', 'A+'),
    ('pasaporte', 'G23456789', 'Diego', 'Hernández Luna', 'México', 'español', '+58 416-5452463', 'O+'),
    ('pasaporte', '548765432', 'Oliver', 'Smith', 'Reino Unido', 'inglés', '+58 426-5466174', 'B+'),
    ('pasaporte', 'BX9876543', 'Sofía', 'Rossi', 'Italia', 'italiano', '+58 412-5479885', 'O-'),
    ('cédula', 'V-30123456', 'Luisana', 'Peña Carrasquel', 'Venezuela', 'español', '+58 414-5493596', 'O+'),
    ('cédula', 'V-11098234', 'Ramón Antonio', 'Briceño Valera', 'Venezuela', 'español', '+58 424-5507307', 'A+'),
    ('cédula', 'V-27890345', 'Oriana', 'Zambrano Leal', 'Venezuela', 'español', '+58 416-5521018', 'B+'),
    ('cédula', 'V-23901456', 'Kevin Andrés', 'Montiel Fuenmayor', 'Venezuela', 'español', '+58 426-5534729', 'O+')
) AS v(t, n, nom, ape, pais, idioma, tel, gs);
INSERT INTO visitante_accesibilidad (TipoDocumento, NumeroDocumento, Especificacion) VALUES
    ('cédula', 'V-14987321', 'Movilidad reducida: usa bastón'),
    ('cédula', 'V-17654321', 'Usuaria de silla de ruedas'),
    ('cédula', 'V-17654321', 'Requiere rampas y baños accesibles'),
    ('cédula', 'V-13210987', 'Baja visión'),
    ('pasaporte', '567812345', 'Hipoacusia: prefiere información escrita'),
    ('cédula', 'V-11098234', 'Movilidad reducida: prótesis de rodilla'),
    ('cédula', 'V-12543876', 'Asma: evitar trayectos de gran altitud');

-- ---------------------------------------------------------------------------
-- MÓDULO C · Guías (RR-C-11: cada guía con al menos un idioma y una especialidad)
-- ---------------------------------------------------------------------------
INSERT INTO guia (NumeroRTN, CodigoLicencia, Nombres, Apellidos, Acreditacion, AniosTrayectoria, TarifaHoraria, EstadoZona, MunicipioZona, IdUsuario) VALUES
    ('RTN-0100231', 'LIC-DC-0451', 'Alejandro', 'Ugueto Blanco', 'Guía de Turismo Cultural (INATUR)', 12, 18.0, 'Distrito Capital', 'Libertador', fn_crear_usuario('Rutas2026')),
    ('RTN-0100587', 'LIC-DC-0712', 'Mariangel', 'Coronado Silva', 'Licenciada en Historia (UCV) · Guía certificada', 8, 20.0, 'Distrito Capital', 'Libertador', fn_crear_usuario('Rutas2026')),
    ('RTN-0100932', 'LIC-DC-0988', 'Wilmer', 'Tovar Aponte', 'Guía de Turismo Urbano (INATUR)', 5, 15.0, 'Distrito Capital', 'Libertador', fn_crear_usuario('Rutas2026')),
    ('RTN-0200114', 'LIC-ZU-0233', 'Yoselin', 'Fuenmayor Paz', 'Guía de Turismo Cultural (Corzutur)', 10, 17.0, 'Zulia', 'Maracaibo', fn_crear_usuario('Rutas2026')),
    ('RTN-0300478', 'LIC-AR-0154', 'Gustavo', 'Henríquez Lara', 'Guía de Montaña y Ecoturismo', 15, 22.0, 'Aragua', 'Girardot', fn_crear_usuario('Rutas2026')),
    ('RTN-0400266', 'LIC-ME-0310', 'Rosángela', 'Dávila Quintero', 'Guía de Turismo de Montaña (Cormetur)', 9, 19.0, 'Mérida', 'Libertador', fn_crear_usuario('Rutas2026')),
    ('RTN-0400391', 'LIC-ME-0347', 'Simón', 'Rangel Peña', 'Guía de Ecoturismo Andino', 6, 16.0, 'Mérida', 'Libertador', fn_crear_usuario('Rutas2026')),
    ('RTN-0500123', 'LIC-FA-0098', 'Thaís', 'Medina Sierralta', 'Guía de Patrimonio (Coro, Patrimonio Mundial)', 11, 16.0, 'Falcón', 'Miranda', fn_crear_usuario('Rutas2026')),
    ('RTN-0600207', 'LIC-BO-0121', 'Freddy', 'Marcano Bello', 'Guía de Turismo Histórico', 14, 15.0, 'Bolívar', 'Angostura del Orinoco', fn_crear_usuario('Rutas2026')),
    ('RTN-0700342', 'LIC-LA-0176', 'Yuraima', 'Escalona Pérez', 'Guía de Turismo Cultural (Lara)', 7, 14.0, 'Lara', 'Iribarren', fn_crear_usuario('Rutas2026')),
    ('RTN-0800155', 'LIC-TR-0064', 'Orlando', 'Briceño Matheus', 'Guía de Turismo Histórico (Trujillo)', 20, 13.0, 'Trujillo', 'Trujillo', fn_crear_usuario('Rutas2026')),
    ('RTN-0900418', 'LIC-NE-0287', 'Nathaly', 'Salazar Marín', 'Guía de Turismo de Sol y Playa', 4, 18.0, 'Nueva Esparta', 'Maneiro', fn_crear_usuario('Rutas2026'));
INSERT INTO guia_idioma (NumeroRTN, CodigoLicencia, Idioma) VALUES
    ('RTN-0100231', 'LIC-DC-0451', 'español'),
    ('RTN-0100231', 'LIC-DC-0451', 'inglés'),
    ('RTN-0100587', 'LIC-DC-0712', 'español'),
    ('RTN-0100587', 'LIC-DC-0712', 'inglés'),
    ('RTN-0100587', 'LIC-DC-0712', 'francés'),
    ('RTN-0100932', 'LIC-DC-0988', 'español'),
    ('RTN-0100932', 'LIC-DC-0988', 'portugués'),
    ('RTN-0200114', 'LIC-ZU-0233', 'español'),
    ('RTN-0200114', 'LIC-ZU-0233', 'inglés'),
    ('RTN-0300478', 'LIC-AR-0154', 'español'),
    ('RTN-0300478', 'LIC-AR-0154', 'inglés'),
    ('RTN-0300478', 'LIC-AR-0154', 'alemán'),
    ('RTN-0400266', 'LIC-ME-0310', 'español'),
    ('RTN-0400266', 'LIC-ME-0310', 'inglés'),
    ('RTN-0400266', 'LIC-ME-0310', 'italiano'),
    ('RTN-0400391', 'LIC-ME-0347', 'español'),
    ('RTN-0400391', 'LIC-ME-0347', 'francés'),
    ('RTN-0500123', 'LIC-FA-0098', 'español'),
    ('RTN-0500123', 'LIC-FA-0098', 'inglés'),
    ('RTN-0500123', 'LIC-FA-0098', 'neerlandés'),
    ('RTN-0600207', 'LIC-BO-0121', 'español'),
    ('RTN-0600207', 'LIC-BO-0121', 'inglés'),
    ('RTN-0700342', 'LIC-LA-0176', 'español'),
    ('RTN-0800155', 'LIC-TR-0064', 'español'),
    ('RTN-0800155', 'LIC-TR-0064', 'inglés'),
    ('RTN-0900418', 'LIC-NE-0287', 'español'),
    ('RTN-0900418', 'LIC-NE-0287', 'inglés'),
    ('RTN-0900418', 'LIC-NE-0287', 'portugués');
INSERT INTO guia_especialidad (NumeroRTN, CodigoLicencia, Especialidad) VALUES
    ('RTN-0100231', 'LIC-DC-0451', 'Historia colonial'),
    ('RTN-0100231', 'LIC-DC-0451', 'Memoria independentista'),
    ('RTN-0100587', 'LIC-DC-0712', 'Arte y museos'),
    ('RTN-0100587', 'LIC-DC-0712', 'Arquitectura'),
    ('RTN-0100932', 'LIC-DC-0988', 'Turismo urbano'),
    ('RTN-0100932', 'LIC-DC-0988', 'Gastronomía local'),
    ('RTN-0200114', 'LIC-ZU-0233', 'Patrimonio religioso'),
    ('RTN-0200114', 'LIC-ZU-0233', 'Tradiciones populares'),
    ('RTN-0300478', 'LIC-AR-0154', 'Ecoturismo'),
    ('RTN-0300478', 'LIC-AR-0154', 'Avistamiento de aves'),
    ('RTN-0400266', 'LIC-ME-0310', 'Turismo de montaña'),
    ('RTN-0400266', 'LIC-ME-0310', 'Historia colonial'),
    ('RTN-0400391', 'LIC-ME-0347', 'Ecoturismo'),
    ('RTN-0400391', 'LIC-ME-0347', 'Gastronomía local'),
    ('RTN-0500123', 'LIC-FA-0098', 'Arquitectura colonial'),
    ('RTN-0500123', 'LIC-FA-0098', 'Patrimonio religioso'),
    ('RTN-0600207', 'LIC-BO-0121', 'Memoria independentista'),
    ('RTN-0600207', 'LIC-BO-0121', 'Turismo fluvial'),
    ('RTN-0700342', 'LIC-LA-0176', 'Música tradicional'),
    ('RTN-0700342', 'LIC-LA-0176', 'Patrimonio religioso'),
    ('RTN-0800155', 'LIC-TR-0064', 'Memoria independentista'),
    ('RTN-0800155', 'LIC-TR-0064', 'Historia colonial'),
    ('RTN-0900418', 'LIC-NE-0287', 'Playas'),
    ('RTN-0900418', 'LIC-NE-0287', 'Fortificaciones coloniales');

-- ---------------------------------------------------------------------------
-- MÓDULO C · Comercios (RIF J-########-#, cuenta de 20 dígitos)
-- ---------------------------------------------------------------------------
INSERT INTO comercio (RIFComercio, RazonSocial, CategoriaComercial, Aforo, NumeroPermisoSanitario, CuentaBancaria, HoraApertura, HoraCierre, IdUsuario) VALUES
    ('J-40123456-7', 'Café Imperial del Centro C.A.', 'cafetería', 40, 'MPPS-DC-2025-0412', '01020451230098765432', '07:00', '19:00', fn_crear_usuario('Rutas2026')),
    ('J-41234567-0', 'Posada Casa Vieja Caracas C.A.', 'posada', 30, 'MPPS-DC-2025-0588', '01340723456789012345', '06:00', '23:00', fn_crear_usuario('Rutas2026')),
    ('J-42345678-3', 'Artesanías La Pastora C.A.', 'artesanía', 15, 'MPPS-DC-2025-0611', '01050123987654321098', '09:00', '18:00', fn_crear_usuario('Rutas2026')),
    ('J-40987654-1', 'Restaurante El Zaguán Marabino C.A.', 'restaurante', 80, 'MPPS-ZU-2025-0142', '01160345678901234567', '11:00', '23:00', fn_crear_usuario('Rutas2026')),
    ('J-41098765-4', 'Heladería Los Andes Mágicos C.A.', 'heladería', 35, 'MPPS-ME-2025-0077', '01020567890123456789', '10:00', '22:00', fn_crear_usuario('Rutas2026')),
    ('J-42109876-8', 'Posada La Sierra Nevada C.A.', 'posada', 25, 'MPPS-ME-2025-0103', '01080234567890123456', '06:00', '23:00', fn_crear_usuario('Rutas2026')),
    ('J-40876543-2', 'Dulcería Coriana Las Ventanas C.A.', 'dulcería', 20, 'MPPS-FA-2025-0055', '01750456789012345678', '08:00', '18:00', fn_crear_usuario('Rutas2026')),
    ('J-41765432-5', 'Restaurante Mirador del Orinoco C.A.', 'restaurante', 60, 'MPPS-BO-2025-0091', '01020678901234567890', '11:00', '22:00', fn_crear_usuario('Rutas2026')),
    ('J-42654321-9', 'Agencia de Viajes Mar Caribe Margarita C.A.', 'agencia de viajes', 12, 'MPPS-NE-2025-0130', '01910789012345678901', '08:00', '17:00', fn_crear_usuario('Rutas2026')),
    ('J-40765432-6', 'Cafetería El Cardenalito C.A.', 'cafetería', 30, 'MPPS-LA-2025-0068', '01340890123456789012', '07:00', '20:00', fn_crear_usuario('Rutas2026')),
    ('J-41654321-3', 'Restaurante La Peña Trujillana C.A.', 'restaurante', 50, 'MPPS-TR-2025-0039', '01020901234567890123', '11:00', '21:00', fn_crear_usuario('Rutas2026')),
    ('J-42543210-7', 'Transporte Turístico Henri Pittier C.A.', 'transporte turístico', 18, 'MPPS-AR-2025-0084', '01050012345678901234', '06:00', '18:00', fn_crear_usuario('Rutas2026'));

-- ===========================================================================
-- MÓDULO B · Red vial: nodos, vías, tramos y modos permitidos
-- ===========================================================================
INSERT INTO nodo_vial (CodigoNodo, Latitud, Longitud, Elevacion) VALUES
    ('ND-DC-001', 10.50668, -66.91475, 920.0),
    ('ND-DC-002', 10.50668, -66.91415, 920.0),
    ('ND-DC-003', 10.50679, -66.91454, 920.0),
    ('ND-DC-004', 10.50488, -66.91425, 918.0),
    ('ND-DC-005', 10.50589, -66.91429, 919.0),
    ('ND-DC-006', 10.50478, -66.91395, 918.0),
    ('ND-DC-007', 10.50494, -66.91419, 918.0),
    ('ND-DC-008', 10.51468, -66.91265, 945.0),
    ('ND-DC-009', 10.50984, -66.91339, 931.5),
    ('ND-DC-010', 10.49888, -66.89675, 905.0),
    ('ND-DC-011', 10.49928, -66.89775, 904.0),
    ('ND-DC-012', 10.49919, -66.89734, 904.5),
    ('ND-DC-013', 10.49898, -66.90115, 912.0),
    ('ND-DC-014', 10.49924, -66.89954, 908.0),
    ('ND-DC-015', 10.51828, -66.91385, 965.0),
    ('ND-DC-016', 10.51659, -66.91334, 955.0),
    ('ND-ZU-001', 10.64188, -71.61025, 12.0),
    ('ND-ZU-002', 10.64328, -71.61655, 15.0),
    ('ND-ZU-003', 10.64269, -71.61349, 13.5),
    ('ND-ZU-004', 10.65688, -71.60115, 15.0),
    ('ND-ZU-005', 10.65019, -71.60894, 15.0),
    ('ND-ZU-006', 10.63938, -71.60875, 8.0),
    ('ND-ZU-007', 10.64824, -71.60504, 11.5),
    ('ND-AR-001', 10.25288, -67.59525, 445.0),
    ('ND-AR-002', 10.48628, -67.61055, 35.0),
    ('ND-AR-003', 10.36969, -67.60299, 240.0),
    ('ND-AR-004', 10.50448, -67.60745, 3.0),
    ('ND-AR-005', 10.49549, -67.60909, 19.0),
    ('ND-ME-001', 8.59848, -71.14495, 1630.0),
    ('ND-ME-002', 8.59898, -71.14445, 1632.0),
    ('ND-ME-003', 8.59884, -71.14479, 1631.0),
    ('ND-ME-004', 8.60518, -71.14435, 1640.0),
    ('ND-ME-005', 8.60219, -71.14449, 1636.0),
    ('ND-ME-006', 8.59408, -71.14145, 1577.0),
    ('ND-ME-007', 8.59974, -71.14299, 1608.5),
    ('ND-FA-001', 11.41488, -69.67405, 18.0),
    ('ND-FA-002', 11.41508, -69.67465, 18.0),
    ('ND-FA-003', 11.41509, -69.67444, 18.0),
    ('ND-FA-004', 11.41668, -69.67415, 20.0),
    ('ND-FA-005', 11.41599, -69.67449, 19.0),
    ('ND-FA-006', 11.41448, -69.67325, 18.0),
    ('ND-FA-007', 11.41569, -69.67379, 19.0),
    ('ND-FA-008', 11.41618, -69.67365, 19.0),
    ('ND-FA-009', 11.41544, -69.67354, 18.5),
    ('ND-BO-001', 8.14398, -63.55185, 48.0),
    ('ND-BO-002', 8.14408, -63.55205, 48.0),
    ('ND-BO-003', 8.14414, -63.55204, 48.0),
    ('ND-BO-004', 8.14418, -63.55165, 48.0),
    ('ND-BO-005', 8.14424, -63.55194, 48.0),
    ('ND-BO-006', 8.14618, -63.55095, 20.0),
    ('ND-BO-007', 8.14529, -63.55139, 34.0),
    ('ND-LA-001', 10.06778, -69.32085, 570.0),
    ('ND-LA-002', 10.06418, -69.31775, 565.0),
    ('ND-LA-003', 10.06609, -69.31939, 567.5),
    ('ND-LA-004', 10.04018, -69.27835, 590.0),
    ('ND-LA-005', 10.05229, -69.29814, 577.5),
    ('ND-TR-001', 9.36718, -70.43435, 790.0),
    ('ND-TR-002', 9.36728, -70.43465, 791.0),
    ('ND-TR-003', 9.36734, -70.43459, 790.5),
    ('ND-TR-004', 9.36748, -70.43395, 790.0),
    ('ND-TR-005', 9.36749, -70.43439, 790.5),
    ('ND-NE-001', 10.99938, -63.79585, 10.0),
    ('ND-NE-002', 10.99838, -63.79775, 2.0),
    ('ND-NE-003', 10.99899, -63.79689, 6.0),
    ('ND-NE-004', 11.00418, -63.78115, 1.0),
    ('ND-NE-005', 11.00139, -63.78954, 1.5),
    ('ND-DC-017', 10.51259, -66.91439, 942.5),
    ('ND-DC-018', 10.51659, -66.91334, 955.0),
    ('ND-MO-001', 9.74528, -63.17665, 65.0),
    ('ND-MO-002', 9.74688, -63.18365, 67.0),
    ('ND-MO-003', 9.74619, -63.18024, 66.0),
    ('ND-MO-004', 9.73318, -63.20415, 65.0),
    ('ND-MO-005', 9.74014, -63.19399, 66.0),
    ('ND-MI-001', 10.47798, -66.80485, 840.0),
    ('ND-MI-002', 10.47818, -66.80455, 842.0),
    ('ND-MI-003', 10.47819, -66.80479, 841.0),
    ('ND-MI-004', 10.49648, -66.83955, 850.0),
    ('ND-MI-005', 10.48744, -66.82214, 846.0),
    ('ND-ME-008', 8.60194, -71.14474, 1635.0),
    ('ND-ZU-008', 10.64258, -71.61035, 12.0),
    ('ND-ZU-009', 10.64304, -71.61354, 13.5),
    ('ND-NE-006', 11.06828, -63.92245, 98.0),
    ('ND-NE-007', 11.06848, -63.92265, 98.0),
    ('ND-NE-008', 11.06849, -63.92264, 98.0);
INSERT INTO via (CodigoVia, Nombre, Tipo) VALUES
    ('VIA-DC-01', 'Avenida Urdaneta', 'avenida'),
    ('VIA-DC-02', 'Avenida Baralt', 'avenida'),
    ('VIA-DC-03', 'Calle Norte 2 (esquina de Gradillas)', 'calle'),
    ('VIA-DC-04', 'Bulevar Panteón', 'bulevar'),
    ('VIA-DC-05', 'Avenida México', 'avenida'),
    ('VIA-DC-06', 'Calle Sur 4 (esquina de San Jacinto)', 'calle'),
    ('VIA-DC-07', 'Avenida Norte 10', 'avenida'),
    ('VIA-ZU-01', 'Avenida El Milagro', 'avenida'),
    ('VIA-ZU-02', 'Calle Carabobo', 'calle'),
    ('VIA-ZU-03', 'Avenida Padilla', 'avenida'),
    ('VIA-AR-01', 'Avenida Bolívar de Maracay', 'avenida'),
    ('VIA-AR-02', 'Carretera Maracay–Choroní', 'calle'),
    ('VIA-ME-01', 'Avenida 3 Independencia', 'avenida'),
    ('VIA-ME-02', 'Calle 23 Vargas', 'calle'),
    ('VIA-ME-03', 'Avenida 4 Bolívar', 'avenida'),
    ('VIA-FA-01', 'Calle Zamora', 'calle'),
    ('VIA-FA-02', 'Calle Ampíes', 'calle'),
    ('VIA-FA-03', 'Calle Falcón', 'calle'),
    ('VIA-FA-04', 'Bulevar Talavera', 'bulevar'),
    ('VIA-BO-01', 'Paseo Orinoco', 'calle'),
    ('VIA-BO-02', 'Calle Bolívar', 'calle'),
    ('VIA-BO-03', 'Calle Igualdad', 'calle'),
    ('VIA-LA-01', 'Avenida Venezuela', 'avenida'),
    ('VIA-LA-02', 'Calle 26', 'calle'),
    ('VIA-TR-01', 'Avenida Independencia', 'avenida'),
    ('VIA-TR-02', 'Calle Bolívar', 'calle'),
    ('VIA-NE-01', 'Calle El Fortín', 'calle'),
    ('VIA-NE-02', 'Bulevar Playa de Pampatar', 'bulevar'),
    ('VIA-DC-08', 'Bulevar de Sabana Grande', 'bulevar'),
    ('VIA-DC-09', 'Avenida Lecuna', 'avenida'),
    ('VIA-MO-01', 'Avenida Bolívar de Maturín', 'avenida'),
    ('VIA-MO-02', 'Calle Monagas', 'calle'),
    ('VIA-MI-01', 'Calle Guanche', 'calle'),
    ('VIA-MI-02', 'Calle Lino de Clemente', 'calle'),
    ('VIA-ME-04', 'Calle 13 Colón', 'calle'),
    ('VIA-ZU-04', 'Bulevar Santa Lucía', 'bulevar'),
    ('VIA-NE-03', 'Caminería de las Salinas', 'caminería');
INSERT INTO tramo (CodigoVia, NumeroTramo, Longitud, EstadoOperativo, Trazado, CondicionTerreno, CodigoNodoInicio, CodigoNodoFin) VALUES
    ('VIA-DC-01', 1, 60.0, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-001', 'ND-DC-003'),
    ('VIA-DC-01', 2, 60.0, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-003', 'ND-DC-002'),
    ('VIA-DC-02', 1, 111.46, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-002', 'ND-DC-005'),
    ('VIA-DC-02', 2, 140.49, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-005', 'ND-DC-004'),
    ('VIA-DC-03', 1, 60.0, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-004', 'ND-DC-007'),
    ('VIA-DC-03', 2, 60.0, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-007', 'ND-DC-006'),
    ('VIA-DC-04', 1, 707.46, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-006', 'ND-DC-009'),
    ('VIA-DC-04', 2, 680.29, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-009', 'ND-DC-008'),
    ('VIA-DC-05', 1, 91.42, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-010', 'ND-DC-012'),
    ('VIA-DC-05', 2, 60.0, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-012', 'ND-DC-011'),
    ('VIA-DC-06', 1, 244.7, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-011', 'ND-DC-014'),
    ('VIA-DC-06', 2, 222.98, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-014', 'ND-DC-013'),
    ('VIA-DC-07', 1, 281.73, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-008', 'ND-DC-016'),
    ('VIA-DC-07', 2, 245.02, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-016', 'ND-DC-015'),
    ('VIA-ZU-01', 1, 456.69, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-001', 'ND-ZU-003'),
    ('VIA-ZU-01', 2, 425.97, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-003', 'ND-ZU-002'),
    ('VIA-ZU-02', 1, 1415.3, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-002', 'ND-ZU-005'),
    ('VIA-ZU-02', 2, 1413.14, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-005', 'ND-ZU-004'),
    ('VIA-ZU-03', 1, 1313.21, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-004', 'ND-ZU-007'),
    ('VIA-ZU-03', 2, 1331.69, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-007', 'ND-ZU-006'),
    ('VIA-AR-01', 1, 16270.31, 'habilitado', 'a nivel', 'asfalto de montaña con curvas', 'ND-AR-001', 'ND-AR-003'),
    ('VIA-AR-01', 2, 16238.19, 'habilitado', 'a nivel', 'asfalto de montaña con curvas', 'ND-AR-003', 'ND-AR-002'),
    ('VIA-AR-02', 1, 1295.59, 'habilitado', 'a nivel', 'asfalto de montaña con curvas', 'ND-AR-002', 'ND-AR-005'),
    ('VIA-AR-02', 2, 1269.5, 'habilitado', 'a nivel', 'asfalto de montaña con curvas', 'ND-AR-005', 'ND-AR-004'),
    ('VIA-ME-01', 1, 60.0, 'habilitado', 'a nivel', 'adoquín colonial', 'ND-ME-001', 'ND-ME-003'),
    ('VIA-ME-01', 2, 60.0, 'habilitado', 'rampa', 'adoquín colonial', 'ND-ME-003', 'ND-ME-002'),
    ('VIA-ME-02', 1, 446.2, 'habilitado', 'a nivel', 'adoquín colonial', 'ND-ME-002', 'ND-ME-005'),
    ('VIA-ME-02', 2, 416.04, 'habilitado', 'rampa', 'adoquín colonial', 'ND-ME-005', 'ND-ME-004'),
    ('VIA-ME-03', 1, 778.88, 'habilitado', 'a nivel', 'adoquín colonial', 'ND-ME-004', 'ND-ME-007'),
    ('VIA-ME-03', 2, 814.68, 'habilitado', 'rampa', 'adoquín colonial', 'ND-ME-007', 'ND-ME-006'),
    ('VIA-FA-01', 1, 60.62, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-001', 'ND-FA-003'),
    ('VIA-FA-01', 2, 60.0, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-003', 'ND-FA-002'),
    ('VIA-FA-02', 1, 128.35, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-002', 'ND-FA-005'),
    ('VIA-FA-02', 2, 106.51, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-005', 'ND-FA-004'),
    ('VIA-FA-03', 1, 146.08, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-004', 'ND-FA-007'),
    ('VIA-FA-03', 2, 183.57, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-007', 'ND-FA-006'),
    ('VIA-FA-04', 1, 139.16, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-006', 'ND-FA-009'),
    ('VIA-FA-04', 2, 103.94, 'habilitado', 'a nivel', 'empedrado colonial', 'ND-FA-009', 'ND-FA-008'),
    ('VIA-BO-01', 1, 60.0, 'habilitado', 'a nivel', 'adoquín y concreto', 'ND-BO-001', 'ND-BO-003'),
    ('VIA-BO-01', 2, 60.0, 'habilitado', 'a nivel', 'adoquín y concreto', 'ND-BO-003', 'ND-BO-002'),
    ('VIA-BO-02', 1, 60.0, 'habilitado', 'a nivel', 'adoquín y concreto', 'ND-BO-002', 'ND-BO-005'),
    ('VIA-BO-02', 2, 60.0, 'habilitado', 'a nivel', 'adoquín y concreto', 'ND-BO-005', 'ND-BO-004'),
    ('VIA-BO-03', 1, 158.38, 'habilitado', 'a nivel', 'adoquín y concreto', 'ND-BO-004', 'ND-BO-007'),
    ('VIA-BO-03', 2, 137.72, 'habilitado', 'a nivel', 'adoquín y concreto', 'ND-BO-007', 'ND-BO-006'),
    ('VIA-LA-01', 1, 308.38, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-LA-001', 'ND-LA-003'),
    ('VIA-LA-01', 2, 347.64, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-LA-003', 'ND-LA-002'),
    ('VIA-LA-02', 1, 3151.8, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-LA-002', 'ND-LA-005'),
    ('VIA-LA-02', 2, 3188.92, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-LA-005', 'ND-LA-004'),
    ('VIA-TR-01', 1, 60.0, 'habilitado', 'a nivel', 'concreto con pendiente', 'ND-TR-001', 'ND-TR-003'),
    ('VIA-TR-01', 2, 60.0, 'habilitado', 'rampa', 'concreto con pendiente', 'ND-TR-003', 'ND-TR-002'),
    ('VIA-TR-02', 1, 60.0, 'habilitado', 'a nivel', 'concreto con pendiente', 'ND-TR-002', 'ND-TR-005'),
    ('VIA-TR-02', 2, 60.36, 'habilitado', 'rampa', 'concreto con pendiente', 'ND-TR-005', 'ND-TR-004'),
    ('VIA-NE-01', 1, 151.9, 'habilitado', 'a nivel', 'concreto y arena', 'ND-NE-001', 'ND-NE-003'),
    ('VIA-NE-01', 2, 144.77, 'habilitado', 'a nivel', 'concreto y arena', 'ND-NE-003', 'ND-NE-002'),
    ('VIA-NE-02', 1, 1195.75, 'habilitado', 'a nivel', 'concreto y arena', 'ND-NE-002', 'ND-NE-005'),
    ('VIA-NE-02', 2, 1208.62, 'habilitado', 'a nivel', 'concreto y arena', 'ND-NE-005', 'ND-NE-004'),
    ('VIA-DC-08', 1, 822.92, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-001', 'ND-DC-017'),
    ('VIA-DC-08', 2, 794.31, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-017', 'ND-DC-015'),
    ('VIA-DC-09', 1, 245.02, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-015', 'ND-DC-018'),
    ('VIA-DC-09', 2, 281.73, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-DC-018', 'ND-DC-008'),
    ('VIA-MO-01', 1, 507.79, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-MO-001', 'ND-MO-003'),
    ('VIA-MO-01', 2, 476.87, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-MO-003', 'ND-MO-002'),
    ('VIA-MO-02', 1, 1698.23, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-MO-002', 'ND-MO-005'),
    ('VIA-MO-02', 2, 1695.01, 'habilitado', 'a nivel', 'asfalto en buen estado', 'ND-MO-005', 'ND-MO-004'),
    ('VIA-MI-01', 1, 60.0, 'habilitado', 'a nivel', 'empedrado y concreto', 'ND-MI-001', 'ND-MI-003'),
    ('VIA-MI-01', 2, 60.0, 'habilitado', 'a nivel', 'empedrado y concreto', 'ND-MI-003', 'ND-MI-002'),
    ('VIA-MI-02', 1, 2726.95, 'habilitado', 'a nivel', 'empedrado y concreto', 'ND-MI-002', 'ND-MI-005'),
    ('VIA-MI-02', 2, 2690.81, 'habilitado', 'a nivel', 'empedrado y concreto', 'ND-MI-005', 'ND-MI-004'),
    ('VIA-ME-04', 1, 453.52, 'habilitado', 'a nivel', 'adoquín colonial', 'ND-ME-004', 'ND-ME-008'),
    ('VIA-ME-04', 2, 481.78, 'habilitado', 'rampa', 'adoquín colonial', 'ND-ME-008', 'ND-ME-001'),
    ('VIA-ZU-04', 1, 412.52, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-002', 'ND-ZU-009'),
    ('VIA-ZU-04', 2, 440.43, 'habilitado', 'a nivel', 'asfalto con baches menores', 'ND-ZU-009', 'ND-ZU-008'),
    ('VIA-NE-03', 1, 60.0, 'habilitado', 'a nivel', 'concreto y arena', 'ND-NE-006', 'ND-NE-008'),
    ('VIA-NE-03', 2, 60.0, 'habilitado', 'a nivel', 'concreto y arena', 'ND-NE-008', 'ND-NE-007');
INSERT INTO tramo_modo_permitido (CodigoVia, NumeroTramo, ModoPermitido) VALUES
    ('VIA-DC-01', 1, 'a pie'),
    ('VIA-DC-01', 1, 'transporte público'),
    ('VIA-DC-01', 1, 'vehículo adaptado'),
    ('VIA-DC-01', 1, 'bicicleta'),
    ('VIA-DC-01', 2, 'a pie'),
    ('VIA-DC-01', 2, 'transporte público'),
    ('VIA-DC-01', 2, 'vehículo adaptado'),
    ('VIA-DC-01', 2, 'bicicleta'),
    ('VIA-DC-02', 1, 'a pie'),
    ('VIA-DC-02', 1, 'transporte público'),
    ('VIA-DC-02', 1, 'vehículo adaptado'),
    ('VIA-DC-02', 2, 'a pie'),
    ('VIA-DC-02', 2, 'transporte público'),
    ('VIA-DC-02', 2, 'vehículo adaptado'),
    ('VIA-DC-02', 2, 'bicicleta'),
    ('VIA-DC-03', 1, 'a pie'),
    ('VIA-DC-03', 1, 'transporte público'),
    ('VIA-DC-03', 1, 'vehículo adaptado'),
    ('VIA-DC-03', 2, 'a pie'),
    ('VIA-DC-03', 2, 'transporte público'),
    ('VIA-DC-03', 2, 'vehículo adaptado'),
    ('VIA-DC-04', 1, 'a pie'),
    ('VIA-DC-04', 1, 'bicicleta'),
    ('VIA-DC-04', 2, 'a pie'),
    ('VIA-DC-04', 2, 'bicicleta'),
    ('VIA-DC-05', 1, 'a pie'),
    ('VIA-DC-05', 1, 'transporte público'),
    ('VIA-DC-05', 1, 'vehículo adaptado'),
    ('VIA-DC-05', 2, 'a pie'),
    ('VIA-DC-05', 2, 'transporte público'),
    ('VIA-DC-05', 2, 'vehículo adaptado'),
    ('VIA-DC-05', 2, 'bicicleta'),
    ('VIA-DC-06', 1, 'a pie'),
    ('VIA-DC-06', 1, 'transporte público'),
    ('VIA-DC-06', 1, 'vehículo adaptado'),
    ('VIA-DC-06', 2, 'a pie'),
    ('VIA-DC-06', 2, 'transporte público'),
    ('VIA-DC-06', 2, 'vehículo adaptado'),
    ('VIA-DC-07', 1, 'a pie'),
    ('VIA-DC-07', 1, 'transporte público'),
    ('VIA-DC-07', 1, 'vehículo adaptado'),
    ('VIA-DC-07', 1, 'bicicleta'),
    ('VIA-DC-07', 2, 'a pie'),
    ('VIA-DC-07', 2, 'transporte público'),
    ('VIA-DC-07', 2, 'vehículo adaptado'),
    ('VIA-DC-07', 2, 'bicicleta'),
    ('VIA-ZU-01', 1, 'a pie'),
    ('VIA-ZU-01', 1, 'transporte público'),
    ('VIA-ZU-01', 1, 'vehículo adaptado'),
    ('VIA-ZU-01', 2, 'a pie'),
    ('VIA-ZU-01', 2, 'transporte público'),
    ('VIA-ZU-01', 2, 'vehículo adaptado'),
    ('VIA-ZU-02', 1, 'a pie'),
    ('VIA-ZU-02', 1, 'transporte público'),
    ('VIA-ZU-02', 1, 'vehículo adaptado'),
    ('VIA-ZU-02', 2, 'a pie'),
    ('VIA-ZU-02', 2, 'transporte público'),
    ('VIA-ZU-02', 2, 'vehículo adaptado'),
    ('VIA-ZU-03', 1, 'a pie'),
    ('VIA-ZU-03', 1, 'transporte público'),
    ('VIA-ZU-03', 1, 'vehículo adaptado'),
    ('VIA-ZU-03', 1, 'bicicleta'),
    ('VIA-ZU-03', 2, 'a pie'),
    ('VIA-ZU-03', 2, 'transporte público'),
    ('VIA-ZU-03', 2, 'vehículo adaptado'),
    ('VIA-AR-01', 1, 'a pie'),
    ('VIA-AR-01', 1, 'transporte público'),
    ('VIA-AR-01', 1, 'vehículo adaptado'),
    ('VIA-AR-01', 1, 'bicicleta'),
    ('VIA-AR-01', 2, 'a pie'),
    ('VIA-AR-01', 2, 'transporte público'),
    ('VIA-AR-01', 2, 'vehículo adaptado'),
    ('VIA-AR-02', 1, 'a pie'),
    ('VIA-AR-02', 1, 'transporte público'),
    ('VIA-AR-02', 1, 'vehículo adaptado'),
    ('VIA-AR-02', 2, 'a pie'),
    ('VIA-AR-02', 2, 'transporte público'),
    ('VIA-AR-02', 2, 'vehículo adaptado'),
    ('VIA-ME-01', 1, 'a pie'),
    ('VIA-ME-01', 1, 'transporte público'),
    ('VIA-ME-01', 1, 'vehículo adaptado'),
    ('VIA-ME-01', 1, 'bicicleta'),
    ('VIA-ME-01', 2, 'a pie'),
    ('VIA-ME-02', 1, 'a pie'),
    ('VIA-ME-02', 1, 'transporte público'),
    ('VIA-ME-02', 1, 'vehículo adaptado'),
    ('VIA-ME-02', 2, 'a pie'),
    ('VIA-ME-03', 1, 'a pie'),
    ('VIA-ME-03', 1, 'transporte público'),
    ('VIA-ME-03', 1, 'vehículo adaptado'),
    ('VIA-ME-03', 2, 'a pie'),
    ('VIA-FA-01', 1, 'a pie'),
    ('VIA-FA-01', 1, 'transporte público'),
    ('VIA-FA-01', 1, 'vehículo adaptado'),
    ('VIA-FA-01', 2, 'a pie'),
    ('VIA-FA-01', 2, 'transporte público'),
    ('VIA-FA-01', 2, 'vehículo adaptado'),
    ('VIA-FA-02', 1, 'a pie'),
    ('VIA-FA-02', 1, 'transporte público'),
    ('VIA-FA-02', 1, 'vehículo adaptado'),
    ('VIA-FA-02', 2, 'a pie'),
    ('VIA-FA-02', 2, 'transporte público'),
    ('VIA-FA-02', 2, 'vehículo adaptado'),
    ('VIA-FA-03', 1, 'a pie'),
    ('VIA-FA-03', 1, 'transporte público'),
    ('VIA-FA-03', 1, 'vehículo adaptado'),
    ('VIA-FA-03', 2, 'a pie'),
    ('VIA-FA-03', 2, 'transporte público'),
    ('VIA-FA-03', 2, 'vehículo adaptado'),
    ('VIA-FA-04', 1, 'a pie'),
    ('VIA-FA-04', 1, 'bicicleta'),
    ('VIA-FA-04', 2, 'a pie'),
    ('VIA-FA-04', 2, 'bicicleta'),
    ('VIA-BO-01', 1, 'a pie'),
    ('VIA-BO-01', 1, 'transporte público'),
    ('VIA-BO-01', 1, 'vehículo adaptado'),
    ('VIA-BO-01', 2, 'a pie'),
    ('VIA-BO-01', 2, 'transporte público'),
    ('VIA-BO-01', 2, 'vehículo adaptado'),
    ('VIA-BO-02', 1, 'a pie'),
    ('VIA-BO-02', 1, 'transporte público'),
    ('VIA-BO-02', 1, 'vehículo adaptado'),
    ('VIA-BO-02', 2, 'a pie'),
    ('VIA-BO-02', 2, 'transporte público'),
    ('VIA-BO-02', 2, 'vehículo adaptado'),
    ('VIA-BO-03', 1, 'a pie'),
    ('VIA-BO-03', 1, 'transporte público'),
    ('VIA-BO-03', 1, 'vehículo adaptado'),
    ('VIA-BO-03', 2, 'a pie'),
    ('VIA-BO-03', 2, 'transporte público'),
    ('VIA-BO-03', 2, 'vehículo adaptado'),
    ('VIA-LA-01', 1, 'a pie'),
    ('VIA-LA-01', 1, 'transporte público'),
    ('VIA-LA-01', 1, 'vehículo adaptado'),
    ('VIA-LA-01', 2, 'a pie'),
    ('VIA-LA-01', 2, 'transporte público'),
    ('VIA-LA-01', 2, 'vehículo adaptado'),
    ('VIA-LA-02', 1, 'a pie'),
    ('VIA-LA-02', 1, 'transporte público'),
    ('VIA-LA-02', 1, 'vehículo adaptado'),
    ('VIA-LA-02', 2, 'a pie'),
    ('VIA-LA-02', 2, 'transporte público'),
    ('VIA-LA-02', 2, 'vehículo adaptado'),
    ('VIA-TR-01', 1, 'a pie'),
    ('VIA-TR-01', 1, 'transporte público'),
    ('VIA-TR-01', 1, 'vehículo adaptado'),
    ('VIA-TR-01', 2, 'a pie'),
    ('VIA-TR-01', 2, 'bicicleta'),
    ('VIA-TR-02', 1, 'a pie'),
    ('VIA-TR-02', 1, 'transporte público'),
    ('VIA-TR-02', 1, 'vehículo adaptado'),
    ('VIA-TR-02', 2, 'a pie'),
    ('VIA-NE-01', 1, 'a pie'),
    ('VIA-NE-01', 1, 'transporte público'),
    ('VIA-NE-01', 1, 'vehículo adaptado'),
    ('VIA-NE-01', 2, 'a pie'),
    ('VIA-NE-01', 2, 'transporte público'),
    ('VIA-NE-01', 2, 'vehículo adaptado'),
    ('VIA-NE-02', 1, 'a pie'),
    ('VIA-NE-02', 1, 'bicicleta'),
    ('VIA-NE-02', 2, 'a pie'),
    ('VIA-NE-02', 2, 'bicicleta'),
    ('VIA-DC-08', 1, 'a pie'),
    ('VIA-DC-08', 1, 'bicicleta'),
    ('VIA-DC-08', 2, 'a pie'),
    ('VIA-DC-08', 2, 'bicicleta'),
    ('VIA-DC-09', 1, 'a pie'),
    ('VIA-DC-09', 1, 'transporte público'),
    ('VIA-DC-09', 1, 'vehículo adaptado'),
    ('VIA-DC-09', 1, 'bicicleta'),
    ('VIA-DC-09', 2, 'a pie'),
    ('VIA-DC-09', 2, 'transporte público'),
    ('VIA-DC-09', 2, 'vehículo adaptado'),
    ('VIA-MO-01', 1, 'a pie'),
    ('VIA-MO-01', 1, 'transporte público'),
    ('VIA-MO-01', 1, 'vehículo adaptado'),
    ('VIA-MO-01', 2, 'a pie'),
    ('VIA-MO-01', 2, 'transporte público'),
    ('VIA-MO-01', 2, 'vehículo adaptado'),
    ('VIA-MO-01', 2, 'bicicleta'),
    ('VIA-MO-02', 1, 'a pie'),
    ('VIA-MO-02', 1, 'transporte público'),
    ('VIA-MO-02', 1, 'vehículo adaptado'),
    ('VIA-MO-02', 2, 'a pie'),
    ('VIA-MO-02', 2, 'transporte público'),
    ('VIA-MO-02', 2, 'vehículo adaptado'),
    ('VIA-MI-01', 1, 'a pie'),
    ('VIA-MI-01', 1, 'transporte público'),
    ('VIA-MI-01', 1, 'vehículo adaptado'),
    ('VIA-MI-01', 2, 'a pie'),
    ('VIA-MI-01', 2, 'transporte público'),
    ('VIA-MI-01', 2, 'vehículo adaptado'),
    ('VIA-MI-02', 1, 'a pie'),
    ('VIA-MI-02', 1, 'transporte público'),
    ('VIA-MI-02', 1, 'vehículo adaptado'),
    ('VIA-MI-02', 2, 'a pie'),
    ('VIA-MI-02', 2, 'transporte público'),
    ('VIA-MI-02', 2, 'vehículo adaptado'),
    ('VIA-ME-04', 1, 'a pie'),
    ('VIA-ME-04', 1, 'transporte público'),
    ('VIA-ME-04', 1, 'vehículo adaptado'),
    ('VIA-ME-04', 2, 'a pie'),
    ('VIA-ZU-04', 1, 'a pie'),
    ('VIA-ZU-04', 1, 'bicicleta'),
    ('VIA-ZU-04', 2, 'a pie'),
    ('VIA-ZU-04', 2, 'bicicleta'),
    ('VIA-NE-03', 1, 'a pie'),
    ('VIA-NE-03', 1, 'bicicleta'),
    ('VIA-NE-03', 2, 'a pie'),
    ('VIA-NE-03', 2, 'bicicleta');

-- Paradas de transporte, tramos a los que sirven y hitos cercanos
INSERT INTO parada (CodigoParada, Nombre, Modalidad, TarifaBasica, NivelAccesibilidad, EstadoOperativo, FrecuenciaPromedio, AforoMaximo, Latitud, Longitud, Elevacion, HoraApertura, HoraCierre, Techo, Iluminacion, Taquilla, Vigilancia, Estacionamiento, Bicicletero) VALUES
    ('MET-BELLASARTES', 'Estación Bellas Artes (Metro de Caracas)', 'metro', 0.5, 'alta', 'activa', 4, 1200, 10.49919, -66.89734, 904.5, '05:30', '23:00', TRUE, TRUE, TRUE, TRUE, FALSE, FALSE),
    ('MET-CAPITOLIO', 'Estación Capitolio (Metro de Caracas)', 'metro', 0.5, 'alta', 'activa', 3, 1500, 10.51659, -66.91334, 955.0, '05:30', '23:00', TRUE, TRUE, TRUE, TRUE, FALSE, FALSE),
    ('MET-LAHOYADA', 'Estación La Hoyada (Metro de Caracas)', 'metro', 0.5, 'media', 'en mantenimiento', 4, 900, 10.50646, -66.91396, 920.0, '05:30', '23:00', TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
    ('BUS-PANTEON', 'Parada Metrobús Panteón', 'autobús', 0.3, 'media', 'activa', 12, 60, 10.51446, -66.91246, 945.0, '05:00', '21:00', TRUE, FALSE, FALSE, FALSE, FALSE, FALSE),
    ('BUS-SANJOSE', 'Parada Metrobús San José', 'autobús', 0.3, 'baja', 'activa', 15, 50, 10.51806, -66.91366, 965.0, '05:00', '21:00', FALSE, FALSE, FALSE, FALSE, FALSE, FALSE),
    ('TEL-BARINITAS', 'Estación Barinitas (Teleférico Mukumbarí)', 'teleférico', 25.0, 'alta', 'activa', 20, 300, 8.59386, -71.14126, 1577.0, '08:00', '15:00', TRUE, TRUE, TRUE, TRUE, TRUE, FALSE),
    ('BUS-MILLA', 'Parada Trolebús Plaza de Milla', 'autobús', 0.25, 'alta', 'activa', 10, 80, 8.60496, -71.14416, 1640.0, '05:30', '20:00', TRUE, TRUE, FALSE, FALSE, FALSE, TRUE),
    ('BUS-BASILICA', 'Parada Basílica de Chiquinquirá', 'autobús', 0.3, 'media', 'activa', 15, 70, 10.64306, -71.61636, 15.0, '05:00', '21:00', TRUE, TRUE, FALSE, FALSE, FALSE, FALSE),
    ('EMB-MARACAIBO', 'Embarcadero Lacustre del Centro de Maracaibo', 'embarcadero lacustre', 3.0, 'media', 'activa', 60, 120, 10.63916, -71.60856, 8.0, '06:00', '18:00', TRUE, FALSE, TRUE, TRUE, FALSE, FALSE),
    ('EMB-PAMPATAR', 'Embarcadero Costero de Pampatar', 'embarcadero costero', 5.0, 'baja', 'activa', 45, 150, 10.99816, -63.79756, 2.0, '07:00', '17:00', FALSE, FALSE, TRUE, TRUE, TRUE, FALSE),
    ('BUS-CORO', 'Parada Casco Histórico de Coro', 'autobús', 0.25, 'media', 'activa', 20, 50, 11.41466, -69.67386, 18.0, '06:00', '19:00', TRUE, FALSE, FALSE, FALSE, FALSE, FALSE),
    ('BUS-ORINOCO', 'Parada Paseo Orinoco', 'autobús', 0.25, 'media', 'activa', 20, 60, 8.14596, -63.55076, 20.0, '06:00', '19:00', TRUE, TRUE, FALSE, FALSE, FALSE, FALSE),
    ('BUS-BQTO', 'Parada Transbarca Catedral', 'autobús', 0.3, 'alta', 'activa', 8, 100, 10.06756, -69.32066, 570.0, '05:30', '21:00', TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
    ('BUS-MARACAY', 'Parada Centro de Maracay', 'autobús', 0.25, 'baja', 'fuera de servicio', 25, 40, 10.25266, -67.59506, 445.0, '06:00', '19:00', FALSE, FALSE, FALSE, FALSE, FALSE, FALSE),
    ('MET-PETARE', 'Estación Petare (Metro de Caracas)', 'metro', 0.5, 'alta', 'activa', 4, 1300, 10.47776, -66.80466, 840.0, '05:30', '23:00', TRUE, TRUE, TRUE, TRUE, TRUE, FALSE);
INSERT INTO asociada_a (CodigoParada, CodigoVia, NumeroTramo) VALUES
    ('MET-BELLASARTES', 'VIA-DC-05', 1),
    ('MET-BELLASARTES', 'VIA-DC-05', 2),
    ('MET-CAPITOLIO', 'VIA-DC-07', 1),
    ('MET-CAPITOLIO', 'VIA-DC-07', 2),
    ('MET-LAHOYADA', 'VIA-DC-01', 2),
    ('MET-LAHOYADA', 'VIA-DC-02', 1),
    ('BUS-PANTEON', 'VIA-DC-04', 2),
    ('BUS-PANTEON', 'VIA-DC-07', 1),
    ('BUS-PANTEON', 'VIA-DC-09', 2),
    ('BUS-SANJOSE', 'VIA-DC-07', 2),
    ('BUS-SANJOSE', 'VIA-DC-08', 2),
    ('BUS-SANJOSE', 'VIA-DC-09', 1),
    ('TEL-BARINITAS', 'VIA-ME-03', 2),
    ('BUS-MILLA', 'VIA-ME-02', 2),
    ('BUS-MILLA', 'VIA-ME-03', 1),
    ('BUS-MILLA', 'VIA-ME-04', 1),
    ('BUS-BASILICA', 'VIA-ZU-01', 2),
    ('BUS-BASILICA', 'VIA-ZU-02', 1),
    ('BUS-BASILICA', 'VIA-ZU-04', 1),
    ('EMB-MARACAIBO', 'VIA-ZU-03', 2),
    ('EMB-PAMPATAR', 'VIA-NE-01', 2),
    ('EMB-PAMPATAR', 'VIA-NE-02', 1),
    ('BUS-CORO', 'VIA-FA-01', 1),
    ('BUS-ORINOCO', 'VIA-BO-03', 2),
    ('BUS-BQTO', 'VIA-LA-01', 1),
    ('BUS-MARACAY', 'VIA-AR-01', 1),
    ('MET-PETARE', 'VIA-MI-01', 1);
INSERT INTO cercana_a (CodigoParada, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, DistanciaCaminando) VALUES
    ('MET-BELLASARTES', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta alta', 36.16),
    ('MET-BELLASARTES', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja', 36.16),
    ('MET-BELLASARTES', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno', 117.05),
    ('MET-CAPITOLIO', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas', 206.95),
    ('MET-CAPITOLIO', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 299.86),
    ('MET-CAPITOLIO', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 1349.13),
    ('MET-LAHOYADA', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 7.49),
    ('MET-LAHOYADA', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 84.14),
    ('MET-LAHOYADA', 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador', 235.56),
    ('BUS-PANTEON', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 7.49),
    ('BUS-PANTEON', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas', 512.22),
    ('BUS-PANTEON', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 1081.18),
    ('BUS-SANJOSE', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas', 7.49),
    ('BUS-SANJOSE', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 498.81),
    ('BUS-SANJOSE', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 1543.14),
    ('TEL-BARINITAS', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas', 7.51),
    ('TEL-BARINITAS', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 754.41),
    ('TEL-BARINITAS', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida', 771.6),
    ('BUS-MILLA', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla', 7.51),
    ('BUS-MILLA', 'Mérida', 'Libertador', 'Sagrario', 'Museo Arquidiocesano de Mérida', 795.9),
    ('BUS-MILLA', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida', 822.16),
    ('BUS-BASILICA', 'Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá', 7.48),
    ('BUS-BASILICA', 'Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', 812.6),
    ('BUS-BASILICA', 'Zulia', 'Maracaibo', 'Bolívar', 'Plaza Bolívar de Maracaibo', 840.75),
    ('EMB-MARACAIBO', 'Zulia', 'Maracaibo', 'Bolívar', 'Centro de Arte de Maracaibo Lía Bermúdez', 7.48),
    ('EMB-MARACAIBO', 'Zulia', 'Maracaibo', 'Bolívar', 'Plaza Bolívar de Maracaibo', 394.53),
    ('EMB-MARACAIBO', 'Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', 482.87),
    ('EMB-PAMPATAR', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar', 7.48),
    ('EMB-PAMPATAR', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo', 280.38),
    ('EMB-PAMPATAR', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar', 2304.79),
    ('BUS-CORO', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro', 7.47),
    ('BUS-CORO', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro', 89.63),
    ('BUS-CORO', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica', 110.4),
    ('BUS-ORINOCO', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Paseo Orinoco de Ciudad Bolívar', 7.51),
    ('BUS-ORINOCO', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Casa del Congreso de Angostura', 279.2),
    ('BUS-ORINOCO', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Catedral de Santo Tomás de Ciudad Bolívar', 313.42),
    ('BUS-BQTO', 'Lara', 'Iribarren', 'Catedral', 'Catedral Metropolitana de Barquisimeto', 7.49),
    ('BUS-BQTO', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto', 622.31),
    ('BUS-MARACAY', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay', 7.49),
    ('BUS-MARACAY', 'Aragua', 'Girardot', 'Madre María de San José', 'Teatro de la Ópera de Maracay', 133.39),
    ('BUS-MARACAY', 'Aragua', 'Girardot', 'Madre María de San José', 'Museo Aeronáutico de Maracay', 473.37),
    ('MET-PETARE', 'Miranda', 'Sucre', 'Petare', 'Plaza Sucre de Petare', 7.49),
    ('MET-PETARE', 'Miranda', 'Sucre', 'Petare', 'Museo de Arte Popular de Petare Bárbaro Rivas', 46.79);

-- ===========================================================================
-- MÓDULO B · Rutas: cada una en su propia transacción lógica dentro del bloque.
-- RUTA + subclase (fija o dinámica) + categorías + etapas 1..n + tramos (TRANSITA).
-- Los triggers diferidos de Aaron verifican al COMMIT: especialización, ≥ 1 categoría, ≥ 2 etapas.
-- ===========================================================================
-- Ruta del Libertador en el Centro Histórico (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', '08:00', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 'Lic. Carmen Elena Rondón, cronista de Caracas');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 'Memoria independentista'), ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 'Monumento histórico');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 1, 0, 40, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 2, 5, 25, 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 3, 5, 30, 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 4, 5, 25, 'Distrito Capital', 'Libertador', 'Catedral', 'Museo Bolivariano', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 5, 19, 40, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 2, 'VIA-DC-01', 1, 1),
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 2, 'VIA-DC-01', 2, 2),
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 3, 'VIA-DC-02', 1, 1),
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 3, 'VIA-DC-02', 2, 2),
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 4, 'VIA-DC-03', 1, 1),
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 4, 'VIA-DC-03', 2, 2),
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 5, 'VIA-DC-04', 1, 1),
    ('Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', 5, 'VIA-DC-04', 2, 2);
-- Caracas de Museos (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Distrito Capital', 'Libertador', 'Caracas de Museos', '09:00', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Distrito Capital', 'Libertador', 'Caracas de Museos', 'Prof. Ignacio Sotillo, museólogo');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Distrito Capital', 'Libertador', 'Caracas de Museos', 'Museo'), ('Distrito Capital', 'Libertador', 'Caracas de Museos', 'Arte y artes escénicas');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Caracas de Museos', 1, 0, 45, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Caracas de Museos', 2, 5, 10, NULL, NULL, NULL, NULL, 'MET-BELLASARTES');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Caracas de Museos', 3, 5, 60, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Caracas de Museos', 4, 6, 25, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Distrito Capital', 'Libertador', 'Caracas de Museos', 2, 'VIA-DC-05', 1, 1),
    ('Distrito Capital', 'Libertador', 'Caracas de Museos', 3, 'VIA-DC-05', 2, 1),
    ('Distrito Capital', 'Libertador', 'Caracas de Museos', 4, 'VIA-DC-06', 1, 1),
    ('Distrito Capital', 'Libertador', 'Caracas de Museos', 4, 'VIA-DC-06', 2, 2);
-- Caracas en Metro: del Panteón a San José (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', '10:00', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 'Arq. Beatriz Montilla, urbanista');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 'Patrimonio religioso'), ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 'Arquitectura');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 1, 0, 40, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 2, 5, 10, NULL, NULL, NULL, NULL, 'MET-CAPITOLIO');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 3, 5, 45, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 2, 'VIA-DC-07', 1, 1),
    ('Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', 3, 'VIA-DC-07', 2, 1);
-- Maracaibo Histórico y Lacustre (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', '16:00', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 'Lic. Gilberto Urdaneta, cronista de Maracaibo');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 'Patrimonio religioso'), ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 'Tradiciones populares');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 1, 0, 40, 'Zulia', 'Maracaibo', 'Bolívar', 'Plaza Bolívar de Maracaibo', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 2, 12, 60, 'Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 3, 38, 60, 'Zulia', 'Maracaibo', 'Santa Lucía', 'Iglesia de Santa Lucía', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 4, 35, 25, 'Zulia', 'Maracaibo', 'Bolívar', 'Centro de Arte de Maracaibo Lía Bermúdez', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 2, 'VIA-ZU-01', 1, 1),
    ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 2, 'VIA-ZU-01', 2, 2),
    ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 3, 'VIA-ZU-02', 1, 1),
    ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 3, 'VIA-ZU-02', 2, 2),
    ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 4, 'VIA-ZU-03', 1, 1),
    ('Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre', 4, 'VIA-ZU-03', 2, 2);
-- De Maracay a la costa de Choroní (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', '07:00', 'media');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 'Ing. Ernesto Pacheco, guardaparques');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 'Patrimonio natural'), ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 'Playa');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 1, 0, 40, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 2, 46, 25, 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 3, 34, 40, 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 2, 'VIA-AR-01', 1, 1),
    ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 2, 'VIA-AR-01', 2, 2),
    ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 3, 'VIA-AR-02', 1, 1),
    ('Aragua', 'Girardot', 'De Maracay a la costa de Choroní', 3, 'VIA-AR-02', 2, 2);
-- Mérida de los Caballeros (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Mérida', 'Libertador', 'Mérida de los Caballeros', '08:00', 'media');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Mérida', 'Libertador', 'Mérida de los Caballeros', 'Dra. Inés Uzcátegui, historiadora (ULA)');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Mérida', 'Libertador', 'Mérida de los Caballeros', 'Casco colonial'), ('Mérida', 'Libertador', 'Mérida de los Caballeros', 'Mirador');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Mérida', 'Libertador', 'Mérida de los Caballeros', 1, 0, 45, 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Mérida', 'Libertador', 'Mérida de los Caballeros', 2, 5, 40, 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Mérida', 'Libertador', 'Mérida de los Caballeros', 3, 11, 60, 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Mérida', 'Libertador', 'Mérida de los Caballeros', 4, 21, 30, 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Mérida', 'Libertador', 'Mérida de los Caballeros', 2, 'VIA-ME-01', 1, 1),
    ('Mérida', 'Libertador', 'Mérida de los Caballeros', 2, 'VIA-ME-01', 2, 2),
    ('Mérida', 'Libertador', 'Mérida de los Caballeros', 3, 'VIA-ME-02', 1, 1),
    ('Mérida', 'Libertador', 'Mérida de los Caballeros', 3, 'VIA-ME-02', 2, 2),
    ('Mérida', 'Libertador', 'Mérida de los Caballeros', 4, 'VIA-ME-03', 1, 1),
    ('Mérida', 'Libertador', 'Mérida de los Caballeros', 4, 'VIA-ME-03', 2, 2);
-- Coro Colonial, Patrimonio de la Humanidad (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', '08:30', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 'Arq. Tomás Chirinos, conservador');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 'Casco colonial'), ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 'Arquitectura');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 1, 0, 30, 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 2, 5, 25, 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 3, 5, 45, 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 4, 5, 60, 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 5, 5, 30, 'Falcón', 'Miranda', 'Santa Ana', 'Casa de las Ventanas de Hierro', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 2, 'VIA-FA-01', 1, 1),
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 2, 'VIA-FA-01', 2, 2),
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 3, 'VIA-FA-02', 1, 1),
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 3, 'VIA-FA-02', 2, 2),
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 4, 'VIA-FA-03', 1, 1),
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 4, 'VIA-FA-03', 2, 2),
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 5, 'VIA-FA-04', 1, 1),
    ('Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', 5, 'VIA-FA-04', 2, 2);
-- Angostura del Orinoco (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', '09:00', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 'Lic. Américo Fernández, cronista de Ciudad Bolívar');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 'Memoria independentista'), ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 'Casco colonial');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 1, 0, 40, 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Plaza Bolívar de Ciudad Bolívar', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 2, 5, 60, 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Catedral de Santo Tomás de Ciudad Bolívar', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 3, 5, 45, 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Casa del Congreso de Angostura', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 4, 5, 60, 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Paseo Orinoco de Ciudad Bolívar', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 2, 'VIA-BO-01', 1, 1),
    ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 2, 'VIA-BO-01', 2, 2),
    ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 3, 'VIA-BO-02', 1, 1),
    ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 3, 'VIA-BO-02', 2, 2),
    ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 4, 'VIA-BO-03', 1, 1),
    ('Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', 4, 'VIA-BO-03', 2, 2);
-- Barquisimeto, capital musical (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Lara', 'Iribarren', 'Barquisimeto, capital musical', '09:00', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 'Mtra. Elsa Querales, musicóloga');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 'Patrimonio religioso'), ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 'Tradiciones populares');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 1, 0, 40, 'Lara', 'Iribarren', 'Catedral', 'Catedral Metropolitana de Barquisimeto', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 2, 9, 25, 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 3, 9, 60, 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de Santa Rosa de Lima', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 2, 'VIA-LA-01', 1, 1),
    ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 2, 'VIA-LA-01', 2, 2),
    ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 3, 'VIA-LA-02', 1, 1),
    ('Lara', 'Iribarren', 'Barquisimeto, capital musical', 3, 'VIA-LA-02', 2, 2);
-- Trujillo de la Paz (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Trujillo', 'Trujillo', 'Trujillo de la Paz', '08:00', 'media');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 'Prof. Rómulo Matheus, cronista de Trujillo');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 'Memoria independentista'), ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 'Patrimonio religioso');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 1, 0, 45, 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 2, 5, 40, 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 3, 5, 60, 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 2, 'VIA-TR-01', 1, 1),
    ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 2, 'VIA-TR-01', 2, 2),
    ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 3, 'VIA-TR-02', 1, 1),
    ('Trujillo', 'Trujillo', 'Trujillo de la Paz', 3, 'VIA-TR-02', 2, 2);
-- Pampatar entre castillos y salinas (fija)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', '15:00', 'baja');
INSERT INTO ruta_fija (NombreEstado, NombreMunicipio, NombreRuta, ExpertoCurador) VALUES ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 'Lic. Nelson Marval, historiador neoespartano');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 'Monumento histórico'), ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 'Playa');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 1, 0, 45, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 2, 5, 60, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 3, 32, 30, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 2, 'VIA-NE-01', 1, 1),
    ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 2, 'VIA-NE-01', 2, 2),
    ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 3, 'VIA-NE-02', 1, 1),
    ('Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', 3, 'VIA-NE-02', 2, 2);
-- Mi tarde en el centro de Caracas (dinámica)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', '14:00', 'baja');
INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento) VALUES ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 'cédula', 'V-18765432');
INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte) VALUES ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 'a pie');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 'Plaza'), ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 'Patrimonio religioso');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 1, 0, 45, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 2, 22, 40, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 3, 7, 40, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 2, 'VIA-DC-08', 1, 1),
    ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 2, 'VIA-DC-08', 2, 2),
    ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 3, 'VIA-DC-09', 1, 1),
    ('Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', 3, 'VIA-DC-09', 2, 2);
-- Maturín en un día (dinámica)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Monagas', 'Maturín', 'Maturín en un día', '08:30', 'baja');
INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento) VALUES ('Monagas', 'Maturín', 'Maturín en un día', 'cédula', 'V-22345671');
INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte) VALUES ('Monagas', 'Maturín', 'Maturín en un día', 'a pie'), ('Monagas', 'Maturín', 'Maturín en un día', 'transporte público');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Monagas', 'Maturín', 'Maturín en un día', 'Plaza'), ('Monagas', 'Maturín', 'Maturín en un día', 'Patrimonio religioso');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Monagas', 'Maturín', 'Maturín en un día', 1, 0, 45, 'Monagas', 'Maturín', 'San Simón', 'Plaza Bolívar de Maturín', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Monagas', 'Maturín', 'Maturín en un día', 2, 13, 40, 'Monagas', 'Maturín', 'San Simón', 'Catedral Nuestra Señora del Carmen de Maturín', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Monagas', 'Maturín', 'Maturín en un día', 3, 45, 60, 'Monagas', 'Maturín', 'Alto de los Godos', 'Plaza Cacique Guanaguaney', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Monagas', 'Maturín', 'Maturín en un día', 2, 'VIA-MO-01', 1, 1),
    ('Monagas', 'Maturín', 'Maturín en un día', 2, 'VIA-MO-01', 2, 2),
    ('Monagas', 'Maturín', 'Maturín en un día', 3, 'VIA-MO-02', 1, 1),
    ('Monagas', 'Maturín', 'Maturín en un día', 3, 'VIA-MO-02', 2, 2);
-- Petare a pie (dinámica)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Miranda', 'Sucre', 'Petare a pie', '09:00', 'media');
INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento) VALUES ('Miranda', 'Sucre', 'Petare a pie', 'cédula', 'V-19876543');
INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte) VALUES ('Miranda', 'Sucre', 'Petare a pie', 'a pie'), ('Miranda', 'Sucre', 'Petare a pie', 'bicicleta');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Miranda', 'Sucre', 'Petare a pie', 'Casco colonial'), ('Miranda', 'Sucre', 'Petare a pie', 'Arte y artes escénicas');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Miranda', 'Sucre', 'Petare a pie', 1, 0, 40, 'Miranda', 'Sucre', 'Petare', 'Plaza Sucre de Petare', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Miranda', 'Sucre', 'Petare a pie', 2, 5, 30, 'Miranda', 'Sucre', 'Petare', 'Museo de Arte Popular de Petare Bárbaro Rivas', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Miranda', 'Sucre', 'Petare a pie', 3, 72, 25, 'Miranda', 'Sucre', 'Leoncio Martínez', 'Parque Generalísimo Francisco de Miranda', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Miranda', 'Sucre', 'Petare a pie', 2, 'VIA-MI-01', 1, 1),
    ('Miranda', 'Sucre', 'Petare a pie', 2, 'VIA-MI-01', 2, 2),
    ('Miranda', 'Sucre', 'Petare a pie', 3, 'VIA-MI-02', 1, 1),
    ('Miranda', 'Sucre', 'Petare a pie', 3, 'VIA-MI-02', 2, 2);
-- Plazas de Mérida en silla de ruedas (dinámica)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', '10:00', 'baja');
INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento) VALUES ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', 'cédula', 'V-17654321');
INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte) VALUES ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', 'vehículo adaptado');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', 'Plaza');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', 1, 0, 40, 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', 2, 12, 40, 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', 2, 'VIA-ME-04', 1, 1),
    ('Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', 2, 'VIA-ME-04', 2, 2);
-- Atardecer zuliano (dinámica)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Zulia', 'Maracaibo', 'Atardecer zuliano', '17:00', 'baja');
INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento) VALUES ('Zulia', 'Maracaibo', 'Atardecer zuliano', 'cédula', 'V-23901456');
INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte) VALUES ('Zulia', 'Maracaibo', 'Atardecer zuliano', 'transporte público');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Zulia', 'Maracaibo', 'Atardecer zuliano', 'Plaza'), ('Zulia', 'Maracaibo', 'Atardecer zuliano', 'Arte y artes escénicas');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Zulia', 'Maracaibo', 'Atardecer zuliano', 1, 0, 40, 'Zulia', 'Maracaibo', 'Bolívar', 'Plaza Bolívar de Maracaibo', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Zulia', 'Maracaibo', 'Atardecer zuliano', 2, 12, 60, 'Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Zulia', 'Maracaibo', 'Atardecer zuliano', 3, 11, 25, 'Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Zulia', 'Maracaibo', 'Atardecer zuliano', 2, 'VIA-ZU-01', 1, 1),
    ('Zulia', 'Maracaibo', 'Atardecer zuliano', 2, 'VIA-ZU-01', 2, 2),
    ('Zulia', 'Maracaibo', 'Atardecer zuliano', 3, 'VIA-ZU-04', 1, 1),
    ('Zulia', 'Maracaibo', 'Atardecer zuliano', 3, 'VIA-ZU-04', 2, 2);
-- Santa Ana del Norte en bicicleta (dinámica)
INSERT INTO ruta (NombreEstado, NombreMunicipio, NombreRuta, MejorHorarioInicio, NivelDificultad) VALUES ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', '07:30', 'baja');
INSERT INTO ruta_dinamica (NombreEstado, NombreMunicipio, NombreRuta, TipoDocumento, NumeroDocumento) VALUES ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 'pasaporte', 'PAB345678');
INSERT INTO ruta_dinamica_preferencia (NombreEstado, NombreMunicipio, NombreRuta, PreferenciaTransporte) VALUES ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 'bicicleta');
INSERT INTO clasifica_ruta (EstadoRuta, MunicipioRuta, NombreRuta, NombreCategoria) VALUES ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 'Plaza'), ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 'Patrimonio religioso');
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 1, 0, 45, 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Plaza Bolívar de Santa Ana', NULL);
INSERT INTO etapa (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, TiempoTraslado, TiempoPermanencia, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoParada) VALUES ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 2, 5, 45, 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Iglesia de Santa Ana del Norte', NULL);
INSERT INTO transita (NombreEstado, NombreMunicipio, NombreRuta, NumeroOrden, CodigoVia, NumeroTramo, Secuencia) VALUES
    ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 2, 'VIA-NE-03', 1, 1),
    ('Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta', 2, 'VIA-NE-03', 2, 2);

-- MÓDULO C · Guías adscritos a las rutas fijas de su zona
INSERT INTO adscrito_a (NumeroRTN, CodigoLicencia, EstadoRuta, MunicipioRuta, NombreRuta) VALUES
    ('RTN-0100231', 'LIC-DC-0451', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('RTN-0100231', 'LIC-DC-0451', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('RTN-0100231', 'LIC-DC-0451', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('RTN-0100587', 'LIC-DC-0712', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('RTN-0100587', 'LIC-DC-0712', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('RTN-0100587', 'LIC-DC-0712', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('RTN-0100932', 'LIC-DC-0988', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('RTN-0100932', 'LIC-DC-0988', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('RTN-0100932', 'LIC-DC-0988', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('RTN-0200114', 'LIC-ZU-0233', 'Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre'),
    ('RTN-0300478', 'LIC-AR-0154', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('RTN-0400266', 'LIC-ME-0310', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('RTN-0400391', 'LIC-ME-0347', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('RTN-0500123', 'LIC-FA-0098', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('RTN-0600207', 'LIC-BO-0121', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco'),
    ('RTN-0700342', 'LIC-LA-0176', 'Lara', 'Iribarren', 'Barquisimeto, capital musical'),
    ('RTN-0800155', 'LIC-TR-0064', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('RTN-0900418', 'LIC-NE-0287', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas');

-- ---------------------------------------------------------------------------
-- MÓDULO C · Servicios (RR-C-13: los ofrece un comercio, un guía o una institución)
-- ---------------------------------------------------------------------------
INSERT INTO servicio (CodigoServicio, NombreServicio, Tipologia, Descripcion, Precio, Latitud, Longitud, Elevacion, IdUsuarioOferente) VALUES
    ('SRV-001', 'Desayuno criollo con arepas', 'alimentación', 'Arepas, perico, queso blanco y café guayoyo en el centro histórico.', 6.5, 10.5062, -66.91435, 920.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40123456-7')),
    ('SRV-002', 'Café y golfeados de la tarde', 'alimentación', 'Merienda caraqueña con golfeados y café con leche.', 4.0, 10.5062, -66.91435, 920.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40123456-7')),
    ('SRV-003', 'Habitación doble con desayuno', 'hospedaje', 'Habitación en casona colonial restaurada a dos cuadras de la Casa Natal.', 45.0, 10.5044, -66.91385, 918.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41234567-0')),
    ('SRV-004', 'Taller de cestería y tallado', 'artesanía', 'Taller de dos horas con artesanos de La Pastora.', 12.0, 10.5142, -66.91225, 945.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42345678-3')),
    ('SRV-005', 'Almuerzo marabino: patacón y chivo en coco', 'alimentación', 'Platos típicos zulianos frente a la Basílica.', 11.0, 10.6428, -71.61615, 15.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40987654-1')),
    ('SRV-006', 'Degustación de helados andinos', 'alimentación', 'Seis sabores andinos en copa de degustación.', 5.0, 8.598, -71.14455, 1630.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41098765-4')),
    ('SRV-007', 'Noche en posada con chimenea', 'hospedaje', 'Habitación con chimenea y pisca andina al amanecer.', 38.0, 8.6047, -71.14395, 1640.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42109876-8')),
    ('SRV-008', 'Caja de dulces corianos', 'alimentación', 'Dulce de leche de cabra, conservas de coco y huevos chimbos.', 7.5, 11.4144, -69.67365, 18.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40876543-2')),
    ('SRV-009', 'Cena con vista al Orinoco', 'alimentación', 'Sapoara a la plancha y postre de merey en terraza.', 14.0, 8.1457, -63.55055, 20.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41765432-5')),
    ('SRV-010', 'Paseo en lancha por la costa de Pampatar', 'transporte', 'Recorrido de 90 minutos frente al castillo y las salinas.', 20.0, 10.9989, -63.79545, 10.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42654321-9')),
    ('SRV-011', 'Café larense y acemitas', 'alimentación', 'Café de Sanare con acemitas recién horneadas.', 4.5, 10.0673, -69.32045, 570.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40765432-6')),
    ('SRV-012', 'Almuerzo trujillano', 'alimentación', 'Mojo trujillano y cabrito con arepa de trigo.', 10.0, 9.3667, -70.43395, 790.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41654321-3')),
    ('SRV-013', 'Traslado Maracay–Choroní ida y vuelta', 'transporte', 'Camioneta 4x4 por el Parque Nacional Henri Pittier.', 25.0, 10.2524, -67.59485, 445.0, (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42543210-7')),
    ('SRV-014', 'Visita guiada al centro histórico', 'guiado', 'Recorrido narrado de dos horas por el casco fundacional.', 18.0, 10.5062, -66.91435, 920.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('SRV-015', 'Recorrido guiado por museos de Caracas', 'guiado', 'Bellas Artes, Ciencias y Museo de los Niños con guía bilingüe.', 22.0, 10.4984, -66.89635, 905.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100587' AND CodigoLicencia = 'LIC-DC-0712')),
    ('SRV-016', 'Caminata guiada por iglesias marabinas', 'guiado', 'Basílica, Santa Lucía y la historia de la Chinita.', 15.0, 10.6428, -71.61615, 15.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0200114' AND CodigoLicencia = 'LIC-ZU-0233')),
    ('SRV-017', 'Excursión de aves en Henri Pittier', 'guiado', 'Observación de aves en el paso de Portachuelo con binoculares.', 30.0, 10.2524, -67.59485, 445.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0300478' AND CodigoLicencia = 'LIC-AR-0154')),
    ('SRV-018', 'Caminata guiada por la Mérida colonial', 'guiado', 'Plazas, catedral y cuentos de la ciudad de los caballeros.', 16.0, 8.598, -71.14455, 1630.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0400266' AND CodigoLicencia = 'LIC-ME-0310')),
    ('SRV-019', 'Recorrido de patrimonio en Coro', 'guiado', 'Casas coloniales y técnicas de bahareque con guía especialista.', 15.0, 11.4144, -69.67365, 18.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0500123' AND CodigoLicencia = 'LIC-FA-0098')),
    ('SRV-020', 'Ruta histórica de Angostura', 'guiado', 'El Congreso de Angostura y el discurso de 1819, in situ.', 14.0, 8.1435, -63.55145, 48.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0600207' AND CodigoLicencia = 'LIC-BO-0121')),
    ('SRV-021', 'Visita institucional al Panteón Nacional', 'cultural', 'Recorrido oficial con personal del Instituto del Patrimonio Cultural.', 0.0, 10.5142, -66.91225, 945.0, (SELECT IdUsuario FROM institucion WHERE RIFInstitucion = 'G-20003456-1')),
    ('SRV-022', 'Charla de patrimonio colonial de Coro', 'cultural', 'Charla abierta sobre la conservación del casco de Coro.', 0.0, 11.4144, -69.67365, 18.0, (SELECT IdUsuario FROM institucion WHERE RIFInstitucion = 'G-20003456-1')),
    ('SRV-023', 'Permiso de acampada en Choroní', 'permiso', 'Permiso diario de acampada en zona autorizada del parque nacional.', 3.0, 10.504, -67.60705, 3.0, (SELECT IdUsuario FROM institucion WHERE RIFInstitucion = 'G-20001214-3')),
    ('SRV-024', 'Taller de seguridad para senderistas', 'cultural', 'Taller de prevención de riesgos en rutas de montaña.', 0.0, 10.2524, -67.59485, 445.0, (SELECT IdUsuario FROM institucion WHERE RIFInstitucion = 'G-20009112-6')),
    ('SRV-025', 'Ruta del café merideño', 'guiado', 'Visita a una finca cafetalera cercana con degustación.', 24.0, 8.6047, -71.14395, 1640.0, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0400391' AND CodigoLicencia = 'LIC-ME-0347'));

-- ---------------------------------------------------------------------------
-- MÓDULO C · Experiencias (RR-C-04: al menos un hito o un servicio; RR-C-06: hitos de su ruta)
-- ---------------------------------------------------------------------------
INSERT INTO experiencia (Titulo, FechaActivacion, Descripcion, PrecioTotal, CupoMaximo, PorcentajeDescuento, FechaVencimiento, CodigoPromocional, RIFComercio, NumeroRTN, CodigoLicencia, EstadoRuta, MunicipioRuta, NombreRuta) VALUES
    ('Caracas Bolivariana', '2026-11-01', 'Medio día por la Caracas de Bolívar con desayuno criollo incluido.', 25.0, 15, 10, '2027-01-31', 'BOLIVAR10', 'J-40123456-7', 'RTN-0100231', 'LIC-DC-0451', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('Noche de museos', '2026-11-15', 'Tarde de museos con guía bilingüe y café al cierre.', 30.0, 12, 15, '2027-02-28', 'MUSEOS15', 'J-40123456-7', 'RTN-0100587', 'LIC-DC-0712', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('Artesanos del Panteón', '2026-10-01', 'Ruta del Panteón a San José con taller de artesanía.', 20.0, 10, 5, '2026-12-31', 'ARTESANO5', 'J-42345678-3', 'RTN-0100932', 'LIC-DC-0988', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('Maracaibo de la Chinita', '2026-11-10', 'Iglesias marabinas, gaitas y almuerzo típico.', 28.0, 20, 12, '2027-01-15', 'CHINITA12', 'J-40987654-1', 'RTN-0200114', 'LIC-ZU-0233', 'Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre'),
    ('Choroní entre aves y mar', '2026-11-20', 'Traslado 4x4, avistamiento de aves y tarde de playa.', 55.0, 8, 10, '2027-03-31', 'CHORONI10', 'J-42543210-7', 'RTN-0300478', 'LIC-AR-0154', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('Mérida colonial y helados', '2026-11-05', 'Caminata por la Mérida colonial con degustación de helados.', 22.0, 15, 8, '2027-01-31', 'MERIDA8', 'J-41098765-4', 'RTN-0400266', 'LIC-ME-0310', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('Coro de barro y viento', '2026-11-01', 'Casco colonial de Coro con dulces corianos.', 20.0, 15, 10, '2027-02-15', 'CORO10', 'J-40876543-2', 'RTN-0500123', 'LIC-FA-0098', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('Atardecer en Angostura', '2026-11-12', 'Ruta del Congreso de Angostura y cena frente al Orinoco.', 30.0, 20, 10, '2027-01-31', 'ORINOCO10', 'J-41765432-5', 'RTN-0600207', 'LIC-BO-0121', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco'),
    ('Barquisimeto en clave de cuatro', '2026-12-15', 'Templos y museo con café larense (próximamente).', 15.0, 25, 0, '2027-03-15', 'CUATRO2027', 'J-40765432-6', 'RTN-0700342', 'LIC-LA-0176', 'Lara', 'Iribarren', 'Barquisimeto, capital musical'),
    ('Trujillo, memoria de 1813', '2026-07-01', 'Ruta de la Guerra a Muerte con almuerzo trujillano.', 18.0, 15, 5, '2026-09-30', 'TRUJILLO5', 'J-41654321-3', 'RTN-0800155', 'LIC-TR-0064', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('Pampatar en lancha', '2026-10-15', 'Castillo, salinas y paseo en lancha por la costa.', 35.0, 10, 12, '2027-01-10', 'PAMPATAR12', 'J-42654321-9', 'RTN-0900418', 'LIC-NE-0287', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('Caracas Bolivariana', '2026-06-01', 'Edición de vacaciones escolares (ya vencida).', 22.0, 20, 20, '2026-08-31', 'VACACIONES20', NULL, 'RTN-0100231', 'LIC-DC-0451', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico');
INSERT INTO incluye_hito (Titulo, FechaActivacion, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito) VALUES
    ('Caracas Bolivariana', '2026-11-01', 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    ('Caracas Bolivariana', '2026-11-01', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('Noche de museos', '2026-11-15', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    ('Noche de museos', '2026-11-15', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja'),
    ('Artesanos del Panteón', '2026-10-01', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('Artesanos del Panteón', '2026-10-01', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('Maracaibo de la Chinita', '2026-11-10', 'Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá'),
    ('Maracaibo de la Chinita', '2026-11-10', 'Zulia', 'Maracaibo', 'Santa Lucía', 'Iglesia de Santa Lucía'),
    ('Choroní entre aves y mar', '2026-11-20', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('Mérida colonial y helados', '2026-11-05', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('Mérida colonial y helados', '2026-11-05', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('Coro de barro y viento', '2026-11-01', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('Coro de barro y viento', '2026-11-01', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('Atardecer en Angostura', '2026-11-12', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Casa del Congreso de Angostura'),
    ('Atardecer en Angostura', '2026-11-12', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Paseo Orinoco de Ciudad Bolívar'),
    ('Barquisimeto en clave de cuatro', '2026-12-15', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto'),
    ('Trujillo, memoria de 1813', '2026-07-01', 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    ('Pampatar en lancha', '2026-10-15', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('Pampatar en lancha', '2026-10-15', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('Caracas Bolivariana', '2026-06-01', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('Caracas Bolivariana', '2026-06-01', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas');
INSERT INTO incluye_servicio (Titulo, FechaActivacion, CodigoServicio) VALUES
    ('Caracas Bolivariana', '2026-11-01', 'SRV-001'),
    ('Caracas Bolivariana', '2026-11-01', 'SRV-014'),
    ('Noche de museos', '2026-11-15', 'SRV-002'),
    ('Noche de museos', '2026-11-15', 'SRV-015'),
    ('Artesanos del Panteón', '2026-10-01', 'SRV-004'),
    ('Maracaibo de la Chinita', '2026-11-10', 'SRV-005'),
    ('Maracaibo de la Chinita', '2026-11-10', 'SRV-016'),
    ('Choroní entre aves y mar', '2026-11-20', 'SRV-013'),
    ('Choroní entre aves y mar', '2026-11-20', 'SRV-017'),
    ('Mérida colonial y helados', '2026-11-05', 'SRV-006'),
    ('Mérida colonial y helados', '2026-11-05', 'SRV-018'),
    ('Coro de barro y viento', '2026-11-01', 'SRV-008'),
    ('Coro de barro y viento', '2026-11-01', 'SRV-019'),
    ('Atardecer en Angostura', '2026-11-12', 'SRV-009'),
    ('Atardecer en Angostura', '2026-11-12', 'SRV-020'),
    ('Barquisimeto en clave de cuatro', '2026-12-15', 'SRV-011'),
    ('Trujillo, memoria de 1813', '2026-07-01', 'SRV-012'),
    ('Pampatar en lancha', '2026-10-15', 'SRV-010'),
    ('Caracas Bolivariana', '2026-06-01', 'SRV-014');

-- ===========================================================================
-- MÓDULO A · Actividad de los visitantes
-- Recorridos (completados, abandonados y algunos en curso hoy), visitas dentro
-- del horario de cada hito y evaluaciones verificadas (RR-A-08).
-- ===========================================================================
INSERT INTO recorrido (TipoDocumento, NumeroDocumento, FechaHoraInicio, FechaHoraFin, Estatus, EstadoRuta, MunicipioRuta, NombreRuta) VALUES
    ('cédula', 'V-18765432', '2026-10-16 16:05:00', '2026-10-16 20:20:00', 'abandonado', 'Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre'),
    ('cédula', 'V-20456789', '2026-10-24 08:10:00', '2026-10-24 09:51:00', 'abandonado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('cédula', 'V-20456789', '2026-09-26 07:10:00', '2026-09-26 10:25:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-16234098', '2026-09-19 08:00:00', '2026-09-19 11:24:00', 'completado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('cédula', 'V-16234098', '2026-10-01 08:10:00', '2026-10-01 11:00:00', 'completado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('cédula', 'V-16234098', '2026-09-26 09:20:00', '2026-09-26 12:11:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('cédula', 'V-22345671', '2026-09-06 07:10:00', '2026-09-06 09:45:00', 'abandonado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-25678123', '2026-10-17 10:20:00', '2026-10-17 12:15:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('cédula', 'V-25678123', '2026-11-20 08:20:00', '2026-11-20 11:10:00', 'completado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('cédula', 'V-14987321', '2026-10-31 09:20:00', '2026-10-31 12:11:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('cédula', 'V-14987321', '2026-10-09 10:00:00', '2026-10-09 11:45:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('cédula', 'V-14987321', '2026-09-12 09:00:00', '2026-09-12 11:33:00', 'completado', 'Lara', 'Iribarren', 'Barquisimeto, capital musical'),
    ('cédula', 'V-27123456', '2026-09-24 15:10:00', '2026-09-24 18:12:00', 'completado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'V-19876543', '2026-10-10 07:05:00', '2026-10-10 08:46:00', 'abandonado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-19876543', '2026-10-22 08:30:00', '2026-10-22 12:15:00', 'completado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('cédula', 'V-23456098', '2026-10-14 08:20:00', '2026-10-14 09:45:00', 'abandonado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('cédula', 'V-23456098', '2026-11-15 08:30:00', '2026-11-15 09:35:00', 'abandonado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('cédula', 'V-23456098', '2026-11-02 08:00:00', '2026-11-02 09:00:00', 'abandonado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('cédula', 'V-12543876', '2026-09-19 08:00:00', '2026-09-19 11:42:00', 'completado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('cédula', 'V-26789012', '2026-09-08 08:30:00', '2026-09-08 12:15:00', 'completado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('cédula', 'V-26789012', '2026-11-05 08:05:00', '2026-11-05 11:37:00', 'completado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('cédula', 'V-21098765', '2026-10-31 15:10:00', '2026-10-31 18:17:00', 'completado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'V-21098765', '2026-10-29 08:10:00', '2026-10-29 09:25:00', 'abandonado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('cédula', 'V-21098765', '2026-10-18 07:05:00', '2026-10-18 10:10:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-17654321', '2026-10-15 08:05:00', '2026-10-15 11:19:00', 'completado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('cédula', 'V-28901234', '2026-09-28 15:05:00', '2026-09-28 15:55:00', 'abandonado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'V-28901234', '2026-11-21 07:05:00', '2026-11-21 10:10:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-15432109', '2026-10-07 08:50:00', '2026-10-07 12:30:00', 'completado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('cédula', 'V-15432109', '2026-10-19 09:05:00', '2026-10-19 10:28:00', 'abandonado', 'Lara', 'Iribarren', 'Barquisimeto, capital musical'),
    ('cédula', 'V-15432109', '2026-10-02 08:00:00', '2026-10-02 10:45:00', 'completado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('cédula', 'V-24567890', '2026-10-30 15:20:00', '2026-10-30 18:27:00', 'completado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'V-29012345', '2026-09-17 08:00:00', '2026-09-17 11:14:00', 'completado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('cédula', 'V-29012345', '2026-10-12 08:20:00', '2026-10-12 09:25:00', 'abandonado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('cédula', 'V-13210987', '2026-10-23 07:05:00', '2026-10-23 10:25:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-13210987', '2026-10-30 15:20:00', '2026-10-30 18:27:00', 'completado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'V-13210987', '2026-10-31 08:05:00', '2026-10-31 11:52:00', 'completado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('cédula', 'V-26543210', '2026-10-01 08:10:00', '2026-10-01 10:45:00', 'completado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('cédula', 'V-20987612', '2026-09-27 10:05:00', '2026-09-27 12:00:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('cédula', 'V-20987612', '2026-09-15 09:10:00', '2026-09-15 11:48:00', 'completado', 'Lara', 'Iribarren', 'Barquisimeto, capital musical'),
    ('cédula', 'V-18345670', '2026-11-07 07:00:00', '2026-11-07 10:20:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-18345670', '2026-11-01 10:10:00', '2026-11-01 12:10:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('cédula', 'V-18345670', '2026-09-16 09:00:00', '2026-09-16 11:05:00', 'abandonado', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco'),
    ('cédula', 'V-22678901', '2026-10-18 09:20:00', '2026-10-18 11:25:00', 'abandonado', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco'),
    ('cédula', 'E-84123456', '2026-09-10 07:20:00', '2026-09-10 10:40:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'E-84123456', '2026-09-14 08:50:00', '2026-09-14 10:55:00', 'abandonado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('cédula', 'E-82345671', '2026-09-27 15:20:00', '2026-09-27 18:27:00', 'completado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'E-82345671', '2026-10-24 08:20:00', '2026-10-24 12:07:00', 'completado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('cédula', 'E-82345671', '2026-09-09 08:20:00', '2026-09-09 11:49:00', 'completado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('pasaporte', 'AV1234567', '2026-10-19 08:35:00', '2026-10-19 12:20:00', 'completado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('pasaporte', 'PAB345678', '2026-10-10 15:10:00', '2026-10-10 16:15:00', 'abandonado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('pasaporte', 'PAB345678', '2026-10-06 09:10:00', '2026-10-06 12:50:00', 'completado', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco'),
    ('pasaporte', 'YA7654321', '2026-10-08 10:05:00', '2026-10-08 11:50:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('pasaporte', 'YA7654321', '2026-09-16 09:00:00', '2026-09-16 11:51:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('pasaporte', 'YA7654321', '2026-10-12 07:10:00', '2026-10-12 10:30:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('pasaporte', 'FT2345678', '2026-10-15 08:10:00', '2026-10-15 09:40:00', 'abandonado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('pasaporte', 'C01X23456', '2026-10-25 10:20:00', '2026-10-25 12:15:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('pasaporte', 'C01X23456', '2026-09-24 09:00:00', '2026-09-24 11:21:00', 'abandonado', 'Distrito Capital', 'Libertador', 'Caracas de Museos'),
    ('pasaporte', '567812345', '2026-11-05 08:05:00', '2026-11-05 11:37:00', 'completado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('pasaporte', '567812345', '2026-11-06 09:20:00', '2026-11-06 11:43:00', 'completado', 'Lara', 'Iribarren', 'Barquisimeto, capital musical'),
    ('pasaporte', '567812345', '2026-11-16 16:10:00', '2026-11-16 18:40:00', 'abandonado', 'Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre'),
    ('pasaporte', '19AB45678', '2026-10-28 08:10:00', '2026-10-28 11:00:00', 'completado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('pasaporte', 'AAE123456', '2026-11-10 10:10:00', '2026-11-10 11:20:00', 'abandonado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('pasaporte', 'AAE123456', '2026-10-24 07:10:00', '2026-10-24 10:30:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('pasaporte', 'P12345678', '2026-11-08 08:50:00', '2026-11-08 10:05:00', 'abandonado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('pasaporte', 'P12345678', '2026-11-19 07:05:00', '2026-11-19 10:20:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('pasaporte', 'P12345678', '2026-09-07 08:20:00', '2026-09-07 09:05:00', 'abandonado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('pasaporte', 'G23456789', '2026-10-03 08:05:00', '2026-10-03 10:55:00', 'completado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('pasaporte', '548765432', '2026-10-23 15:10:00', '2026-10-23 17:42:00', 'abandonado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('pasaporte', '548765432', '2026-10-31 09:10:00', '2026-10-31 12:50:00', 'completado', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco'),
    ('pasaporte', 'BX9876543', '2026-10-08 10:05:00', '2026-10-08 12:00:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('pasaporte', 'BX9876543', '2026-11-24 07:20:00', '2026-11-24 10:25:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('pasaporte', 'BX9876543', '2026-09-25 08:10:00', '2026-09-25 11:52:00', 'completado', 'Mérida', 'Libertador', 'Mérida de los Caballeros'),
    ('cédula', 'V-30123456', '2026-09-25 15:10:00', '2026-09-25 18:17:00', 'completado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'V-11098234', '2026-11-01 10:20:00', '2026-11-01 12:20:00', 'completado', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José'),
    ('cédula', 'V-11098234', '2026-11-08 07:10:00', '2026-11-08 10:25:00', 'completado', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní'),
    ('cédula', 'V-27890345', '2026-10-25 15:20:00', '2026-10-25 18:12:00', 'completado', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas'),
    ('cédula', 'V-27890345', '2026-11-23 08:50:00', '2026-11-23 12:30:00', 'completado', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad'),
    ('cédula', 'V-27890345', '2026-11-08 08:05:00', '2026-11-08 09:40:00', 'abandonado', 'Trujillo', 'Trujillo', 'Trujillo de la Paz'),
    ('cédula', 'V-23901456', '2026-10-25 08:00:00', '2026-10-25 09:30:00', 'abandonado', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('cédula', 'V-18765432', '2026-10-11 14:20:00', '2026-10-11 17:04:00', 'completado', 'Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas'),
    ('cédula', 'V-22345671', '2026-10-06 08:50:00', '2026-10-06 12:28:00', 'completado', 'Monagas', 'Maturín', 'Maturín en un día'),
    ('cédula', 'V-19876543', '2026-09-16 09:00:00', '2026-09-16 12:07:00', 'completado', 'Miranda', 'Sucre', 'Petare a pie'),
    ('cédula', 'V-17654321', '2026-09-29 10:00:00', '2026-09-29 11:32:00', 'completado', 'Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas'),
    ('pasaporte', 'PAB345678', '2026-11-26 07:30:00', '2026-11-26 09:20:00', 'completado', 'Nueva Esparta', 'Gómez', 'Santa Ana del Norte en bicicleta'),
    ('cédula', 'V-20456789', '2026-12-03 08:00:00', NULL, 'en curso', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('cédula', 'V-15432109', '2026-12-03 08:00:00', NULL, 'en curso', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico'),
    ('pasaporte', 'YA7654321', '2026-12-03 16:20:00', NULL, 'en curso', 'Zulia', 'Maracaibo', 'Maracaibo Histórico y Lacustre'),
    ('cédula', 'V-12543876', '2026-12-03 08:50:00', NULL, 'en curso', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad');
INSERT INTO visita (TipoDocumento, NumeroDocumento, FechaHora, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito) VALUES
    ('cédula', 'V-22345671', '2026-09-06 07:10:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-22345671', '2026-09-06 08:36:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('pasaporte', 'P12345678', '2026-09-07 08:20:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('pasaporte', 'AV1234567', '2026-09-07 15:00:00', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('cédula', 'V-26789012', '2026-09-08 08:30:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'V-26789012', '2026-09-08 09:05:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('cédula', 'V-26789012', '2026-09-08 09:35:00', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    ('cédula', 'V-26789012', '2026-09-08 10:25:00', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('cédula', 'E-82345671', '2026-09-09 08:20:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'E-82345671', '2026-09-09 09:05:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'E-82345671', '2026-09-09 09:35:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    ('cédula', 'E-82345671', '2026-09-09 10:54:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('pasaporte', 'PAB345678', '2026-09-09 11:30:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-30123456', '2026-09-09 14:15:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'E-84123456', '2026-09-10 07:20:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'E-84123456', '2026-09-10 08:46:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'E-84123456', '2026-09-10 09:45:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-17654321', '2026-09-11 09:15:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-25678123', '2026-09-11 11:15:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('cédula', 'V-14987321', '2026-09-12 09:00:00', 'Lara', 'Iribarren', 'Catedral', 'Catedral Metropolitana de Barquisimeto'),
    ('cédula', 'V-14987321', '2026-09-12 09:49:00', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto'),
    ('cédula', 'V-14987321', '2026-09-12 10:23:00', 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de Santa Rosa de Lima'),
    ('cédula', 'E-84123456', '2026-09-14 08:50:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'E-84123456', '2026-09-14 09:25:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('cédula', 'E-84123456', '2026-09-14 09:55:00', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    ('cédula', 'V-20987612', '2026-09-15 09:10:00', 'Lara', 'Iribarren', 'Catedral', 'Catedral Metropolitana de Barquisimeto'),
    ('pasaporte', 'C01X23456', '2026-09-15 09:30:00', 'Monagas', 'Libertador', 'Temblador', 'Plaza Bolívar de Temblador'),
    ('cédula', 'V-20987612', '2026-09-15 09:59:00', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto'),
    ('cédula', 'V-20987612', '2026-09-15 10:33:00', 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de Santa Rosa de Lima'),
    ('cédula', 'V-22345671', '2026-09-15 11:00:00', 'Falcón', 'Colina', 'La Vela de Coro', 'Monumento a la Bandera de La Vela'),
    ('cédula', 'V-18345670', '2026-09-16 09:00:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Plaza Bolívar de Ciudad Bolívar'),
    ('pasaporte', 'YA7654321', '2026-09-16 09:00:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    ('cédula', 'V-19876543', '2026-09-16 09:00:00', 'Miranda', 'Sucre', 'Petare', 'Plaza Sucre de Petare'),
    ('cédula', 'V-18345670', '2026-09-16 09:45:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Catedral de Santo Tomás de Ciudad Bolívar'),
    ('pasaporte', 'YA7654321', '2026-09-16 10:05:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja'),
    ('cédula', 'V-18765432', '2026-09-16 10:30:00', 'Monagas', 'Caripe', 'Caripe', 'Cueva del Guácharo'),
    ('pasaporte', 'YA7654321', '2026-09-16 11:11:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso'),
    ('pasaporte', 'BX9876543', '2026-09-16 15:15:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    ('cédula', 'V-29012345', '2026-09-17 08:00:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-29012345', '2026-09-17 08:45:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-29012345', '2026-09-17 09:15:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    ('cédula', 'V-21098765', '2026-09-17 10:00:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-29012345', '2026-09-17 10:34:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-29012345', '2026-09-17 14:15:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-16234098', '2026-09-19 08:00:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-12543876', '2026-09-19 08:00:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('cédula', 'V-16234098', '2026-09-19 08:45:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-12543876', '2026-09-19 08:50:00', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('cédula', 'V-16234098', '2026-09-19 09:15:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    ('cédula', 'V-12543876', '2026-09-19 09:41:00', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    ('cédula', 'V-16234098', '2026-09-19 10:34:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-12543876', '2026-09-19 11:02:00', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    ('pasaporte', 'AV1234567', '2026-09-22 14:15:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Plaza Bolívar de Ciudad Bolívar'),
    ('pasaporte', 'BX9876543', '2026-09-22 15:00:00', 'Monagas', 'Libertador', 'Temblador', 'Plaza Bolívar de Temblador'),
    ('cédula', 'V-14987321', '2026-09-23 10:15:00', 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Plaza Bolívar de Santa Ana'),
    ('pasaporte', 'C01X23456', '2026-09-24 09:00:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    ('pasaporte', 'C01X23456', '2026-09-24 10:05:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja'),
    ('cédula', 'V-27123456', '2026-09-24 15:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-27123456', '2026-09-24 16:00:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-27123456', '2026-09-24 17:32:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('pasaporte', 'BX9876543', '2026-09-25 08:10:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('pasaporte', 'BX9876543', '2026-09-25 09:00:00', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('pasaporte', 'BX9876543', '2026-09-25 09:51:00', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    ('pasaporte', 'BX9876543', '2026-09-25 11:12:00', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    ('cédula', 'V-30123456', '2026-09-25 15:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-30123456', '2026-09-25 16:00:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-30123456', '2026-09-25 17:32:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('cédula', 'V-20456789', '2026-09-26 07:10:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-20456789', '2026-09-26 08:36:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'V-16234098', '2026-09-26 09:20:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    ('cédula', 'V-20456789', '2026-09-26 09:35:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-16234098', '2026-09-26 10:25:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja'),
    ('cédula', 'V-16234098', '2026-09-26 11:31:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso'),
    ('cédula', 'V-29012345', '2026-09-26 14:15:00', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('cédula', 'V-20987612', '2026-09-27 10:05:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-20987612', '2026-09-27 11:05:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'E-82345671', '2026-09-27 15:20:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'E-82345671', '2026-09-27 16:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'E-82345671', '2026-09-27 17:42:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('cédula', 'V-17654321', '2026-09-29 10:00:00', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    ('cédula', 'V-17654321', '2026-09-29 10:52:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('pasaporte', 'P12345678', '2026-09-30 11:15:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso'),
    ('cédula', 'V-26543210', '2026-09-30 14:00:00', 'Falcón', 'Colina', 'La Vela de Coro', 'Monumento a la Bandera de La Vela'),
    ('cédula', 'V-16234098', '2026-10-01 08:10:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-26543210', '2026-10-01 08:10:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-16234098', '2026-10-01 09:00:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('cédula', 'V-26543210', '2026-10-01 09:00:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('cédula', 'V-16234098', '2026-10-01 09:45:00', 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    ('cédula', 'V-26543210', '2026-10-01 09:45:00', 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    ('cédula', 'V-15432109', '2026-10-02 08:00:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-15432109', '2026-10-02 08:50:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('cédula', 'V-15432109', '2026-10-02 09:35:00', 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    ('cédula', 'V-12543876', '2026-10-02 10:15:00', 'Aragua', 'Sucre', 'Cagua', 'Plaza Sucre de Cagua'),
    ('pasaporte', 'G23456789', '2026-10-03 08:05:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('pasaporte', 'G23456789', '2026-10-03 08:55:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('pasaporte', 'G23456789', '2026-10-03 09:40:00', 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    ('cédula', 'V-22345671', '2026-10-06 08:50:00', 'Monagas', 'Maturín', 'San Simón', 'Plaza Bolívar de Maturín'),
    ('pasaporte', 'PAB345678', '2026-10-06 09:10:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Plaza Bolívar de Ciudad Bolívar'),
    ('cédula', 'V-22345671', '2026-10-06 09:48:00', 'Monagas', 'Maturín', 'San Simón', 'Catedral Nuestra Señora del Carmen de Maturín'),
    ('pasaporte', 'PAB345678', '2026-10-06 09:55:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Catedral de Santo Tomás de Ciudad Bolívar'),
    ('pasaporte', 'PAB345678', '2026-10-06 11:00:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Casa del Congreso de Angostura'),
    ('cédula', 'V-22345671', '2026-10-06 11:13:00', 'Monagas', 'Maturín', 'Alto de los Godos', 'Plaza Cacique Guanaguaney'),
    ('pasaporte', 'PAB345678', '2026-10-06 11:50:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Paseo Orinoco de Ciudad Bolívar'),
    ('cédula', 'V-15432109', '2026-10-07 08:50:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'V-15432109', '2026-10-07 09:25:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('cédula', 'V-15432109', '2026-10-07 09:55:00', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    ('cédula', 'V-15432109', '2026-10-07 10:45:00', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('cédula', 'V-16234098', '2026-10-07 15:15:00', 'Lara', 'Morán', 'Bolívar', 'Plaza Bolívar de El Tocuyo'),
    ('pasaporte', 'YA7654321', '2026-10-08 10:05:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('pasaporte', 'BX9876543', '2026-10-08 10:05:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('pasaporte', 'YA7654321', '2026-10-08 11:05:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('pasaporte', 'BX9876543', '2026-10-08 11:05:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'V-14987321', '2026-10-09 10:00:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-14987321', '2026-10-09 11:00:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'V-19876543', '2026-10-10 07:05:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('pasaporte', 'PAB345678', '2026-10-10 15:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-18765432', '2026-10-11 14:20:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-18765432', '2026-10-11 15:27:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'V-18765432', '2026-10-11 16:14:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('pasaporte', 'YA7654321', '2026-10-12 07:10:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-29012345', '2026-10-12 08:20:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('pasaporte', 'YA7654321', '2026-10-12 08:36:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('pasaporte', 'YA7654321', '2026-10-12 09:35:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-12543876', '2026-10-13 14:30:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    ('cédula', 'V-23456098', '2026-10-14 08:20:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-23456098', '2026-10-14 09:05:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-17654321', '2026-10-15 08:05:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('pasaporte', 'FT2345678', '2026-10-15 08:10:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-17654321', '2026-10-15 08:50:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('pasaporte', 'FT2345678', '2026-10-15 08:55:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-17654321', '2026-10-15 09:20:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    ('cédula', 'V-17654321', '2026-10-15 10:39:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-11098234', '2026-10-16 15:15:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-18765432', '2026-10-16 16:05:00', 'Zulia', 'Maracaibo', 'Bolívar', 'Plaza Bolívar de Maracaibo'),
    ('cédula', 'V-18765432', '2026-10-16 16:57:00', 'Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá'),
    ('cédula', 'V-25678123', '2026-10-17 10:20:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-25678123', '2026-10-17 11:20:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'V-21098765', '2026-10-18 07:05:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-21098765', '2026-10-18 08:31:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'V-22678901', '2026-10-18 09:20:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Plaza Bolívar de Ciudad Bolívar'),
    ('cédula', 'V-21098765', '2026-10-18 09:30:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-22678901', '2026-10-18 10:05:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Catedral de Santo Tomás de Ciudad Bolívar'),
    ('pasaporte', 'AV1234567', '2026-10-19 08:35:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'V-15432109', '2026-10-19 09:05:00', 'Lara', 'Iribarren', 'Catedral', 'Catedral Metropolitana de Barquisimeto'),
    ('pasaporte', 'AV1234567', '2026-10-19 09:10:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('pasaporte', 'AV1234567', '2026-10-19 09:40:00', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    ('pasaporte', 'AV1234567', '2026-10-19 10:30:00', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('cédula', 'V-11098234', '2026-10-19 11:30:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('cédula', 'V-19876543', '2026-10-22 08:30:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'V-19876543', '2026-10-22 09:05:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('cédula', 'V-19876543', '2026-10-22 09:35:00', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    ('cédula', 'V-19876543', '2026-10-22 10:25:00', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('cédula', 'V-13210987', '2026-10-23 07:05:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-13210987', '2026-10-23 08:31:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'V-13210987', '2026-10-23 09:30:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('pasaporte', '548765432', '2026-10-23 15:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('pasaporte', '548765432', '2026-10-23 16:00:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('pasaporte', 'AAE123456', '2026-10-24 07:10:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-20456789', '2026-10-24 08:10:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('cédula', 'E-82345671', '2026-10-24 08:20:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('pasaporte', 'AAE123456', '2026-10-24 08:36:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'V-20456789', '2026-10-24 09:00:00', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('cédula', 'E-82345671', '2026-10-24 09:10:00', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('pasaporte', 'AAE123456', '2026-10-24 09:35:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'E-82345671', '2026-10-24 10:01:00', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    ('cédula', 'E-82345671', '2026-10-24 11:22:00', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    ('cédula', 'V-20987612', '2026-10-24 14:30:00', 'Zulia', 'Maracaibo', 'Santa Lucía', 'Iglesia de Santa Lucía'),
    ('cédula', 'V-23901456', '2026-10-25 08:00:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-23901456', '2026-10-25 08:45:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('pasaporte', 'C01X23456', '2026-10-25 10:20:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('pasaporte', 'C01X23456', '2026-10-25 11:20:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'V-27890345', '2026-10-25 15:20:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-27890345', '2026-10-25 16:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-27890345', '2026-10-25 17:42:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('pasaporte', '567812345', '2026-10-27 11:00:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-18345670', '2026-10-27 11:30:00', 'Trujillo', 'Sucre', 'Sabana de Mendoza', 'Plaza Bolívar de Sabana de Mendoza'),
    ('pasaporte', '19AB45678', '2026-10-28 08:10:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('pasaporte', '19AB45678', '2026-10-28 09:00:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('pasaporte', '19AB45678', '2026-10-28 09:45:00', 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    ('cédula', 'V-20987612', '2026-10-28 11:30:00', 'Carabobo', 'Libertador', 'Independencia', 'Campo de Carabobo'),
    ('cédula', 'V-21098765', '2026-10-29 08:10:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-21098765', '2026-10-29 08:55:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-14987321', '2026-10-30 09:15:00', 'Mérida', 'Rangel', 'Mucuchíes', 'Plaza Bolívar de Mucuchíes'),
    ('cédula', 'V-24567890', '2026-10-30 15:20:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-13210987', '2026-10-30 15:20:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-24567890', '2026-10-30 16:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-13210987', '2026-10-30 16:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-24567890', '2026-10-30 17:42:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('cédula', 'V-13210987', '2026-10-30 17:42:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('cédula', 'V-13210987', '2026-10-31 08:05:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('cédula', 'V-13210987', '2026-10-31 08:55:00', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('pasaporte', '548765432', '2026-10-31 09:10:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Plaza Bolívar de Ciudad Bolívar'),
    ('cédula', 'V-14987321', '2026-10-31 09:20:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    ('cédula', 'V-13210987', '2026-10-31 09:46:00', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    ('pasaporte', '548765432', '2026-10-31 09:55:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Catedral de Santo Tomás de Ciudad Bolívar'),
    ('cédula', 'V-14987321', '2026-10-31 10:25:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja'),
    ('pasaporte', '548765432', '2026-10-31 11:00:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Casa del Congreso de Angostura'),
    ('cédula', 'V-13210987', '2026-10-31 11:07:00', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    ('pasaporte', 'FT2345678', '2026-10-31 11:30:00', 'Lara', 'Jiménez', 'Juan Bautista Rodríguez', 'Plaza Bolívar de Quíbor'),
    ('cédula', 'V-14987321', '2026-10-31 11:31:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso'),
    ('pasaporte', '548765432', '2026-10-31 11:50:00', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Paseo Orinoco de Ciudad Bolívar'),
    ('cédula', 'V-21098765', '2026-10-31 15:10:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    ('cédula', 'V-21098765', '2026-10-31 16:00:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-21098765', '2026-10-31 17:32:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    ('cédula', 'V-18345670', '2026-11-01 10:10:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-11098234', '2026-11-01 10:20:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-18345670', '2026-11-01 11:10:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'V-11098234', '2026-11-01 11:20:00', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    ('cédula', 'V-23456098', '2026-11-02 08:00:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('pasaporte', 'P12345678', '2026-11-03 10:30:00', 'Carabobo', 'Puerto Cabello', 'Patanemo', 'Bahía de Patanemo'),
    ('pasaporte', '548765432', '2026-11-03 14:15:00', 'Monagas', 'Caripe', 'Caripe', 'Cueva del Guácharo'),
    ('cédula', 'V-26789012', '2026-11-05 08:05:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('pasaporte', '567812345', '2026-11-05 08:05:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('cédula', 'V-26789012', '2026-11-05 08:55:00', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('pasaporte', '567812345', '2026-11-05 08:55:00', 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    ('cédula', 'V-26789012', '2026-11-05 09:46:00', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    ('pasaporte', '567812345', '2026-11-05 09:46:00', 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    ('cédula', 'V-26789012', '2026-11-05 11:07:00', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    ('pasaporte', '567812345', '2026-11-05 11:07:00', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    ('pasaporte', '548765432', '2026-11-05 15:00:00', 'Zulia', 'Maracaibo', 'Santa Lucía', 'Iglesia de Santa Lucía'),
    ('pasaporte', '567812345', '2026-11-06 09:20:00', 'Lara', 'Iribarren', 'Catedral', 'Catedral Metropolitana de Barquisimeto'),
    ('pasaporte', '567812345', '2026-11-06 10:09:00', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto'),
    ('pasaporte', '567812345', '2026-11-06 10:43:00', 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de Santa Rosa de Lima'),
    ('cédula', 'V-18765432', '2026-11-06 11:15:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    ('cédula', 'V-18345670', '2026-11-07 07:00:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-18345670', '2026-11-07 08:26:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'V-18345670', '2026-11-07 09:25:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-11098234', '2026-11-08 07:10:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-27890345', '2026-11-08 08:05:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-11098234', '2026-11-08 08:36:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('pasaporte', 'P12345678', '2026-11-08 08:50:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'V-27890345', '2026-11-08 08:55:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('pasaporte', 'P12345678', '2026-11-08 09:25:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('cédula', 'V-11098234', '2026-11-08 09:35:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('pasaporte', 'AAE123456', '2026-11-10 10:10:00', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    ('cédula', 'V-17654321', '2026-11-10 14:30:00', 'Lara', 'Jiménez', 'Juan Bautista Rodríguez', 'Plaza Bolívar de Quíbor'),
    ('pasaporte', 'AAE123456', '2026-11-14 11:15:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-23456098', '2026-11-15 08:30:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'V-23456098', '2026-11-15 09:05:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('pasaporte', '567812345', '2026-11-16 16:10:00', 'Zulia', 'Maracaibo', 'Bolívar', 'Plaza Bolívar de Maracaibo'),
    ('pasaporte', 'C01X23456', '2026-11-17 14:00:00', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    ('pasaporte', 'P12345678', '2026-11-19 07:05:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('pasaporte', 'P12345678', '2026-11-19 08:31:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('pasaporte', '19AB45678', '2026-11-19 09:00:00', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto'),
    ('pasaporte', 'P12345678', '2026-11-19 09:30:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-25678123', '2026-11-20 08:20:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-25678123', '2026-11-20 09:10:00', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    ('cédula', 'V-19876543', '2026-11-20 09:30:00', 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    ('cédula', 'V-25678123', '2026-11-20 09:55:00', 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    ('cédula', 'V-26789012', '2026-11-20 10:15:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'V-28901234', '2026-11-21 07:05:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('cédula', 'V-28901234', '2026-11-21 08:31:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('cédula', 'V-28901234', '2026-11-21 09:30:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('pasaporte', 'PAB345678', '2026-11-21 10:30:00', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso'),
    ('cédula', 'V-27123456', '2026-11-22 15:30:00', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    ('cédula', 'V-27890345', '2026-11-23 08:50:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('cédula', 'V-27890345', '2026-11-23 09:25:00', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    ('cédula', 'V-27890345', '2026-11-23 09:55:00', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    ('cédula', 'V-27890345', '2026-11-23 10:45:00', 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    ('pasaporte', 'BX9876543', '2026-11-24 07:20:00', 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    ('pasaporte', 'BX9876543', '2026-11-24 08:46:00', 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    ('pasaporte', 'BX9876543', '2026-11-24 09:45:00', 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    ('cédula', 'V-26543210', '2026-11-24 11:30:00', 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Iglesia de Santa Ana del Norte'),
    ('pasaporte', 'PAB345678', '2026-11-26 07:30:00', 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Plaza Bolívar de Santa Ana'),
    ('pasaporte', 'PAB345678', '2026-11-26 08:20:00', 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Iglesia de Santa Ana del Norte'),
    ('cédula', 'V-22345671', '2026-11-29 10:00:00', 'Bolívar', 'Piar', 'Upata', 'Plaza Bolívar de Upata'),
    ('cédula', 'V-20456789', '2026-12-03 08:00:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-15432109', '2026-12-03 08:00:00', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    ('cédula', 'V-12543876', '2026-12-03 08:50:00', 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    ('pasaporte', 'YA7654321', '2026-12-03 16:20:00', 'Zulia', 'Maracaibo', 'Bolívar', 'Plaza Bolívar de Maracaibo');
INSERT INTO evaluacion (Calificacion, IndiceSeguridad, FechaEmision, Opinion, TipoDocumento, NumeroDocumento, EstadoRuta, MunicipioRuta, NombreRuta, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito) VALUES
    (5, 5, '2026-09-06', 'El personal fue muy amable.', 'cédula', 'V-22345671', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    (4, 4, '2026-09-07', 'Impresionante, vale cada minuto.', 'pasaporte', 'P12345678', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    (4, 3, '2026-09-08', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-26789012', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', NULL, NULL, NULL, NULL),
    (4, 4, '2026-09-08', 'Hermoso lugar para fotos, mejor temprano.', 'cédula', 'V-26789012', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    (3, 3, '2026-09-10', 'Algunas salas estaban cerradas.', 'cédula', 'V-26789012', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    (3, 4, '2026-09-11', 'Buena ruta, pero algunos tramos estaban en reparación.', 'cédula', 'E-84123456', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (4, 4, '2026-09-12', 'Impresionante, vale cada minuto.', 'cédula', 'V-14987321', NULL, NULL, NULL, 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto'),
    (5, 4, '2026-09-12', 'El personal fue muy amable.', 'cédula', 'E-84123456', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    (4, 4, '2026-09-13', 'Impresionante, vale cada minuto.', 'cédula', 'V-25678123', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    (4, 5, '2026-09-15', 'La recomiendo, se puede hacer en familia y las señales son claras.', 'cédula', 'V-14987321', 'Lara', 'Iribarren', 'Barquisimeto, capital musical', NULL, NULL, NULL, NULL),
    (5, 5, '2026-09-15', 'Hermoso lugar para fotos, mejor temprano.', 'cédula', 'V-22345671', NULL, NULL, NULL, 'Falcón', 'Colina', 'La Vela de Coro', 'Monumento a la Bandera de La Vela'),
    (4, 4, '2026-09-15', 'Muy bien conservado y con buena información.', 'pasaporte', 'C01X23456', NULL, NULL, NULL, 'Monagas', 'Libertador', 'Temblador', 'Plaza Bolívar de Temblador'),
    (4, 4, '2026-09-16', 'Una joya del patrimonio venezolano.', 'cédula', 'E-84123456', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    (5, 5, '2026-09-16', 'Muy bien conservado y con buena información.', 'cédula', 'V-19876543', NULL, NULL, NULL, 'Miranda', 'Sucre', 'Petare', 'Plaza Sucre de Petare'),
    (4, 4, '2026-09-16', 'Una joya del patrimonio venezolano.', 'cédula', 'V-18765432', NULL, NULL, NULL, 'Monagas', 'Caripe', 'Caripe', 'Cueva del Guácharo'),
    (4, 3, '2026-09-17', 'Me encantó el orden de las etapas, termina en el mejor punto.', 'cédula', 'V-20987612', 'Lara', 'Iribarren', 'Barquisimeto, capital musical', NULL, NULL, NULL, NULL),
    (3, 2, '2026-09-17', 'Buena ruta, pero algunos tramos estaban en reparación.', 'cédula', 'V-19876543', 'Miranda', 'Sucre', 'Petare a pie', NULL, NULL, NULL, NULL),
    (4, 4, '2026-09-17', 'Hermoso lugar para fotos, mejor temprano.', 'cédula', 'V-20987612', NULL, NULL, NULL, 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de Santa Rosa de Lima'),
    (4, 4, '2026-09-18', 'Impresionante, vale cada minuto.', 'pasaporte', 'YA7654321', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja'),
    (4, 5, '2026-09-19', 'Excelente para conocer la historia; el guía explicó cada parada con calma.', 'cédula', 'V-29012345', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', NULL, NULL, NULL, NULL),
    (4, 4, '2026-09-19', 'Impresionante, vale cada minuto.', 'cédula', 'V-29012345', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    (4, 4, '2026-09-20', 'Una joya del patrimonio venezolano.', 'cédula', 'V-12543876', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    (4, 4, '2026-09-20', 'El personal fue muy amable.', 'cédula', 'V-12543876', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    (3, 4, '2026-09-21', 'Faltan baños públicos en el trayecto.', 'cédula', 'V-12543876', 'Mérida', 'Libertador', 'Mérida de los Caballeros', NULL, NULL, NULL, NULL),
    (5, 5, '2026-09-21', 'El personal fue muy amable.', 'cédula', 'V-16234098', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'),
    (3, 3, '2026-09-21', 'Algunas salas estaban cerradas.', 'cédula', 'V-16234098', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    (4, 3, '2026-09-23', 'Muy bien conservado y con buena información.', 'cédula', 'V-14987321', NULL, NULL, NULL, 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Plaza Bolívar de Santa Ana'),
    (5, 5, '2026-09-24', 'El personal fue muy amable.', 'pasaporte', 'BX9876543', NULL, NULL, NULL, 'Monagas', 'Libertador', 'Temblador', 'Plaza Bolívar de Temblador'),
    (5, 5, '2026-09-25', 'Ruta muy bien organizada, los tiempos entre etapas son realistas.', 'pasaporte', 'BX9876543', 'Mérida', 'Libertador', 'Mérida de los Caballeros', NULL, NULL, NULL, NULL),
    (5, 5, '2026-09-25', 'Hermoso lugar para fotos, mejor temprano.', 'pasaporte', 'C01X23456', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    (3, 3, '2026-09-25', 'Algunas salas estaban cerradas.', 'pasaporte', 'C01X23456', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Ciencias - planta baja'),
    (4, 4, '2026-09-25', 'El personal fue muy amable.', 'pasaporte', 'BX9876543', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    (4, 3, '2026-09-25', 'Hermoso lugar para fotos, mejor temprano.', 'cédula', 'V-30123456', NULL, NULL, NULL, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    (5, 5, '2026-09-27', 'Ruta muy bien organizada, los tiempos entre etapas son realistas.', 'cédula', 'V-16234098', 'Distrito Capital', 'Libertador', 'Caracas de Museos', NULL, NULL, NULL, NULL),
    (5, 5, '2026-09-27', 'La recomiendo, se puede hacer en familia y las señales son claras.', 'cédula', 'V-27123456', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', NULL, NULL, NULL, NULL),
    (5, 5, '2026-09-27', 'Se siente segura en el horario recomendado; volvería.', 'cédula', 'E-82345671', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', NULL, NULL, NULL, NULL),
    (3, 3, '2026-09-27', 'Bonita, pero el traslado entre etapas tomó más de lo indicado.', 'cédula', 'V-30123456', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', NULL, NULL, NULL, NULL),
    (3, 3, '2026-09-27', 'Bonito, pero había mucha gente.', 'cédula', 'V-16234098', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno'),
    (4, 4, '2026-09-27', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-20987612', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    (4, 3, '2026-09-27', 'Impresionante, vale cada minuto.', 'cédula', 'V-20987612', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    (5, 4, '2026-09-28', 'El personal fue muy amable.', 'cédula', 'V-20456789', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    (3, 2, '2026-09-28', 'Algunas salas estaban cerradas.', 'cédula', 'V-29012345', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Casa del Sol - fachada histórica'),
    (5, 4, '2026-09-29', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-20987612', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (5, 5, '2026-09-29', 'El personal fue muy amable.', 'cédula', 'V-17654321', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    (4, 4, '2026-09-30', 'Excelente para conocer la historia; el guía explicó cada parada con calma.', 'cédula', 'V-17654321', 'Mérida', 'Libertador', 'Plazas de Mérida en silla de ruedas', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-01', 'La recomiendo, se puede hacer en familia y las señales son claras.', 'cédula', 'V-16234098', 'Trujillo', 'Trujillo', 'Trujillo de la Paz', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-01', 'El personal fue muy amable.', 'cédula', 'V-26543210', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    (5, 5, '2026-10-01', 'Muy bien conservado y con buena información.', 'cédula', 'V-26543210', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    (4, 4, '2026-10-01', 'Impresionante, vale cada minuto.', 'pasaporte', 'P12345678', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso'),
    (5, 4, '2026-10-02', 'Me encantó el orden de las etapas, termina en el mejor punto.', 'cédula', 'V-15432109', 'Trujillo', 'Trujillo', 'Trujillo de la Paz', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-02', 'Impresionante, vale cada minuto.', 'cédula', 'V-16234098', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    (5, 5, '2026-10-03', 'Impresionante, vale cada minuto.', 'cédula', 'V-15432109', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    (4, 3, '2026-10-04', 'El personal fue muy amable.', 'cédula', 'V-15432109', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    (3, 3, '2026-10-06', 'Bonita, pero el traslado entre etapas tomó más de lo indicado.', 'pasaporte', 'G23456789', 'Trujillo', 'Trujillo', 'Trujillo de la Paz', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-07', 'Una joya del patrimonio venezolano.', 'pasaporte', 'PAB345678', NULL, NULL, NULL, 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Plaza Bolívar de Ciudad Bolívar'),
    (5, 4, '2026-10-08', 'Muy completa. Llevar agua y protector solar.', 'pasaporte', 'YA7654321', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (4, 3, '2026-10-09', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-15432109', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-09', 'Excelente para conocer la historia; el guía explicó cada parada con calma.', 'pasaporte', 'PAB345678', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-09', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-22345671', 'Monagas', 'Maturín', 'Maturín en un día', NULL, NULL, NULL, NULL),
    (4, 4, '2026-10-09', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-15432109', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    (5, 5, '2026-10-10', 'Impresionante, vale cada minuto.', 'pasaporte', 'YA7654321', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    (4, 3, '2026-10-10', 'Se aprende muchísimo de nuestra historia.', 'pasaporte', 'YA7654321', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    (5, 5, '2026-10-11', 'Excelente para conocer la historia; el guía explicó cada parada con calma.', 'pasaporte', 'BX9876543', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (4, 3, '2026-10-11', 'Hermoso lugar para fotos, mejor temprano.', 'cédula', 'V-14987321', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    (4, 5, '2026-10-12', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-14987321', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (3, 3, '2026-10-12', 'Bonita, pero el traslado entre etapas tomó más de lo indicado.', 'cédula', 'V-18765432', 'Distrito Capital', 'Libertador', 'Mi tarde en el centro de Caracas', NULL, NULL, NULL, NULL),
    (3, 2, '2026-10-12', 'Algunas salas estaban cerradas.', 'cédula', 'V-19876543', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    (4, 3, '2026-10-12', 'Una joya del patrimonio venezolano.', 'pasaporte', 'YA7654321', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    (4, 5, '2026-10-13', 'Ruta muy bien organizada, los tiempos entre etapas son realistas.', 'pasaporte', 'YA7654321', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (4, 4, '2026-10-13', 'El personal fue muy amable.', 'cédula', 'V-18765432', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    (4, 4, '2026-10-15', 'Una joya del patrimonio venezolano.', 'cédula', 'V-17654321', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    (4, 3, '2026-10-15', 'Muy bien conservado y con buena información.', 'cédula', 'V-17654321', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador'),
    (5, 4, '2026-10-17', 'Ruta muy bien organizada, los tiempos entre etapas son realistas.', 'cédula', 'V-25678123', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-17', 'Impresionante, vale cada minuto.', 'pasaporte', 'FT2345678', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'),
    (4, 3, '2026-10-18', 'Me encantó el orden de las etapas, termina en el mejor punto.', 'cédula', 'V-21098765', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-18', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-17654321', 'Distrito Capital', 'Libertador', 'Ruta del Libertador en el Centro Histórico', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-18', 'El personal fue muy amable.', 'cédula', 'V-21098765', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    (5, 4, '2026-10-19', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-25678123', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    (5, 5, '2026-10-19', 'Hermoso lugar para fotos, mejor temprano.', 'pasaporte', 'AV1234567', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    (4, 3, '2026-10-19', 'Una joya del patrimonio venezolano.', 'pasaporte', 'AV1234567', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    (5, 5, '2026-10-20', 'Una joya del patrimonio venezolano.', 'pasaporte', 'AV1234567', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro'),
    (3, 4, '2026-10-21', 'Faltan baños públicos en el trayecto.', 'pasaporte', 'AV1234567', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', NULL, NULL, NULL, NULL),
    (5, 4, '2026-10-23', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-13210987', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (4, 3, '2026-10-23', 'Una joya del patrimonio venezolano.', 'cédula', 'V-13210987', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    (4, 3, '2026-10-23', 'Impresionante, vale cada minuto.', 'cédula', 'V-13210987', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    (4, 4, '2026-10-23', 'El personal fue muy amable.', 'pasaporte', '548765432', NULL, NULL, NULL, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    (4, 4, '2026-10-24', 'Me encantó el orden de las etapas, termina en el mejor punto.', 'pasaporte', 'AAE123456', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (5, 4, '2026-10-25', 'La recomiendo, se puede hacer en familia y las señales son claras.', 'cédula', 'E-82345671', 'Mérida', 'Libertador', 'Mérida de los Caballeros', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-25', 'El personal fue muy amable.', 'cédula', 'E-82345671', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    (4, 4, '2026-10-26', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-20456789', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    (5, 5, '2026-10-26', 'El personal fue muy amable.', 'cédula', 'V-20456789', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    (4, 4, '2026-10-26', 'El personal fue muy amable.', 'cédula', 'E-82345671', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    (3, 3, '2026-10-26', 'Falta señalización en la entrada.', 'pasaporte', 'C01X23456', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    (4, 4, '2026-10-26', 'El personal fue muy amable.', 'cédula', 'V-27890345', NULL, NULL, NULL, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    (5, 4, '2026-10-27', 'Una joya del patrimonio venezolano.', 'cédula', 'V-27890345', NULL, NULL, NULL, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar'),
    (5, 5, '2026-10-28', 'Muy completa. Llevar agua y protector solar.', 'pasaporte', 'C01X23456', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-28', 'Se aprende muchísimo de nuestra historia.', 'pasaporte', '19AB45678', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    (4, 4, '2026-10-28', 'Hermoso lugar para fotos, mejor temprano.', 'pasaporte', '19AB45678', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz'),
    (5, 5, '2026-10-28', 'Muy bien conservado y con buena información.', 'cédula', 'V-20987612', NULL, NULL, NULL, 'Carabobo', 'Libertador', 'Independencia', 'Campo de Carabobo'),
    (4, 3, '2026-10-29', 'La recomiendo, se puede hacer en familia y las señales son claras.', 'pasaporte', '19AB45678', 'Trujillo', 'Trujillo', 'Trujillo de la Paz', NULL, NULL, NULL, NULL),
    (3, 3, '2026-10-30', 'Faltan baños públicos en el trayecto.', 'cédula', 'V-13210987', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', NULL, NULL, NULL, NULL),
    (3, 3, '2026-10-30', 'Bonito, pero había mucha gente.', 'pasaporte', '19AB45678', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Casa de la Guerra a Muerte'),
    (5, 5, '2026-10-31', 'Me encantó el orden de las etapas, termina en el mejor punto.', 'cédula', 'V-24567890', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', NULL, NULL, NULL, NULL),
    (5, 5, '2026-10-31', 'Impresionante, vale cada minuto.', 'cédula', 'V-24567890', NULL, NULL, NULL, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Castillo de San Carlos Borromeo'),
    (3, 3, '2026-10-31', 'Algunas salas estaban cerradas.', 'cédula', 'V-24567890', NULL, NULL, NULL, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    (4, 4, '2026-10-31', 'Una joya del patrimonio venezolano.', 'cédula', 'V-13210987', NULL, NULL, NULL, 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Salinas de Pampatar'),
    (4, 4, '2026-10-31', 'Una joya del patrimonio venezolano.', 'cédula', 'V-13210987', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida'),
    (4, 4, '2026-10-31', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-13210987', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    (5, 4, '2026-10-31', 'Impresionante, vale cada minuto.', 'pasaporte', 'FT2345678', NULL, NULL, NULL, 'Lara', 'Jiménez', 'Juan Bautista Rodríguez', 'Plaza Bolívar de Quíbor'),
    (5, 4, '2026-11-01', 'Muy completa. Llevar agua y protector solar.', 'cédula', 'V-13210987', 'Mérida', 'Libertador', 'Mérida de los Caballeros', NULL, NULL, NULL, NULL),
    (3, 4, '2026-11-01', 'Interesante, aunque una etapa estaba cerrada y hubo que saltarla.', 'cédula', 'V-18345670', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (5, 4, '2026-11-01', 'Una joya del patrimonio venezolano.', 'cédula', 'V-18345670', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional'),
    (4, 4, '2026-11-01', 'Impresionante, vale cada minuto.', 'cédula', 'V-18345670', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    (5, 4, '2026-11-01', 'Muy bien conservado y con buena información.', 'cédula', 'V-11098234', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas'),
    (5, 4, '2026-11-02', 'Ruta muy bien organizada, los tiempos entre etapas son realistas.', 'cédula', 'V-14987321', 'Distrito Capital', 'Libertador', 'Caracas de Museos', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-02', 'La recomiendo, se puede hacer en familia y las señales son claras.', 'cédula', 'V-21098765', 'Nueva Esparta', 'Maneiro', 'Pampatar entre castillos y salinas', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-02', 'Se siente segura en el horario recomendado; volvería.', 'cédula', 'V-11098234', 'Distrito Capital', 'Libertador', 'Caracas en Metro: del Panteón a San José', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-02', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-13210987', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Catedral Basílica Menor de Mérida'),
    (4, 3, '2026-11-02', 'Una joya del patrimonio venezolano.', 'pasaporte', '548765432', NULL, NULL, NULL, 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Casa del Congreso de Angostura'),
    (4, 4, '2026-11-02', 'Hermoso lugar para fotos, mejor temprano.', 'pasaporte', '548765432', NULL, NULL, NULL, 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Paseo Orinoco de Ciudad Bolívar'),
    (2, 1, '2026-11-03', 'El transporte público pasó con mucho retraso.', 'pasaporte', '548765432', 'Bolívar', 'Angostura del Orinoco', 'Angostura del Orinoco', NULL, NULL, NULL, NULL),
    (4, 3, '2026-11-03', 'Muy bien conservado y con buena información.', 'pasaporte', '548765432', NULL, NULL, NULL, 'Monagas', 'Caripe', 'Caripe', 'Cueva del Guácharo'),
    (5, 5, '2026-11-04', 'Impresionante, vale cada minuto.', 'pasaporte', 'P12345678', NULL, NULL, NULL, 'Carabobo', 'Puerto Cabello', 'Patanemo', 'Bahía de Patanemo'),
    (2, 3, '2026-11-05', 'El transporte público pasó con mucho retraso.', 'cédula', 'V-26789012', 'Mérida', 'Libertador', 'Mérida de los Caballeros', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-05', 'Se aprende muchísimo de nuestra historia.', 'pasaporte', '567812345', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas'),
    (5, 5, '2026-11-05', 'Se aprende muchísimo de nuestra historia.', 'pasaporte', '548765432', NULL, NULL, NULL, 'Zulia', 'Maracaibo', 'Santa Lucía', 'Iglesia de Santa Lucía'),
    (5, 4, '2026-11-06', 'Una joya del patrimonio venezolano.', 'pasaporte', '567812345', NULL, NULL, NULL, 'Mérida', 'Libertador', 'Milla', 'Plaza de Milla'),
    (5, 5, '2026-11-07', 'Ruta muy bien organizada, los tiempos entre etapas son realistas.', 'pasaporte', '567812345', 'Mérida', 'Libertador', 'Mérida de los Caballeros', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-07', 'La recomiendo, se puede hacer en familia y las señales son claras.', 'pasaporte', '567812345', 'Lara', 'Iribarren', 'Barquisimeto, capital musical', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-07', 'Hermoso lugar para fotos, mejor temprano.', 'cédula', 'V-18345670', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    (3, 3, '2026-11-08', 'Falta señalización en la entrada.', 'cédula', 'V-11098234', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    (4, 3, '2026-11-09', 'Hermoso lugar para fotos, mejor temprano.', 'cédula', 'V-18345670', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    (5, 5, '2026-11-09', 'Se aprende muchísimo de nuestra historia.', 'pasaporte', 'P12345678', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Plaza Bolívar de Coro'),
    (4, 5, '2026-11-10', 'Me encantó el orden de las etapas, termina en el mejor punto.', 'cédula', 'V-11098234', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (5, 4, '2026-11-16', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-23456098', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    (5, 5, '2026-11-19', 'Se siente segura en el horario recomendado; volvería.', 'pasaporte', 'P12345678', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-20', 'Impresionante, vale cada minuto.', 'pasaporte', 'P12345678', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Madre María de San José', 'Plaza Bolívar de Maracay'),
    (4, 4, '2026-11-21', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-25678123', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    (3, 2, '2026-11-22', 'Buena ruta, pero algunos tramos estaban en reparación.', 'cédula', 'V-28901234', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (4, 4, '2026-11-22', 'Una joya del patrimonio venezolano.', 'cédula', 'V-19876543', NULL, NULL, NULL, 'Trujillo', 'Trujillo', 'Matriz', 'Plaza Bolívar de Trujillo'),
    (5, 5, '2026-11-22', 'Se aprende muchísimo de nuestra historia.', 'cédula', 'V-26789012', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    (5, 5, '2026-11-23', 'Se siente segura en el horario recomendado; volvería.', 'cédula', 'V-25678123', 'Trujillo', 'Trujillo', 'Trujillo de la Paz', NULL, NULL, NULL, NULL),
    (5, 5, '2026-11-25', 'Se siente segura en el horario recomendado; volvería.', 'pasaporte', 'BX9876543', 'Aragua', 'Girardot', 'De Maracay a la costa de Choroní', NULL, NULL, NULL, NULL),
    (5, 4, '2026-11-25', 'Hermoso lugar para fotos, mejor temprano.', 'pasaporte', 'BX9876543', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Plaza Bolívar de Choroní'),
    (3, 3, '2026-11-25', 'Falta señalización en la entrada.', 'cédula', 'V-27890345', NULL, NULL, NULL, 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro'),
    (5, 4, '2026-11-26', 'Ruta muy bien organizada, los tiempos entre etapas son realistas.', 'cédula', 'V-27890345', 'Falcón', 'Miranda', 'Coro Colonial, Patrimonio de la Humanidad', NULL, NULL, NULL, NULL),
    (4, 3, '2026-11-26', 'El personal fue muy amable.', 'pasaporte', 'BX9876543', NULL, NULL, NULL, 'Aragua', 'Girardot', 'Choroní', 'Playa Grande de Choroní'),
    (5, 5, '2026-11-28', 'Una joya del patrimonio venezolano.', 'pasaporte', 'PAB345678', NULL, NULL, NULL, 'Nueva Esparta', 'Gómez', 'Santa Ana', 'Iglesia de Santa Ana del Norte'),
    (5, 5, '2026-12-03', 'Impresionante, vale cada minuto.', 'cédula', 'V-20456789', NULL, NULL, NULL, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas');

-- ===========================================================================
-- MÓDULO C · Credenciales: canjeadas (dentro del horario, RR-C-09/10), vencidas,
-- canceladas y emitidas a futuro (seis para el martes 8/12, día de la defensa).
-- RR-C-02: el validador es un comercio o un guía.
-- ===========================================================================
INSERT INTO credencial (CodigoCredencial, FechaHoraProgramada, MontoAbonado, CantidadBeneficiarios, Estatus, FechaHoraCanje, TipoDocumento, NumeroDocumento, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoServicio, IdUsuarioValidador) VALUES
    ('CR-RV0000046', '2026-09-05 10:00:00', 32.0, 4, 'cancelado', NULL, 'cédula', 'E-84123456', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000039', '2026-09-07 09:30:00', 15.0, 3, 'vencido', NULL, 'cédula', 'V-11098234', 'Trujillo', 'Trujillo', 'Matriz', 'Catedral de Nuestra Señora de la Paz', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0800155' AND CodigoLicencia = 'LIC-TR-0064')),
    ('CR-RV0000018', '2026-09-07 15:00:00', 60.0, 2, 'canjeado', '2026-09-07 15:12:00', 'pasaporte', '19AB45678', NULL, NULL, NULL, NULL, 'SRV-017', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0300478' AND CodigoLicencia = 'LIC-AR-0154')),
    ('CR-RV0000010', '2026-09-08 11:40:00', 11.0, 1, 'canjeado', '2026-09-08 11:52:00', 'cédula', 'V-11098234', NULL, NULL, NULL, NULL, 'SRV-005', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40987654-1')),
    ('CR-RV0000021', '2026-09-10 10:00:00', 9.0, 2, 'canjeado', '2026-09-10 10:05:00', 'cédula', 'V-26543210', NULL, NULL, NULL, NULL, 'SRV-011', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40765432-6')),
    ('CR-RV0000020', '2026-09-11 12:00:00', 30.0, 1, 'canjeado', '2026-09-11 12:20:00', 'cédula', 'V-18765432', NULL, NULL, NULL, NULL, 'SRV-017', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0300478' AND CodigoLicencia = 'LIC-AR-0154')),
    ('CR-RV0000025', '2026-09-13 10:00:00', 32.0, 2, 'canjeado', '2026-09-13 10:12:00', 'cédula', 'V-25678123', NULL, NULL, NULL, NULL, 'SRV-018', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0400266' AND CodigoLicencia = 'LIC-ME-0310')),
    ('CR-RV0000016', '2026-09-15 12:00:00', 12.0, 1, 'canjeado', '2026-09-15 12:20:00', 'cédula', 'V-20456789', NULL, NULL, NULL, NULL, 'SRV-004', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42345678-3')),
    ('CR-RV0000037', '2026-09-16 09:30:00', 10.0, 1, 'vencido', NULL, 'cédula', 'V-23456098', 'Mérida', 'Libertador', 'Sagrario', 'Teleférico Mukumbarí - estación Barinitas', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0400266' AND CodigoLicencia = 'LIC-ME-0310')),
    ('CR-RV0000004', '2026-09-16 10:00:00', 22.0, 1, 'canjeado', '2026-09-16 10:05:00', 'pasaporte', 'AV1234567', NULL, NULL, NULL, NULL, 'SRV-015', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100587' AND CodigoLicencia = 'LIC-DC-0712')),
    ('CR-RV0000028', '2026-09-16 10:00:00', 76.0, 2, 'canjeado', '2026-09-16 10:05:00', 'cédula', 'V-12543876', NULL, NULL, NULL, NULL, 'SRV-007', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42109876-8')),
    ('CR-RV0000002', '2026-09-18 11:30:00', 5.0, 1, 'canjeado', '2026-09-18 11:50:00', 'pasaporte', 'BX9876543', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Catedral de Santo Tomás de Ciudad Bolívar', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0600207' AND CodigoLicencia = 'LIC-BO-0121')),
    ('CR-RV0000009', '2026-09-20 09:30:00', 8.0, 1, 'canjeado', '2026-09-20 09:42:00', 'pasaporte', 'FT2345678', 'Carabobo', 'Valencia', 'Catedral', 'Catedral de Valencia', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000015', '2026-09-21 12:00:00', 0.0, 1, 'canjeado', '2026-09-21 12:05:00', 'pasaporte', 'YA7654321', NULL, NULL, NULL, NULL, 'SRV-024', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0300478' AND CodigoLicencia = 'LIC-AR-0154')),
    ('CR-RV0000042', '2026-09-22 10:00:00', 6.0, 2, 'vencido', NULL, 'pasaporte', 'AV1234567', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000001', '2026-09-25 11:30:00', 20.0, 2, 'canjeado', '2026-09-25 11:50:00', 'cédula', 'V-28901234', 'Carabobo', 'Libertador', 'Independencia', 'Campo de Carabobo', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000036', '2026-09-26 15:00:00', 15.0, 1, 'vencido', NULL, 'cédula', 'V-20987612', NULL, NULL, NULL, NULL, 'SRV-016', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0200114' AND CodigoLicencia = 'LIC-ZU-0233')),
    ('CR-RV0000047', '2026-09-28 12:00:00', 40.0, 4, 'cancelado', NULL, 'pasaporte', 'AV1234567', NULL, NULL, NULL, NULL, 'SRV-012', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41654321-3')),
    ('CR-RV0000022', '2026-09-30 10:30:00', 10.0, 1, 'canjeado', '2026-09-30 10:35:00', 'cédula', 'V-26543210', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000005', '2026-10-02 10:00:00', 60.0, 3, 'canjeado', '2026-10-02 10:20:00', 'cédula', 'V-27890345', NULL, NULL, NULL, NULL, 'SRV-010', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42654321-9')),
    ('CR-RV0000043', '2026-10-04 10:00:00', 8.0, 1, 'cancelado', NULL, 'pasaporte', 'AAE123456', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0500123' AND CodigoLicencia = 'LIC-FA-0098')),
    ('CR-RV0000030', '2026-10-08 11:00:00', 24.0, 3, 'canjeado', '2026-10-08 11:00:00', 'cédula', 'V-14987321', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de Bellas Artes - sala del edificio moderno', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000012', '2026-10-10 09:00:00', 10.0, 2, 'canjeado', '2026-10-10 09:05:00', 'pasaporte', '567812345', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0500123' AND CodigoLicencia = 'LIC-FA-0098')),
    ('CR-RV0000029', '2026-10-11 09:00:00', 10.0, 1, 'canjeado', '2026-10-11 09:12:00', 'pasaporte', 'YA7654321', 'Distrito Capital', 'Libertador', 'San Agustín', 'Museo de los Niños - primer piso', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000045', '2026-10-12 10:00:00', 76.0, 2, 'cancelado', NULL, 'pasaporte', 'FT2345678', NULL, NULL, NULL, NULL, 'SRV-007', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42109876-8')),
    ('CR-RV0000033', '2026-10-13 09:30:00', 20.0, 4, 'canjeado', '2026-10-13 09:42:00', 'cédula', 'E-82345671', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000024', '2026-10-15 15:00:00', 19.5, 3, 'canjeado', '2026-10-15 15:00:00', 'cédula', 'V-22345671', NULL, NULL, NULL, NULL, 'SRV-001', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40123456-7')),
    ('CR-RV0000026', '2026-10-17 10:00:00', 10.0, 1, 'canjeado', '2026-10-17 10:00:00', 'cédula', 'E-82345671', 'Falcón', 'Colina', 'La Vela de Coro', 'Iglesia de Nuestra Señora del Carmen de La Vela', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000044', '2026-10-21 11:00:00', 5.0, 1, 'cancelado', NULL, 'cédula', 'V-15432109', 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de Santa Rosa de Lima', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0700342' AND CodigoLicencia = 'LIC-LA-0176')),
    ('CR-RV0000035', '2026-10-25 11:30:00', 12.0, 4, 'vencido', NULL, 'cédula', 'V-20456789', 'Monagas', 'Maturín', 'San Simón', 'Catedral Nuestra Señora del Carmen de Maturín', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000006', '2026-10-26 15:00:00', 15.0, 1, 'canjeado', '2026-10-26 15:20:00', 'pasaporte', 'G23456789', NULL, NULL, NULL, NULL, 'SRV-016', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0200114' AND CodigoLicencia = 'LIC-ZU-0233')),
    ('CR-RV0000032', '2026-10-27 09:30:00', 16.0, 2, 'canjeado', '2026-10-27 09:42:00', 'pasaporte', 'PAB345678', 'Monagas', 'Maturín', 'San Simón', 'Catedral Nuestra Señora del Carmen de Maturín', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000003', '2026-10-29 09:30:00', 32.0, 4, 'canjeado', '2026-10-29 09:35:00', 'pasaporte', 'G23456789', 'Carabobo', 'Libertador', 'Independencia', 'Campo de Carabobo', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000023', '2026-10-29 15:00:00', 20.0, 2, 'canjeado', '2026-10-29 15:20:00', 'pasaporte', 'AAE123456', NULL, NULL, NULL, NULL, 'SRV-012', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41654321-3')),
    ('CR-RV0000011', '2026-10-30 11:30:00', 16.0, 2, 'canjeado', '2026-10-30 11:30:00', 'pasaporte', 'FT2345678', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000014', '2026-11-02 09:30:00', 5.0, 1, 'canjeado', '2026-11-02 09:35:00', 'cédula', 'V-21098765', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000048', '2026-11-04 11:40:00', 10.0, 1, 'cancelado', NULL, 'cédula', 'V-20987612', NULL, NULL, NULL, NULL, 'SRV-012', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41654321-3')),
    ('CR-RV0000027', '2026-11-07 10:00:00', 5.0, 1, 'canjeado', '2026-11-07 10:12:00', 'cédula', 'V-25678123', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0700342' AND CodigoLicencia = 'LIC-LA-0176')),
    ('CR-RV0000013', '2026-11-10 10:00:00', 13.5, 3, 'canjeado', '2026-11-10 10:00:00', 'pasaporte', 'AV1234567', NULL, NULL, NULL, NULL, 'SRV-011', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40765432-6')),
    ('CR-RV0000017', '2026-11-11 11:00:00', 20.0, 2, 'canjeado', '2026-11-11 11:00:00', 'cédula', 'V-20456789', 'Trujillo', 'Boconó', 'Boconó', 'Santuario de San Alejo', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000041', '2026-11-17 09:30:00', 16.0, 2, 'vencido', NULL, 'cédula', 'E-84123456', 'Distrito Capital', 'Libertador', 'San José', 'Iglesia de San José de Caracas', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000031', '2026-11-18 11:40:00', 33.0, 3, 'canjeado', '2026-11-18 12:00:00', 'cédula', 'V-24567890', NULL, NULL, NULL, NULL, 'SRV-005', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40987654-1')),
    ('CR-RV0000008', '2026-11-20 15:00:00', 0.0, 1, 'canjeado', '2026-11-20 15:12:00', 'cédula', 'V-26789012', NULL, NULL, NULL, NULL, 'SRV-022', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0500123' AND CodigoLicencia = 'LIC-FA-0098')),
    ('CR-RV0000019', '2026-11-24 15:00:00', 6.5, 1, 'canjeado', '2026-11-24 15:00:00', 'cédula', 'V-19876543', NULL, NULL, NULL, NULL, 'SRV-001', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40123456-7')),
    ('CR-RV0000007', '2026-11-25 09:30:00', 10.0, 2, 'canjeado', '2026-11-25 09:35:00', 'pasaporte', 'AV1234567', 'Bolívar', 'Angostura del Orinoco', 'Catedral', 'Casa del Congreso de Angostura', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0600207' AND CodigoLicencia = 'LIC-BO-0121')),
    ('CR-RV0000034', '2026-11-25 10:00:00', 20.0, 4, 'canjeado', '2026-11-25 10:00:00', 'cédula', 'V-28901234', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000040', '2026-11-25 10:30:00', 10.0, 1, 'vencido', NULL, 'cédula', 'V-29012345', 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de Santa Rosa de Lima', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0700342' AND CodigoLicencia = 'LIC-LA-0176')),
    ('CR-RV0000038', '2026-11-29 12:00:00', 20.0, 4, 'vencido', NULL, 'cédula', 'V-16234098', NULL, NULL, NULL, NULL, 'SRV-006', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-41098765-4')),
    ('CR-RV0000059', '2026-12-04 10:00:00', 32.0, 4, 'emitido', NULL, 'cédula', 'V-13210987', 'Lara', 'Iribarren', 'Concepción', 'Museo de Barquisimeto', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0700342' AND CodigoLicencia = 'LIC-LA-0176')),
    ('CR-RV0000057', '2026-12-04 11:30:00', 20.0, 2, 'emitido', NULL, 'pasaporte', 'P12345678', 'Zulia', 'Maracaibo', 'Bolívar', 'Centro de Arte de Maracaibo Lía Bermúdez', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0200114' AND CodigoLicencia = 'LIC-ZU-0233')),
    ('CR-RV0000055', '2026-12-04 15:00:00', 0.0, 2, 'emitido', NULL, 'pasaporte', 'AV1234567', NULL, NULL, NULL, NULL, 'SRV-021', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000062', '2026-12-07 09:30:00', 16.0, 2, 'emitido', NULL, 'cédula', 'V-23901456', 'Falcón', 'Miranda', 'Santa Ana', 'Iglesia de San Francisco de Coro', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0500123' AND CodigoLicencia = 'LIC-FA-0098')),
    ('CR-RV0000050', '2026-12-08 09:00:00', 22.0, 1, 'emitido', NULL, 'cédula', 'V-18345670', NULL, NULL, NULL, NULL, 'SRV-015', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100587' AND CodigoLicencia = 'LIC-DC-0712')),
    ('CR-RV0000052', '2026-12-08 09:00:00', 16.0, 2, 'emitido', NULL, 'cédula', 'V-13210987', 'Carabobo', 'Libertador', 'Independencia', 'Campo de Carabobo', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000049', '2026-12-08 09:30:00', 8.0, 1, 'emitido', NULL, 'pasaporte', 'FT2345678', 'Zulia', 'Maracaibo', 'Santa Lucía', 'Iglesia de Santa Lucía', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0200114' AND CodigoLicencia = 'LIC-ZU-0233')),
    ('CR-RV0000051', '2026-12-08 09:30:00', 5.0, 1, 'emitido', NULL, 'cédula', 'V-11098234', 'Miranda', 'Guaicaipuro', 'Los Teques', 'Catedral de San Felipe Neri', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000053', '2026-12-08 12:00:00', 16.0, 1, 'emitido', NULL, 'cédula', 'V-16234098', NULL, NULL, NULL, NULL, 'SRV-018', (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0400266' AND CodigoLicencia = 'LIC-ME-0310')),
    ('CR-RV0000054', '2026-12-08 12:00:00', 50.0, 2, 'emitido', NULL, 'pasaporte', 'C01X23456', NULL, NULL, NULL, NULL, 'SRV-013', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-42543210-7')),
    ('CR-RV0000060', '2026-12-12 15:00:00', 9.0, 2, 'emitido', NULL, 'cédula', 'V-17654321', NULL, NULL, NULL, NULL, 'SRV-011', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40765432-6')),
    ('CR-RV0000058', '2026-12-14 15:00:00', 19.5, 3, 'emitido', NULL, 'cédula', 'V-29012345', NULL, NULL, NULL, NULL, 'SRV-001', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40123456-7')),
    ('CR-RV0000056', '2026-12-15 10:30:00', 15.0, 3, 'emitido', NULL, 'cédula', 'E-82345671', 'Falcón', 'Colina', 'La Vela de Coro', 'Iglesia de Nuestra Señora del Carmen de La Vela', NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0100231' AND CodigoLicencia = 'LIC-DC-0451')),
    ('CR-RV0000061', '2026-12-24 12:00:00', 6.5, 1, 'emitido', NULL, 'cédula', 'V-21098765', NULL, NULL, NULL, NULL, 'SRV-001', (SELECT IdUsuario FROM comercio WHERE RIFComercio = 'J-40123456-7'));

-- ===========================================================================
-- MÓDULO B · Incidencias, su gestión y prórrogas
-- Las de funcionarios nacen activas y gestionadas (triggers de Aaron); luego se ajusta la
-- hora real de validación. Las de visitantes y guías nacen preliminares; si un funcionario
-- las valida se registra GESTIONA y pasan a activas. Cerrar la gestión → resuelto.
-- ===========================================================================
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (1, '2026-12-01 07:40', '2026-12-10 18:00', 'Bote de aguas blancas en la calzada; paso peatonal reducido a un canal.', 'medio', NULL, NULL, NULL, NULL, 'VIA-DC-02', 2, (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = 'V-19456321'));
UPDATE gestiona SET FechaHoraValidacion = '2026-12-01 08:05' WHERE NumeroReporte = 1;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (2, '2026-11-28 06:15', '2026-12-15 17:00', 'Derrumbe en la carretera Maracay–Choroní a la altura de Rancho Grande; vía cerrada.', 'crítico', NULL, NULL, NULL, NULL, 'VIA-AR-01', 2, (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = 'V-11246813'));
UPDATE gestiona SET FechaHoraValidacion = '2026-11-28 06:40' WHERE NumeroReporte = 2;
INSERT INTO prorroga (NumeroReporte, NumeroProrroga, NuevaFechaResolucion, Justificacion) VALUES (2, 1, '2026-12-22 17:00', 'Las lluvias continuas retrasan la remoción del material.');
UPDATE incidencia SET FechaEstimadaResolucion = '2026-12-15 17:00' WHERE NumeroReporte = 2;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (3, '2026-11-20 09:00', '2027-01-31 17:00', 'Restauración de la fachada y del techo del teatro; acceso restringido.', 'medio', 'Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', NULL, NULL, (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = 'V-13456789'));
UPDATE gestiona SET FechaHoraValidacion = '2026-11-20 09:30' WHERE NumeroReporte = 3;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (4, '2026-10-02 08:00', '2026-12-20 17:00', 'Trabajos de conservación de la colección; salas cerradas al público.', 'bajo', 'Distrito Capital', 'Libertador', 'Catedral', 'Museo Bolivariano', NULL, NULL, (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = 'V-10234567'));
UPDATE gestiona SET FechaHoraValidacion = '2026-10-02 08:20' WHERE NumeroReporte = 4;
INSERT INTO prorroga (NumeroReporte, NumeroProrroga, NuevaFechaResolucion, Justificacion) VALUES (4, 1, '2027-01-20 17:00', 'Llegada tardía de los materiales de restauración.');
UPDATE incidencia SET FechaEstimadaResolucion = '2026-12-20 17:00' WHERE NumeroReporte = 4;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (5, '2026-11-05 10:30', '2026-12-31 17:00', 'Crecida del río Caroní; senderos del parque cerrados por seguridad.', 'crítico', 'Bolívar', 'Caroní', 'Cachamay', 'Parque Cachamay', NULL, NULL, (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = 'V-12765432'));
UPDATE gestiona SET FechaHoraValidacion = '2026-11-05 10:45' WHERE NumeroReporte = 5;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (6, '2026-10-12 19:20', '2026-10-14 12:00', 'Poste de alumbrado caído sobre la acera.', 'medio', NULL, NULL, NULL, NULL, 'VIA-FA-01', 1, (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = 'V-10234567'));
UPDATE gestiona SET FechaHoraValidacion = '2026-10-12 19:35' WHERE NumeroReporte = 6;
UPDATE gestiona SET FechaHoraCierre = '2026-10-13 15:00' WHERE NumeroReporte = 6;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (7, '2026-09-20 11:00', '2026-10-01 17:00', 'Filtración en el techo de la nave lateral de la catedral.', 'bajo', 'Falcón', 'Miranda', 'Santa Ana', 'Catedral de Santa Ana de Coro', NULL, NULL, (SELECT IdUsuario FROM funcionario WHERE CedulaFuncionario = 'V-15678234'));
UPDATE gestiona SET FechaHoraValidacion = '2026-09-20 11:15' WHERE NumeroReporte = 7;
INSERT INTO prorroga (NumeroReporte, NumeroProrroga, NuevaFechaResolucion, Justificacion) VALUES (7, 1, '2026-10-10 17:00', 'Se requirió impermeabilización adicional.');
UPDATE incidencia SET FechaEstimadaResolucion = '2026-10-01 17:00' WHERE NumeroReporte = 7;
UPDATE gestiona SET FechaHoraCierre = '2026-10-08 16:00' WHERE NumeroReporte = 7;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (8, '2026-12-02 16:10', '2026-12-06 17:00', 'Sargazo acumulado en la orilla de la playa.', 'bajo', 'Nueva Esparta', 'Maneiro', 'Pampatar', 'Playa de Pampatar', NULL, NULL, (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'pasaporte' AND NumeroDocumento = 'PAB345678'));
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (9, '2026-12-02 09:30', '2026-12-09 17:00', 'Acera levantada por raíces frente a la catedral; riesgo de tropiezo.', 'bajo', NULL, NULL, NULL, NULL, 'VIA-ME-01', 1, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0400266' AND CodigoLicencia = 'LIC-ME-0310'));
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (10, '2026-11-25 18:00', '2026-12-12 18:00', 'Semáforo peatonal dañado en el cruce hacia la Basílica.', 'medio', NULL, NULL, NULL, NULL, 'VIA-ZU-01', 2, (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-23901456'));
INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion) VALUES (10, 'V-11987654', '2026-11-26 08:30');
UPDATE incidencia SET Estatus = 'activo' WHERE NumeroReporte = 10 AND Estatus = 'preliminar';
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (11, '2026-10-18 10:00', '2026-10-25 17:00', 'Baranda suelta en el balcón de la Casa de las Ventanas de Hierro.', 'medio', 'Falcón', 'Miranda', 'Santa Ana', 'Casa de las Ventanas de Hierro', NULL, NULL, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0500123' AND CodigoLicencia = 'LIC-FA-0098'));
INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion) VALUES (11, 'V-15678234', '2026-10-18 14:00');
UPDATE incidencia SET Estatus = 'activo' WHERE NumeroReporte = 11 AND Estatus = 'preliminar';
UPDATE gestiona SET FechaHoraCierre = '2026-10-24 12:00' WHERE NumeroReporte = 11;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (12, '2026-12-01 08:45', '2026-12-18 17:00', 'Huecos profundos en la calzada que obligan a caminar por la vía.', 'medio', NULL, NULL, NULL, NULL, 'VIA-MI-01', 2, (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-19876543'));
INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion) VALUES (12, 'V-18234765', '2026-12-01 11:00');
UPDATE incidencia SET Estatus = 'activo' WHERE NumeroReporte = 12 AND Estatus = 'preliminar';
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (13, '2026-09-14 15:00', '2026-09-20 17:00', 'La fuente central de la plaza no funciona y hay agua estancada.', 'bajo', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', NULL, NULL, (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-18765432'));
INSERT INTO gestiona (NumeroReporte, CedulaFuncionario, FechaHoraValidacion) VALUES (13, 'V-14321987', '2026-09-15 09:00');
UPDATE incidencia SET Estatus = 'activo' WHERE NumeroReporte = 13 AND Estatus = 'preliminar';
UPDATE gestiona SET FechaHoraCierre = '2026-09-18 10:00' WHERE NumeroReporte = 13;
INSERT INTO incidencia (NumeroReporte, FechaHoraDeteccion, FechaEstimadaResolucion, Narrativa, Severidad, EstadoHito, MunicipioHito, ParroquiaHito, NombreHito, CodigoVia, NumeroTramo, IdUsuarioReporta) VALUES (14, '2026-12-03 07:50', '2026-12-08 17:00', 'Tramo resbaladizo por lluvia; se recomienda calzado con agarre.', 'medio', NULL, NULL, NULL, NULL, 'VIA-TR-02', 2, (SELECT IdUsuario FROM guia WHERE NumeroRTN = 'RTN-0800155' AND CodigoLicencia = 'LIC-TR-0064'));
SELECT setval(pg_get_serial_sequence('incidencia', 'numeroreporte'), (SELECT max(NumeroReporte) FROM incidencia));

-- ===========================================================================
-- Notificaciones de promociones y de credenciales vencidas
-- (las de incidencias activas las generó el trigger de Aaron).
-- ===========================================================================
INSERT INTO notificacion (Titulo, Mensaje, FechaHoraEmision, TipoNotificacion, EstatusLectura, IdUsuario) VALUES
    ('Promoción vigente: Caracas Bolivariana', 'Usa el código BOLIVAR10 y obtén 10 % de descuento en «Caracas Bolivariana».', '2026-11-20 09:00:00', 'promoción_vigente', 'leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-18765432')),
    ('Promoción vigente: Noche de museos', 'Usa el código MUSEOS15 y obtén 15 % de descuento en «Noche de museos».', '2026-11-20 16:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-20456789')),
    ('Promoción vigente: Artesanos del Panteón', 'Usa el código ARTESANO5 y obtén 5 % de descuento en «Artesanos del Panteón».', '2026-11-20 23:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-16234098')),
    ('Promoción vigente: Maracaibo de la Chinita', 'Usa el código CHINITA12 y obtén 12 % de descuento en «Maracaibo de la Chinita».', '2026-11-21 06:00:00', 'promoción_vigente', 'leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-22345671')),
    ('Promoción vigente: Choroní entre aves y mar', 'Usa el código CHORONI10 y obtén 10 % de descuento en «Choroní entre aves y mar».', '2026-11-21 13:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-25678123')),
    ('Promoción vigente: Mérida colonial y helados', 'Usa el código MERIDA8 y obtén 8 % de descuento en «Mérida colonial y helados».', '2026-11-21 20:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-14987321')),
    ('Promoción vigente: Coro de barro y viento', 'Usa el código CORO10 y obtén 10 % de descuento en «Coro de barro y viento».', '2026-11-22 03:00:00', 'promoción_vigente', 'leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-27123456')),
    ('Promoción vigente: Atardecer en Angostura', 'Usa el código ORINOCO10 y obtén 10 % de descuento en «Atardecer en Angostura».', '2026-11-22 10:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-19876543')),
    ('Promoción vigente: Caracas Bolivariana', 'Usa el código BOLIVAR10 y obtén 10 % de descuento en «Caracas Bolivariana».', '2026-11-22 17:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-23456098')),
    ('Promoción vigente: Noche de museos', 'Usa el código MUSEOS15 y obtén 15 % de descuento en «Noche de museos».', '2026-11-23 00:00:00', 'promoción_vigente', 'leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-12543876')),
    ('Promoción vigente: Artesanos del Panteón', 'Usa el código ARTESANO5 y obtén 5 % de descuento en «Artesanos del Panteón».', '2026-11-23 07:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-26789012')),
    ('Promoción vigente: Maracaibo de la Chinita', 'Usa el código CHINITA12 y obtén 12 % de descuento en «Maracaibo de la Chinita».', '2026-11-23 14:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-21098765')),
    ('Promoción vigente: Choroní entre aves y mar', 'Usa el código CHORONI10 y obtén 10 % de descuento en «Choroní entre aves y mar».', '2026-11-23 21:00:00', 'promoción_vigente', 'leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-17654321')),
    ('Promoción vigente: Mérida colonial y helados', 'Usa el código MERIDA8 y obtén 8 % de descuento en «Mérida colonial y helados».', '2026-11-24 04:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-28901234')),
    ('Promoción vigente: Coro de barro y viento', 'Usa el código CORO10 y obtén 10 % de descuento en «Coro de barro y viento».', '2026-11-24 11:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-15432109')),
    ('Promoción vigente: Atardecer en Angostura', 'Usa el código ORINOCO10 y obtén 10 % de descuento en «Atardecer en Angostura».', '2026-11-24 18:00:00', 'promoción_vigente', 'leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-24567890')),
    ('Promoción vigente: Caracas Bolivariana', 'Usa el código BOLIVAR10 y obtén 10 % de descuento en «Caracas Bolivariana».', '2026-11-25 01:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-29012345')),
    ('Promoción vigente: Noche de museos', 'Usa el código MUSEOS15 y obtén 15 % de descuento en «Noche de museos».', '2026-11-25 08:00:00', 'promoción_vigente', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-13210987')),
    ('Credencial vencida CR-RV0000035', 'Tu credencial programada para el 25/10/2026 venció sin canjearse.', '2026-10-26 11:30:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-20456789')),
    ('Credencial vencida CR-RV0000036', 'Tu credencial programada para el 26/09/2026 venció sin canjearse.', '2026-09-27 15:00:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-20987612')),
    ('Credencial vencida CR-RV0000037', 'Tu credencial programada para el 16/09/2026 venció sin canjearse.', '2026-09-17 09:30:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-23456098')),
    ('Credencial vencida CR-RV0000038', 'Tu credencial programada para el 29/11/2026 venció sin canjearse.', '2026-11-30 12:00:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-16234098')),
    ('Credencial vencida CR-RV0000039', 'Tu credencial programada para el 07/09/2026 venció sin canjearse.', '2026-09-08 09:30:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-11098234')),
    ('Credencial vencida CR-RV0000040', 'Tu credencial programada para el 25/11/2026 venció sin canjearse.', '2026-11-26 10:30:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'V-29012345')),
    ('Credencial vencida CR-RV0000041', 'Tu credencial programada para el 17/11/2026 venció sin canjearse.', '2026-11-18 09:30:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'cédula' AND NumeroDocumento = 'E-84123456')),
    ('Credencial vencida CR-RV0000042', 'Tu credencial programada para el 22/09/2026 venció sin canjearse.', '2026-09-23 10:00:00', 'credencial_vencida', 'no leído', (SELECT IdUsuario FROM visitante WHERE TipoDocumento = 'pasaporte' AND NumeroDocumento = 'AV1234567'));

COMMIT;

-- Verificación: cuántas filas quedaron en cada tabla de los módulos B y C
SELECT 'visitante' AS tabla, count(*) FROM visitante UNION ALL SELECT 'guia', count(*) FROM guia
UNION ALL SELECT 'comercio', count(*) FROM comercio UNION ALL SELECT 'institucion', count(*) FROM institucion
UNION ALL SELECT 'funcionario', count(*) FROM funcionario UNION ALL SELECT 'ruta', count(*) FROM ruta
UNION ALL SELECT 'etapa', count(*) FROM etapa UNION ALL SELECT 'tramo', count(*) FROM tramo
UNION ALL SELECT 'parada', count(*) FROM parada UNION ALL SELECT 'servicio', count(*) FROM servicio
UNION ALL SELECT 'experiencia', count(*) FROM experiencia UNION ALL SELECT 'recorrido', count(*) FROM recorrido
UNION ALL SELECT 'visita', count(*) FROM visita UNION ALL SELECT 'evaluacion', count(*) FROM evaluacion
UNION ALL SELECT 'credencial', count(*) FROM credencial UNION ALL SELECT 'incidencia', count(*) FROM incidencia
UNION ALL SELECT 'notificacion', count(*) FROM notificacion;