-- ============================================================
--  Mesa · Seed de datos maestros (MVP)
--  Ejecutar contra la base de datos [mesa]
--  Requiere: 00_create_database.sql + los 7 scripts de schema
--            (01_plataforma ... 07_schemas) ejecutados ANTES.
--            Las tablas ya deben vivir en sus 6 schemas.
--  Asume base recién creada y vacía.
--
--  CONTRASEÑA DE PRUEBA (todos los usuarios): mesa123
--    Los password_hash son bcrypt reales (cost 12).
--    La verificación se hace en Python con bcrypt.checkpw(),
--    nunca comparando el hash en SQL.
--
--  IDs fijos legibles para referenciar fácil desde Python (Faker).
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. PLANES
--  id_plan es SMALLINT (1, 2, 3) — NO uniqueidentifier.
-- ============================================================
INSERT INTO plataforma.planes
    (id_plan, nombre, max_sucursales, max_mesas, max_usuarios, precio_mensual, precio_anual, activo)
VALUES
    (1, 'Starter',     1,  10,   5,  499.00,  4990.00, 1),
    (2, 'Pro',         3,  30,  20,  999.00,  9990.00, 1),
    (3, 'Enterprise', 10, 100, 100, 2499.00, 24990.00, 1);
GO

-- ============================================================
--  2. OWNER  (cliente del SaaS — plan Pro)
-- ============================================================
INSERT INTO plataforma.owner
    (id_owner, id_plan, nombre_empresa, rfc, email_contacto, telefono, suscripcion_activa, modalidad_pago, fecha_renovacion)
VALUES
    ('00000000-0000-0000-0000-000000000010',
     2,
     'Restaurante Mesa S.A. de C.V.',
     'RME240101ABC',
     'admin@restaurantemesa.mx',
     '2221234567',
     1,
     'mensual',
     DATEADD(MONTH, 1, CAST(GETDATE() AS DATE)));
GO

-- ============================================================
--  3. SUCURSAL
-- ============================================================
INSERT INTO plataforma.sucursal
    (id_sucursal, id_owner, nombre, direccion, ciudad, telefono, activa, zona_horaria)
VALUES
    ('00000000-0000-0000-0000-000000000020',
     '00000000-0000-0000-0000-000000000010',
     'Mesa Angelópolis',
     'Blvd. del Niño Poblano 2901, Reserva Territorial Atlixcáyotl',
     'Puebla',
     '2229876543',
     1,
     'America/Mexico_City');
GO

-- ============================================================
--  4. USUARIOS  (staff)
--  Carlos = gerente  (corregido: el seed viejo decía 'admin',
--  que viola el CHECK de la tabla usuario).
--  password_hash = bcrypt real de 'mesa123'.
-- ============================================================
INSERT INTO plataforma.usuario
    (id_usuario, id_owner, nombre, email, password_hash, rol, activo)
VALUES
    ('00000000-0000-0000-0000-000000000030', '00000000-0000-0000-0000-000000000010', 'Carlos Mendoza',  'carlos@mesa.mx', '$2b$12$8S0VqLfldkq87dtxk4wIauUKLeuazvCPno3YbLtJ4cW6wNtFFl9WO', 'gerente', 1),
    ('00000000-0000-0000-0000-000000000031', '00000000-0000-0000-0000-000000000010', 'Sofía Ramírez',   'sofia@mesa.mx',  '$2b$12$6KWw017z16e1h7bGzb.5duLFXtWFyiD3ZFhixtGoSdL0F9kOjpB6m', 'mesero',  1),
    ('00000000-0000-0000-0000-000000000032', '00000000-0000-0000-0000-000000000010', 'Diego Hernández', 'diego@mesa.mx',  '$2b$12$xfq4laaDOJzAPMJ7i7d6d.txrVTh8AjgyQTGT7WrrpB5yc.d7btnO', 'mesero',  1),
    ('00000000-0000-0000-0000-000000000033', '00000000-0000-0000-0000-000000000010', 'Laura Torres',    'laura@mesa.mx',  '$2b$12$myO8.7LmyBhyMWoKuJyEou8RKkixwVOneCZDd7cfMYFhhBPUCxrxW', 'cajero',  1);
GO

-- 4b. Asignación de usuarios a la sucursal
INSERT INTO plataforma.usuario_sucursal
    (id_usuario, id_sucursal, fecha_inicio, es_principal)
