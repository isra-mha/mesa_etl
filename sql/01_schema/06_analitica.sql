-- ============================================================
--  Mesa · Módulo de Analítica
--  Tablas: reporte_diario, rentabilidad_item, analisis_merma,
--          ltv_comensal, desempeno_mesero
--  Ejecutar contra la base de datos [mesa]
--  Requiere: todos los módulos anteriores ejecutados
--  Nivel: Brasa
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. REPORTE_DIARIO
--  Snapshot diario precalculado para dashboards rápidos.
--  Evita consultas pesadas en tiempo real.
--  Historia 3: hora pico vs hora más rentable.
-- ============================================================
CREATE TABLE reporte_diario (
    id                      UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_sucursal             UNIQUEIDENTIFIER    NOT NULL,
    fecha                   DATE                NOT NULL,
    total_ventas            DECIMAL(12,2)       NOT NULL    DEFAULT 0,
    total_comandas          INT                 NOT NULL    DEFAULT 0,
    ticket_promedio         DECIMAL(10,2)       NOT NULL    DEFAULT 0,
    comensales_nuevos       INT                 NOT NULL    DEFAULT 0,
    comensales_recurrentes  INT                 NOT NULL    DEFAULT 0,
    hora_pico               SMALLINT            NULL,       -- Hora con más comandas (0-23)
    hora_mas_rentable       SMALLINT            NULL,       -- Hora con mayor margen real
    nps_promedio            DECIMAL(4,2)        NULL,       -- Si encuesta habilitada

    CONSTRAINT PK_reporte_diario            PRIMARY KEY (id),
    CONSTRAINT UQ_reporte_diario_suc_fecha  UNIQUE      (id_sucursal, fecha),
    CONSTRAINT FK_repdia_sucursal           FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal),
    CONSTRAINT CK_repdia_hora_pico          CHECK       (hora_pico BETWEEN 0 AND 23),
    CONSTRAINT CK_repdia_hora_rentable      CHECK       (hora_mas_rentable BETWEEN 0 AND 23)
);
GO

-- ============================================================
--  2. RENTABILIDAD_ITEM
--  Margen real por platillo por periodo.
--  Base de la matriz Kasavana-Smith.
--  Historia 1: el platillo estrella que no es tan estrella.
-- ============================================================
CREATE TABLE rentabilidad_item (
    id                      UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_menu_item            UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal             UNIQUEIDENTIFIER    NOT NULL,
    periodo_inicio          DATE                NOT NULL,
    periodo_fin             DATE                NOT NULL,
    unidades_vendidas       INT                 NOT NULL    DEFAULT 0,
    ingreso_total           DECIMAL(12,2)       NOT NULL    DEFAULT 0,
    costo_total_insumos     DECIMAL(12,2)       NOT NULL    DEFAULT 0,  -- receta × ventas
    margen_real             DECIMAL(10,2)       NOT NULL    DEFAULT 0,  -- ingreso - costo
    margen_porcentaje       DECIMAL(5,2)        NOT NULL    DEFAULT 0,
    cuadrante_kasavana      VARCHAR(10)         NULL,       -- estrella/vaca/puzzle/perro

    CONSTRAINT PK_rentabilidad_item         PRIMARY KEY (id),
    CONSTRAINT FK_rentitem_menu_item        FOREIGN KEY (id_menu_item)
                                            REFERENCES  menu_item(id_menu_item),
    CONSTRAINT FK_rentitem_sucursal         FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal),
    CONSTRAINT CK_rentitem_kasavana         CHECK       (cuadrante_kasavana IN (
                                                'estrella', 'vaca', 'puzzle', 'perro')),
    CONSTRAINT CK_rentitem_periodo          CHECK       (periodo_fin >= periodo_inicio)
);
GO

