-- ============================================================
--  Mesa · Creación de schemas y transferencia de tablas
--  Ejecutar contra la base de datos [mesa]
--  Requiere: todos los módulos DDL ejecutados previamente
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. CREAR LOS 6 SCHEMAS
-- ============================================================
CREATE SCHEMA plataforma;
GO
CREATE SCHEMA operacion;
GO
CREATE SCHEMA menu;
GO
CREATE SCHEMA crm;
GO
CREATE SCHEMA lealtad;
GO
CREATE SCHEMA analitica;
GO

-- ============================================================
--  2. TRANSFERIR TABLAS — PLATAFORMA (8 tablas)
--  Orden: primero las que no tienen dependencias
-- ============================================================
ALTER SCHEMA plataforma TRANSFER dbo.planes;
ALTER SCHEMA plataforma TRANSFER dbo.owner;
ALTER SCHEMA plataforma TRANSFER dbo.sucursal;
ALTER SCHEMA plataforma TRANSFER dbo.usuario;
ALTER SCHEMA plataforma TRANSFER dbo.usuario_sucursal;
ALTER SCHEMA plataforma TRANSFER dbo.turno;
ALTER SCHEMA plataforma TRANSFER dbo.turno_instancia;
ALTER SCHEMA plataforma TRANSFER dbo.turno_usuario;
GO

-- ============================================================
--  3. TRANSFERIR TABLAS — OPERACION (6 tablas)
-- ============================================================
ALTER SCHEMA operacion TRANSFER dbo.mesa;
ALTER SCHEMA operacion TRANSFER dbo.comanda;
ALTER SCHEMA operacion TRANSFER dbo.pedido;
ALTER SCHEMA operacion TRANSFER dbo.pedido_item;
ALTER SCHEMA operacion TRANSFER dbo.cuenta;
ALTER SCHEMA operacion TRANSFER dbo.cierre_caja;
GO

-- ============================================================
--  4. TRANSFERIR TABLAS — MENU (8 tablas)
-- ============================================================
ALTER SCHEMA menu TRANSFER dbo.categoria_menu;
ALTER SCHEMA menu TRANSFER dbo.menu_item;
ALTER SCHEMA menu TRANSFER dbo.menu_item_sucursal;
ALTER SCHEMA menu TRANSFER dbo.menu_item_precio_hist;
ALTER SCHEMA menu TRANSFER dbo.ingrediente;
ALTER SCHEMA menu TRANSFER dbo.menu_item_ingrediente;
ALTER SCHEMA menu TRANSFER dbo.inventario_sucursal;
ALTER SCHEMA menu TRANSFER dbo.inventario_movimiento;
GO

-- ============================================================
--  5. TRANSFERIR TABLAS — CRM (7 tablas)
-- ============================================================
ALTER SCHEMA crm TRANSFER dbo.comensal;
ALTER SCHEMA crm TRANSFER dbo.comensal_visita;
ALTER SCHEMA crm TRANSFER dbo.comensal_recordatorio;
ALTER SCHEMA crm TRANSFER dbo.config_notificacion;
ALTER SCHEMA crm TRANSFER dbo.campana_whatsapp;
ALTER SCHEMA crm TRANSFER dbo.campana_envio;
ALTER SCHEMA crm TRANSFER dbo.encuesta_respuesta;
GO

-- ============================================================
--  6. TRANSFERIR TABLAS — LEALTAD (3 tablas)
-- ============================================================
ALTER SCHEMA lealtad TRANSFER dbo.lealtad_config;
ALTER SCHEMA lealtad TRANSFER dbo.lealtad_comensal;
ALTER SCHEMA lealtad TRANSFER dbo.lealtad_transaccion;
GO

-- ============================================================
--  7. TRANSFERIR TABLAS — ANALITICA (5 tablas)
-- ============================================================
ALTER SCHEMA analitica TRANSFER dbo.reporte_diario;
ALTER SCHEMA analitica TRANSFER dbo.rentabilidad_item;
ALTER SCHEMA analitica TRANSFER dbo.analisis_merma;
ALTER SCHEMA analitica TRANSFER dbo.ltv_comensal;
ALTER SCHEMA analitica TRANSFER dbo.desempeno_mesero;
GO

-- ============================================================
--  8. VERIFICAR — debe mostrar 37 tablas con su schema
-- ============================================================
SELECT
    table_schema    AS schema_nombre,
    table_name      AS tabla,
    COUNT(*) OVER (PARTITION BY table_schema) AS tablas_en_schema
FROM information_schema.tables
WHERE table_catalog = 'mesa'
AND   table_type    = 'BASE TABLE'
AND   table_schema  != 'dbo'
ORDER BY table_schema, table_name;
GO