VALUES
    ('00000000-0000-0000-0000-000000000030', '00000000-0000-0000-0000-000000000020', CAST(GETDATE() AS DATE), 1),
    ('00000000-0000-0000-0000-000000000031', '00000000-0000-0000-0000-000000000020', CAST(GETDATE() AS DATE), 1),
    ('00000000-0000-0000-0000-000000000032', '00000000-0000-0000-0000-000000000020', CAST(GETDATE() AS DATE), 1),
    ('00000000-0000-0000-0000-000000000033', '00000000-0000-0000-0000-000000000020', CAST(GETDATE() AS DATE), 1);
GO

-- ============================================================
--  5. TURNOS  (definición — Mañana y Tarde)
-- ============================================================
INSERT INTO plataforma.turno
    (id_turno, id_sucursal, nombre, hora_inicio, hora_fin, activo)
VALUES
    ('00000000-0000-0000-0000-000000000040', '00000000-0000-0000-0000-000000000020', 'Mañana', '08:00', '15:00', 1),
    ('00000000-0000-0000-0000-000000000041', '00000000-0000-0000-0000-000000000020', 'Tarde',  '15:00', '23:00', 1);
GO

-- ============================================================
--  6. CATEGORÍAS DEL MENÚ
-- ============================================================
INSERT INTO menu.categoria_menu
    (id_categoria, id_owner, nombre, orden_display, activa)
VALUES
    ('00000000-0000-0000-0000-000000000050', '00000000-0000-0000-0000-000000000010', 'Entradas',       1, 1),
    ('00000000-0000-0000-0000-000000000051', '00000000-0000-0000-0000-000000000010', 'Platos Fuertes', 2, 1),
    ('00000000-0000-0000-0000-000000000052', '00000000-0000-0000-0000-000000000010', 'Postres',        3, 1),
    ('00000000-0000-0000-0000-000000000053', '00000000-0000-0000-0000-000000000010', 'Bebidas',        4, 1);
GO

-- ============================================================
--  7. MENU_ITEM  (catálogo de platillos)
-- ============================================================
INSERT INTO menu.menu_item
    (id_menu_item, id_categoria, id_owner, nombre, activo_global)
VALUES
    -- Entradas
    ('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000050', '00000000-0000-0000-0000-000000000010', 'Guacamole con totopos',      1),
    ('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000050', '00000000-0000-0000-0000-000000000010', 'Sopa de lima',               1),
    -- Platos Fuertes
    ('00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000051', '00000000-0000-0000-0000-000000000010', 'Arrachera a la parrilla',    1),
    ('00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000051', '00000000-0000-0000-0000-000000000010', 'Pechuga en salsa de hongos', 1),
    ('00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000051', '00000000-0000-0000-0000-000000000010', 'Pasta al pesto',             1),
    ('00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000051', '00000000-0000-0000-0000-000000000010', 'Salmón al limón',            1),
    -- Postres
    ('00000000-0000-0000-0000-000000000107', '00000000-0000-0000-0000-000000000052', '00000000-0000-0000-0000-000000000010', 'Flan napolitano',            1),
    ('00000000-0000-0000-0000-000000000108', '00000000-0000-0000-0000-000000000052', '00000000-0000-0000-0000-000000000010', 'Volcán de chocolate',        1),
    -- Bebidas
    ('00000000-0000-0000-0000-000000000109', '00000000-0000-0000-0000-000000000053', '00000000-0000-0000-0000-000000000010', 'Agua fresca del día',        1),
    ('00000000-0000-0000-0000-000000000110', '00000000-0000-0000-0000-000000000053', '00000000-0000-0000-0000-000000000010', 'Refresco 355ml',             1),
    ('00000000-0000-0000-0000-000000000111', '00000000-0000-0000-0000-000000000053', '00000000-0000-0000-0000-000000000010', 'Cerveza nacional 355ml',     1),
    ('00000000-0000-0000-0000-000000000112', '00000000-0000-0000-0000-000000000053', '00000000-0000-0000-0000-000000000010', 'Copa de vino',               1);
GO

-- ============================================================
--  8. MENU_ITEM_SUCURSAL  (precios por sucursal — IVA 16%)
-- ============================================================
INSERT INTO menu.menu_item_sucursal
    (id_menu_item, id_sucursal, disponible, precio_sin_iva, precio_con_iva)
