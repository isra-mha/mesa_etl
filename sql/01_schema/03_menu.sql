-- ============================================================
--  Mesa · Módulo de Menú e Inventario
--  Tablas: categoria_menu, menu_item, menu_item_sucursal,
--          menu_item_precio_hist, ingrediente,
--          menu_item_ingrediente, inventario_sucursal,
--          inventario_movimiento
--  Ejecutar contra la base de datos [mesa]
--  Requiere: 01_plataforma.sql y 02_operacion.sql ejecutados
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. CATEGORIA_MENU
--  Grupos del menú — Tacos, Bebidas, Postres, etc.
--  Catálogo por marca (owner), no por sucursal.
-- ============================================================
CREATE TABLE categoria_menu (
    id_categoria    UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_owner        UNIQUEIDENTIFIER    NOT NULL,
    nombre          VARCHAR(80)         NOT NULL,
    orden_display   SMALLINT            NOT NULL    DEFAULT 0,
    activa          BIT                 NOT NULL    DEFAULT 1,

    CONSTRAINT PK_categoria_menu        PRIMARY KEY (id_categoria),
    CONSTRAINT FK_catmenu_owner         FOREIGN KEY (id_owner)
                                        REFERENCES  owner(id_owner)
);
GO

-- ============================================================
--  2. MENU_ITEM
--  Catálogo base de platillos — compartido por toda la marca.
--  Las variaciones por sucursal van en menu_item_sucursal.
-- ============================================================
CREATE TABLE menu_item (
    id_menu_item    UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_categoria    UNIQUEIDENTIFIER    NOT NULL,
    id_owner        UNIQUEIDENTIFIER    NOT NULL,
    nombre          VARCHAR(120)        NOT NULL,
    descripcion     TEXT                NULL,
    foto_url        TEXT                NULL,       -- URL del CDN
    activo_global   BIT                 NOT NULL    DEFAULT 1,  -- false = no aparece en ninguna sucursal

    CONSTRAINT PK_menu_item             PRIMARY KEY (id_menu_item),
    CONSTRAINT FK_menuitem_categoria    FOREIGN KEY (id_categoria)
                                        REFERENCES  categoria_menu(id_categoria),
    CONSTRAINT FK_menuitem_owner        FOREIGN KEY (id_owner)
                                        REFERENCES  owner(id_owner)
);
GO

-- ============================================================
--  FK PENDIENTE: pedido_item → menu_item
--  Se agrega aquí porque menu_item ya existe
-- ============================================================
ALTER TABLE pedido_item
    ADD CONSTRAINT FK_pedido_item_menu_item
        FOREIGN KEY (id_menu_item)
        REFERENCES  menu_item(id_menu_item);
GO

-- ============================================================
--  3. MENU_ITEM_SUCURSAL
--  Variaciones por sucursal — disponibilidad y precio local.
-- ============================================================
CREATE TABLE menu_item_sucursal (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_menu_item    UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    disponible      BIT                 NOT NULL    DEFAULT 1,  -- false = 'Agotado' en el menú
    precio_sin_iva  DECIMAL(10,2)       NOT NULL,
    precio_con_iva  DECIMAL(10,2)       NOT NULL,

    CONSTRAINT PK_menu_item_sucursal        PRIMARY KEY (id),
    CONSTRAINT UQ_menuitem_sucursal         UNIQUE      (id_menu_item, id_sucursal),
    CONSTRAINT FK_misuc_menu_item           FOREIGN KEY (id_menu_item)
                                            REFERENCES  menu_item(id_menu_item),
    CONSTRAINT FK_misuc_sucursal            FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal)
);
GO

-- ============================================================
--  4. MENU_ITEM_PRECIO_HIST
--  Historial de precios por sucursal.
--  Permite que reportes reflejen el precio real al momento
--  de la venta, aunque el precio actual haya cambiado.
-- ============================================================
CREATE TABLE menu_item_precio_hist (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_menu_item    UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    precio_sin_iva  DECIMAL(10,2)       NOT NULL,
    precio_con_iva  DECIMAL(10,2)       NOT NULL,
    vigente_desde   DATE                NOT NULL,
    vigente_hasta   DATE                NULL,       -- NULL = precio actual vigente

    CONSTRAINT PK_menu_item_precio_hist     PRIMARY KEY (id),
    CONSTRAINT FK_miphist_menu_item         FOREIGN KEY (id_menu_item)
                                            REFERENCES  menu_item(id_menu_item),
    CONSTRAINT FK_miphist_sucursal          FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal)
);
GO