-- ============================================================
--  3. ANALISIS_MERMA
--  Fuga de inventario: consumo esperado vs real en pesos.
--  Historia 2: el dinero que se evapora.
-- ============================================================
CREATE TABLE analisis_merma (
    id                  UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_ingrediente      UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal         UNIQUEIDENTIFIER    NOT NULL,
    periodo_inicio      DATE                NOT NULL,
    periodo_fin         DATE                NOT NULL,
    consumo_esperado    DECIMAL(12,3)       NOT NULL    DEFAULT 0,  -- ventas × receta
    consumo_real        DECIMAL(12,3)       NOT NULL    DEFAULT 0,  -- diferencia de inventario
    diferencia          DECIMAL(12,3)       NOT NULL    DEFAULT 0,  -- real - esperado
    fuga_pesos          DECIMAL(12,2)       NOT NULL    DEFAULT 0,  -- diferencia × costo_unitario

    CONSTRAINT PK_analisis_merma        PRIMARY KEY (id),
    CONSTRAINT FK_merma_ingrediente     FOREIGN KEY (id_ingrediente)
                                        REFERENCES  ingrediente(id_ingrediente),
    CONSTRAINT FK_merma_sucursal        FOREIGN KEY (id_sucursal)
                                        REFERENCES  sucursal(id_sucursal),
    CONSTRAINT CK_merma_periodo         CHECK       (periodo_fin >= periodo_inicio)
);
GO

-- ============================================================
--  4. LTV_COMENSAL
--  Valor de vida del cliente por owner.
--  Proyección a 12 meses basada en comportamiento real.
--  Historia 4: el comensal que vale más de lo que parece.
-- ============================================================
CREATE TABLE ltv_comensal (
    id                  UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_comensal         UNIQUEIDENTIFIER    NOT NULL,
    id_owner            UNIQUEIDENTIFIER    NOT NULL,
    total_gastado       DECIMAL(12,2)       NOT NULL    DEFAULT 0,
    num_visitas         INT                 NOT NULL    DEFAULT 0,
    ticket_promedio     DECIMAL(10,2)       NOT NULL    DEFAULT 0,
    margen_promedio     DECIMAL(5,2)        NULL,       -- Basado en platillos pedidos
    frecuencia_dias     DECIMAL(8,2)        NULL,       -- Promedio de días entre visitas
    ltv_estimado        DECIMAL(12,2)       NULL,       -- Proyección a 12 meses
    segmento            VARCHAR(10)         NULL,       -- alto / medio / bajo
    calculado_en        DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_ltv_comensal          PRIMARY KEY (id),
    CONSTRAINT UQ_ltv_comensal_owner    UNIQUE      (id_comensal, id_owner),
    CONSTRAINT FK_ltv_comensal          FOREIGN KEY (id_comensal)
                                        REFERENCES  comensal(id_comensal),
    CONSTRAINT FK_ltv_owner             FOREIGN KEY (id_owner)
                                        REFERENCES  owner(id_owner),
    CONSTRAINT CK_ltv_segmento          CHECK       (segmento IN ('alto', 'medio', 'bajo'))
);
GO

-- ============================================================
--  5. DESEMPENO_MESERO
--  Métricas de mesero por turno.
--  Ticket promedio vs rentabilidad de lo que confirma.
--  Historia 5: el mesero que más vende vs el que más gana.
-- ============================================================
CREATE TABLE desempeno_mesero (
    id                          UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_usuario                  UNIQUEIDENTIFIER    NOT NULL,
    id_instancia                UNIQUEIDENTIFIER    NOT NULL,
    comandas_atendidas          INT                 NOT NULL    DEFAULT 0,
    ticket_promedio             DECIMAL(10,2)       NOT NULL    DEFAULT 0,
    margen_promedio_items       DECIMAL(5,2)        NULL,       -- Margen de lo que confirma
    tiempo_prom_confirmacion    INT                 NULL,       -- Segundos entre pedido y confirmación
    alertas_generadas           INT                 NOT NULL    DEFAULT 0,

    CONSTRAINT PK_desempeno_mesero          PRIMARY KEY (id),
    CONSTRAINT UQ_desempeno_usuario_turno   UNIQUE      (id_usuario, id_instancia),
    CONSTRAINT FK_desmes_usuario            FOREIGN KEY (id_usuario)
                                            REFERENCES  usuario(id_usuario),
    CONSTRAINT FK_desmes_instancia          FOREIGN KEY (id_instancia)
                                            REFERENCES  turno_instancia(id_instancia)
);
GO