VALUES
    ('00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000020', 1,  86.21,  99.00),
    ('00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000020', 1,  77.59,  89.00),
    ('00000000-0000-0000-0000-000000000103', '00000000-0000-0000-0000-000000000020', 1, 215.52, 249.00),
    ('00000000-0000-0000-0000-000000000104', '00000000-0000-0000-0000-000000000020', 1, 162.07, 189.00),
    ('00000000-0000-0000-0000-000000000105', '00000000-0000-0000-0000-000000000020', 1, 137.93, 159.00),
    ('00000000-0000-0000-0000-000000000106', '00000000-0000-0000-0000-000000000020', 1, 232.76, 269.00),
    ('00000000-0000-0000-0000-000000000107', '00000000-0000-0000-0000-000000000020', 1,  68.97,  79.00),
    ('00000000-0000-0000-0000-000000000108', '00000000-0000-0000-0000-000000000020', 1,  86.21,  99.00),
    ('00000000-0000-0000-0000-000000000109', '00000000-0000-0000-0000-000000000020', 1,  25.86,  29.00),
    ('00000000-0000-0000-0000-000000000110', '00000000-0000-0000-0000-000000000020', 1,  34.48,  39.00),
    ('00000000-0000-0000-0000-000000000111', '00000000-0000-0000-0000-000000000020', 1,  51.72,  59.00),
    ('00000000-0000-0000-0000-000000000112', '00000000-0000-0000-0000-000000000020', 1,  86.21,  99.00);
GO

-- ============================================================
--  9. MESAS  (8 mesas — 36 asientos en total)
--  IDs fijos 060-067 (no estaban documentados; asignados aquí
--  para poder referenciarlas fácil desde Faker).
-- ============================================================
INSERT INTO operacion.mesa
    (id_mesa, id_sucursal, numero, capacidad, qr_token, activa)
VALUES
    ('00000000-0000-0000-0000-000000000060', '00000000-0000-0000-0000-000000000020', 1, 2, 'QR-ANG-01', 1),
    ('00000000-0000-0000-0000-000000000061', '00000000-0000-0000-0000-000000000020', 2, 2, 'QR-ANG-02', 1),
    ('00000000-0000-0000-0000-000000000062', '00000000-0000-0000-0000-000000000020', 3, 4, 'QR-ANG-03', 1),
    ('00000000-0000-0000-0000-000000000063', '00000000-0000-0000-0000-000000000020', 4, 4, 'QR-ANG-04', 1),
    ('00000000-0000-0000-0000-000000000064', '00000000-0000-0000-0000-000000000020', 5, 4, 'QR-ANG-05', 1),
    ('00000000-0000-0000-0000-000000000065', '00000000-0000-0000-0000-000000000020', 6, 6, 'QR-ANG-06', 1),
    ('00000000-0000-0000-0000-000000000066', '00000000-0000-0000-0000-000000000020', 7, 6, 'QR-ANG-07', 1),
    ('00000000-0000-0000-0000-000000000067', '00000000-0000-0000-0000-000000000020', 8, 8, 'QR-ANG-08', 1);
GO

-- ============================================================
--  10. VERIFICACIÓN  (conteo de datos maestros sembrados)
-- ============================================================
SELECT 'planes'              AS tabla, COUNT(*) AS filas FROM plataforma.planes
UNION ALL SELECT 'owner',              COUNT(*) FROM plataforma.owner
UNION ALL SELECT 'sucursal',           COUNT(*) FROM plataforma.sucursal
UNION ALL SELECT 'usuario',            COUNT(*) FROM plataforma.usuario
UNION ALL SELECT 'usuario_sucursal',   COUNT(*) FROM plataforma.usuario_sucursal
UNION ALL SELECT 'turno',              COUNT(*) FROM plataforma.turno
UNION ALL SELECT 'categoria_menu',     COUNT(*) FROM menu.categoria_menu
UNION ALL SELECT 'menu_item',          COUNT(*) FROM menu.menu_item
UNION ALL SELECT 'menu_item_sucursal', COUNT(*) FROM menu.menu_item_sucursal
UNION ALL SELECT 'mesa',               COUNT(*) FROM operacion.mesa;
GO
