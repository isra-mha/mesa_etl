-- ============================================================
--  Mesa · Módulo de Lealtad
--  Tablas: lealtad_config, lealtad_comensal, lealtad_transaccion
--  Ejecutar contra la base de datos [mesa]
--  Requiere: 01_plataforma.sql, 02_operacion.sql,
--            03_menu.sql, 04_crm.sql ejecutados previamente
--  Nivel: Sazón
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. LEALTAD_CONFIG
--  Configuración del programa de lealtad por owner.
--  Si id_sucursal es NULL aplica a toda la marca.
-- ============================================================
CREATE TABLE lealtad_config (
    id                      UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_owner                UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal             UNIQUEIDENTIFIER    NULL,       -- NULL = aplica a toda la marca
    tipo                    VARCHAR(25)         NOT NULL,   -- puntos / descuento_porcentaje
    puntos_por_peso         DECIMAL(8,4)        NULL,       -- Ej: 1 punto por cada $10
    descuento_porcentaje    DECIMAL(5,2)        NULL,       -- Si tipo = descuento_porcentaje
    activo                  BIT                 NOT NULL    DEFAULT 1,
    vigente_desde           DATE                NOT NULL,

    CONSTRAINT PK_lealtad_config        PRIMARY KEY (id),
    CONSTRAINT FK_lealconf_owner        FOREIGN KEY (id_owner)
                                        REFERENCES  owner(id_owner),
    CONSTRAINT FK_lealconf_sucursal     FOREIGN KEY (id_sucursal)
                                        REFERENCES  sucursal(id_sucursal),
    CONSTRAINT CK_lealconf_tipo         CHECK       (tipo IN (
                                            'puntos', 'descuento_porcentaje'))
);
GO

-- ============================================================
--  2. LEALTAD_COMENSAL
--  Saldo de puntos de un comensal por programa (owner).
--  Los puntos son consolidados por marca, no por sucursal.
--  UNIQUE (id_comensal, id_owner) — un saldo por marca.
-- ============================================================
CREATE TABLE lealtad_comensal (
    id                  UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_comensal         UNIQUEIDENTIFIER    NOT NULL,
    id_owner            UNIQUEIDENTIFIER    NOT NULL,
    puntos_acumulados   INT                 NOT NULL    DEFAULT 0,
    puntos_canjeados    INT                 NOT NULL    DEFAULT 0,
    puntos_disponibles  INT                 NOT NULL    DEFAULT 0,  -- acumulados - canjeados
    nivel               VARCHAR(10)         NULL,       -- bronce / plata / oro
    actualizado_en      DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_lealtad_comensal          PRIMARY KEY (id),
    CONSTRAINT UQ_lealcom_comensal_owner    UNIQUE      (id_comensal, id_owner),
    CONSTRAINT FK_lealcom_comensal          FOREIGN KEY (id_comensal)
                                            REFERENCES  comensal(id_comensal),
    CONSTRAINT FK_lealcom_owner             FOREIGN KEY (id_owner)
                                            REFERENCES  owner(id_owner),
    CONSTRAINT CK_lealcom_nivel             CHECK       (nivel IN ('bronce', 'plata', 'oro'))
);
GO

-- ============================================================
--  3. LEALTAD_TRANSACCION
--  Cada movimiento de puntos — acumulación, canje,
--  ajuste o vencimiento.
-- ============================================================
CREATE TABLE lealtad_transaccion (
    id                      UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_lealtad_comensal     UNIQUEIDENTIFIER    NOT NULL,
    id_comanda              UNIQUEIDENTIFIER    NULL,       -- Origen de la transacción
    tipo                    VARCHAR(15)         NOT NULL,
    puntos                  INT                 NOT NULL,   -- Positivo=suma, negativo=resta
    descripcion             TEXT                NULL,
    creado_en               DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_lealtad_transaccion       PRIMARY KEY (id),
    CONSTRAINT FK_lealtrans_leal_comensal   FOREIGN KEY (id_lealtad_comensal)
                                            REFERENCES  lealtad_comensal(id),
    CONSTRAINT FK_lealtrans_comanda         FOREIGN KEY (id_comanda)
                                            REFERENCES  comanda(id_comanda),
    CONSTRAINT CK_lealtrans_tipo            CHECK       (tipo IN (
                                                'acumulacion', 'canje',
                                                'ajuste', 'vencimiento'))
);
GO
