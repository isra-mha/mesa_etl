-- ============================================================
--  Mesa · Módulo de Operación
--  Tablas: mesa, comanda, pedido, pedido_item, cuenta, cierre_caja
--  Ejecutar contra la base de datos [mesa]
--  Requiere: 01_plataforma.sql ejecutado previamente
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. MESA
--  Mesas físicas de cada sucursal.
--  Cada una tiene un QR único e inmutable.
-- ============================================================
CREATE TABLE mesa (
    id_mesa         UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    numero          SMALLINT            NOT NULL,
    capacidad       SMALLINT            NULL,
    qr_token        VARCHAR(64)         NOT NULL,   -- Token único del QR físico, nunca se modifica
    activa          BIT                 NOT NULL    DEFAULT 1,
    created_at      DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_mesa              PRIMARY KEY (id_mesa),
    CONSTRAINT UQ_mesa_qr_token     UNIQUE      (qr_token),
    CONSTRAINT FK_mesa_sucursal     FOREIGN KEY (id_sucursal)
                                    REFERENCES  sucursal(id_sucursal)
);
GO

-- ============================================================
--  2. COMANDA
--  Una sesión de consumo en una mesa.
--  Estado calculado desde pedidos activos.
-- ============================================================
CREATE TABLE comanda (
    id_comanda          UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_mesa             UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal         UNIQUEIDENTIFIER    NOT NULL,   -- Desnormalizado para consultas rápidas
    id_instancia_turno  UNIQUEIDENTIFIER    NOT NULL,
    id_comensal         UNIQUEIDENTIFIER    NULL,       -- NULL si Modo A (mesero toma orden)
    id_mesero           UNIQUEIDENTIFIER    NULL,
    estado              VARCHAR(20)         NOT NULL    DEFAULT 'abierta',
    modo                CHAR(1)             NOT NULL,   -- A = mesero / B = comensal desde QR
    abierta_en          DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    cerrada_en          DATETIMEOFFSET      NULL,

    CONSTRAINT PK_comanda               PRIMARY KEY (id_comanda),
    CONSTRAINT FK_comanda_mesa          FOREIGN KEY (id_mesa)
                                        REFERENCES  mesa(id_mesa),
    CONSTRAINT FK_comanda_sucursal      FOREIGN KEY (id_sucursal)
                                        REFERENCES  sucursal(id_sucursal),
    CONSTRAINT FK_comanda_turno         FOREIGN KEY (id_instancia_turno)
                                        REFERENCES  turno_instancia(id_instancia),
    CONSTRAINT FK_comanda_mesero        FOREIGN KEY (id_mesero)
                                        REFERENCES  usuario(id_usuario),
    CONSTRAINT CK_comanda_estado        CHECK       (estado IN (
                                            'abierta', 'pedido_pendiente', 'confirmada',
                                            'en_preparacion', 'lista', 'entregada',
                                            'cerrada', 'cobrada')),
    CONSTRAINT CK_comanda_modo          CHECK       (modo IN ('A', 'B'))
);
GO

-- ============================================================
--  3. PEDIDO
--  Cada envío de ítems dentro de una comanda.
--  Una comanda puede tener varios pedidos (adicionales).
-- ============================================================
CREATE TABLE pedido (
    id_pedido           UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_comanda          UNIQUEIDENTIFIER    NOT NULL,
    id_mesero_confirma  UNIQUEIDENTIFIER    NULL,
    estado              VARCHAR(20)         NOT NULL    DEFAULT 'pendiente',
    creado_en           DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    confirmado_en       DATETIMEOFFSET      NULL,
    listo_en            DATETIMEOFFSET      NULL,       -- Para medir tiempo de cocina

    CONSTRAINT PK_pedido                PRIMARY KEY (id_pedido),
    CONSTRAINT FK_pedido_comanda        FOREIGN KEY (id_comanda)
                                        REFERENCES  comanda(id_comanda),
    CONSTRAINT FK_pedido_mesero         FOREIGN KEY (id_mesero_confirma)
                                        REFERENCES  usuario(id_usuario),
    CONSTRAINT CK_pedido_estado         CHECK       (estado IN (
                                            'pendiente', 'confirmado',
                                            'en_preparacion', 'listo', 'entregado'))
);
GO