-- ============================================================
--  5. INGREDIENTE
--  Catálogo maestro de insumos.
--  Base para inventario y cálculo de costo de receta.
--  Nivel: Brasa
-- ============================================================
CREATE TABLE ingrediente (
    id_ingrediente  UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_owner        UNIQUEIDENTIFIER    NOT NULL,
    nombre          VARCHAR(120)        NOT NULL,
    unidad          VARCHAR(5)          NOT NULL,   -- g / ml / pz / kg / l
    costo_unitario  DECIMAL(10,4)       NOT NULL,   -- Por unidad base, sin IVA
    activo          BIT                 NOT NULL    DEFAULT 1,

    CONSTRAINT PK_ingrediente           PRIMARY KEY (id_ingrediente),
    CONSTRAINT FK_ingrediente_owner     FOREIGN KEY (id_owner)
                                        REFERENCES  owner(id_owner),
    CONSTRAINT CK_ingrediente_unidad    CHECK       (unidad IN ('g', 'ml', 'pz', 'kg', 'l'))
);
GO

-- ============================================================
--  6. MENU_ITEM_INGREDIENTE
--  Receta: ingredientes y cantidades que usa cada platillo.
--  Nivel: Brasa
-- ============================================================
CREATE TABLE menu_item_ingrediente (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_menu_item    UNIQUEIDENTIFIER    NOT NULL,
    id_ingrediente  UNIQUEIDENTIFIER    NOT NULL,
    cantidad        DECIMAL(10,3)       NOT NULL,   -- En la unidad del ingrediente
    es_modificable  BIT                 NOT NULL    DEFAULT 0,  -- Si el cliente puede pedir 'sin'

    CONSTRAINT PK_menu_item_ingrediente     PRIMARY KEY (id),
    CONSTRAINT UQ_menuitem_ingrediente      UNIQUE      (id_menu_item, id_ingrediente),
    CONSTRAINT FK_miing_menu_item           FOREIGN KEY (id_menu_item)
                                            REFERENCES  menu_item(id_menu_item),
    CONSTRAINT FK_miing_ingrediente         FOREIGN KEY (id_ingrediente)
                                            REFERENCES  ingrediente(id_ingrediente),
    CONSTRAINT CK_miing_cantidad            CHECK       (cantidad > 0)
);
GO

-- ============================================================
--  7. INVENTARIO_SUCURSAL
--  Stock actual de cada ingrediente por sucursal.
--  Nivel: Brasa
-- ============================================================
CREATE TABLE inventario_sucursal (
    id                  UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_ingrediente      UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal         UNIQUEIDENTIFIER    NOT NULL,
    cantidad_actual     DECIMAL(12,3)       NOT NULL    DEFAULT 0,
    alerta_minimo       DECIMAL(12,3)       NULL,       -- Dispara alerta de stock bajo
    actualizado_en      DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_inventario_sucursal       PRIMARY KEY (id),
    CONSTRAINT UQ_invsuc_ingrediente_suc    UNIQUE      (id_ingrediente, id_sucursal),
    CONSTRAINT FK_invsuc_ingrediente        FOREIGN KEY (id_ingrediente)
                                            REFERENCES  ingrediente(id_ingrediente),
    CONSTRAINT FK_invsuc_sucursal           FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal)
);
GO

-- ============================================================
--  8. INVENTARIO_MOVIMIENTO
--  Cada entrada o salida de inventario — trazabilidad completa.
--  Nivel: Brasa
-- ============================================================
CREATE TABLE inventario_movimiento (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_ingrediente  UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    tipo            VARCHAR(20)         NOT NULL,   -- entrada / consumo_venta / merma / ajuste
    cantidad        DECIMAL(12,3)       NOT NULL,   -- Positivo=entrada, negativo=salida
    costo_unitario  DECIMAL(10,4)   NULL,       -- Costo real pagado por unidad (solo tipo='entrada')
    id_pedido_item  UNIQUEIDENTIFIER NULL,       -- Si es consumo por venta
    id_usuario      UNIQUEIDENTIFIER    NULL,       -- Quien registra el movimiento
    creado_en       DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    notas           TEXT                NULL,

    CONSTRAINT PK_inventario_movimiento     PRIMARY KEY (id),
    CONSTRAINT FK_invmov_ingrediente        FOREIGN KEY (id_ingrediente)
                                            REFERENCES  ingrediente(id_ingrediente),
    CONSTRAINT FK_invmov_sucursal           FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal),
    CONSTRAINT FK_invmov_pedido_item        FOREIGN KEY (id_pedido_item)
                                            REFERENCES  pedido_item(id_item),
    CONSTRAINT FK_invmov_usuario            FOREIGN KEY (id_usuario)
                                            REFERENCES  usuario(id_usuario),
    CONSTRAINT CK_invmov_tipo               CHECK       (tipo IN (
                                                'entrada', 'consumo_venta',
                                                'merma', 'ajuste'))
);
GO