-- ============================================================
--  4. PEDIDO_ITEM
--  Cada línea de un pedido.
--  Precio copiado al momento del pedido — integridad histórica.
-- ============================================================
CREATE TABLE pedido_item (
    id_item             UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_pedido           UNIQUEIDENTIFIER    NOT NULL,
    id_menu_item        UNIQUEIDENTIFIER    NOT NULL,   -- FK se agrega en módulo menú
    cantidad            SMALLINT            NOT NULL,
    precio_unitario     DECIMAL(10,2)       NOT NULL,   -- Precio al momento del pedido
    precio_con_iva      DECIMAL(10,2)       NOT NULL,
    modificador_texto   TEXT                NULL,       -- Ej: 'sin cebolla, salsa aparte'

    CONSTRAINT PK_pedido_item           PRIMARY KEY (id_item),
    CONSTRAINT FK_pedido_item_pedido    FOREIGN KEY (id_pedido)
                                        REFERENCES  pedido(id_pedido),
    CONSTRAINT CK_pedido_item_cantidad  CHECK       (cantidad > 0)
);
GO

-- ============================================================
--  5. CUENTA
--  Resumen financiero de una comanda al cierre.
--  Relación 1:1 con comanda.
-- ============================================================
CREATE TABLE cuenta (
    id_cuenta           UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_comanda          UNIQUEIDENTIFIER    NOT NULL,
    subtotal            DECIMAL(10,2)       NOT NULL,
    iva                 DECIMAL(10,2)       NOT NULL,   -- 16%
    propina_sugerida    DECIMAL(10,2)       NULL,       -- 10% por defecto
    propina_real        DECIMAL(10,2)       NULL,       -- La que el comensal decide
    total               DECIMAL(10,2)       NOT NULL,   -- subtotal + iva + propina_real
    metodo_pago         VARCHAR(15)         NULL,
    estado              VARCHAR(10)         NOT NULL    DEFAULT 'pendiente',
    cobrada_en          DATETIMEOFFSET      NULL,
    id_cajero           UNIQUEIDENTIFIER    NULL,

    CONSTRAINT PK_cuenta                PRIMARY KEY (id_cuenta),
    CONSTRAINT UQ_cuenta_comanda        UNIQUE      (id_comanda),   -- 1:1
    CONSTRAINT FK_cuenta_comanda        FOREIGN KEY (id_comanda)
                                        REFERENCES  comanda(id_comanda),
    CONSTRAINT FK_cuenta_cajero         FOREIGN KEY (id_cajero)
                                        REFERENCES  usuario(id_usuario),
    CONSTRAINT CK_cuenta_metodo_pago    CHECK       (metodo_pago IN (
                                            'efectivo', 'tarjeta', 'transferencia')),
    CONSTRAINT CK_cuenta_estado         CHECK       (estado IN ('pendiente', 'cobrada'))
);
GO

-- ============================================================
--  6. CIERRE_CAJA
--  Cierre por turno — totales por método de pago.
--  Relación 1:1 con turno_instancia.
-- ============================================================
CREATE TABLE cierre_caja (
    id_cierre           UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_instancia        UNIQUEIDENTIFIER    NOT NULL,
    id_cajero           UNIQUEIDENTIFIER    NOT NULL,
    total_efectivo      DECIMAL(10,2)       NOT NULL    DEFAULT 0,
    total_tarjeta       DECIMAL(10,2)       NOT NULL    DEFAULT 0,
    total_transferencia DECIMAL(10,2)       NOT NULL    DEFAULT 0,
    total_general       DECIMAL(10,2)       NOT NULL,
    cerrado_en          DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    notas               TEXT                NULL,

    CONSTRAINT PK_cierre_caja               PRIMARY KEY (id_cierre),
    CONSTRAINT UQ_cierre_caja_instancia     UNIQUE      (id_instancia),   -- 1:1
    CONSTRAINT FK_cierre_caja_instancia     FOREIGN KEY (id_instancia)
                                            REFERENCES  turno_instancia(id_instancia),
    CONSTRAINT FK_cierre_caja_cajero        FOREIGN KEY (id_cajero)
                                            REFERENCES  usuario(id_usuario)
);
GO
