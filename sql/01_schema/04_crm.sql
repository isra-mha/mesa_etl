-- ============================================================
--  Mesa · Módulo de CRM
--  Tablas: comensal, comensal_visita, comensal_recordatorio,
--          config_notificacion, campana_whatsapp,
--          campana_envio, encuesta_respuesta
--  Ejecutar contra la base de datos [mesa]
--  Requiere: 01_plataforma.sql, 02_operacion.sql,
--            03_menu.sql ejecutados previamente
--  Nivel: Sazón
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. COMENSAL
--  Perfil global del cliente.
--  Su identidad y preferencias viajan entre sucursales.
-- ============================================================
CREATE TABLE comensal (
    id_comensal         UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    nombre              VARCHAR(120)        NOT NULL,
    whatsapp            VARCHAR(20)         NOT NULL,   -- Identificador único de login
    email               VARCHAR(180)        NULL,
    genero              VARCHAR(20)         NULL,
    fecha_nacimiento    DATE                NULL,
    autoriza_whatsapp   BIT                 NOT NULL    DEFAULT 0,  -- Consentimiento LFPDPPP
    perfil_completo     BIT                 NOT NULL    DEFAULT 0,  -- false = solo nombre+WhatsApp
    created_at          DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    ultima_visita       DATETIMEOFFSET      NULL,       -- Desnormalizado para consultas rápidas

    CONSTRAINT PK_comensal              PRIMARY KEY (id_comensal),
    CONSTRAINT UQ_comensal_whatsapp     UNIQUE      (whatsapp),
    CONSTRAINT UQ_comensal_email        UNIQUE      (email),
    CONSTRAINT CK_comensal_genero       CHECK       (genero IN (
                                            'm', 'f', 'nb', 'prefiero_no_decir'))
);
GO

-- ============================================================
--  FK PENDIENTE: comanda → comensal
--  Se agrega aquí porque comensal ya existe
-- ============================================================
ALTER TABLE comanda
    ADD CONSTRAINT FK_comanda_comensal
        FOREIGN KEY (id_comensal)
        REFERENCES  comensal(id_comensal);
GO

-- ============================================================
--  2. COMENSAL_VISITA
--  Cada visita registrada de un comensal a una sucursal.
-- ============================================================
CREATE TABLE comensal_visita (
    id_visita       UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_comensal     UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    id_comanda      UNIQUEIDENTIFIER    NOT NULL,
    visitado_en     DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    total_gastado   DECIMAL(10,2)       NULL,       -- Desnormalizado para LTV rápido

    CONSTRAINT PK_comensal_visita           PRIMARY KEY (id_visita),
    CONSTRAINT FK_comvis_comensal           FOREIGN KEY (id_comensal)
                                            REFERENCES  comensal(id_comensal),
    CONSTRAINT FK_comvis_sucursal           FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal),
    CONSTRAINT FK_comvis_comanda            FOREIGN KEY (id_comanda)
                                            REFERENCES  comanda(id_comanda)
);
GO

-- ============================================================
--  3. COMENSAL_RECORDATORIO
--  Control de envío de recordatorio para completar perfil.
--  Nota: candidata a revisar — lógica puede delegarse al API
--        con flag perfil_completo en comensal.
-- ============================================================
CREATE TABLE comensal_recordatorio (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_comensal     UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    enviado_en      DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    completado      BIT                 NOT NULL    DEFAULT 0,
    completado_en   DATETIMEOFFSET      NULL,

    CONSTRAINT PK_comensal_recordatorio     PRIMARY KEY (id),
    CONSTRAINT FK_comrec_comensal           FOREIGN KEY (id_comensal)
                                            REFERENCES  comensal(id_comensal),
    CONSTRAINT FK_comrec_sucursal           FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal)
);
GO

-- ============================================================
--  4. CONFIG_NOTIFICACION
--  Configuración de timing de recordatorios por sucursal.
--  Una sola configuración por sucursal (UNIQUE en id_sucursal).
-- ============================================================
CREATE TABLE config_notificacion (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    tipo            VARCHAR(30)         NOT NULL,
    horas_post      SMALLINT            NULL,       -- Si tipo = horas_post_visita
    hora_envio      TIME                NULL,       -- Si tipo = mismo_dia o dia_siguiente
    activo          BIT                 NOT NULL    DEFAULT 1,

    CONSTRAINT PK_config_notificacion       PRIMARY KEY (id),
    CONSTRAINT UQ_confnot_sucursal          UNIQUE      (id_sucursal),
    CONSTRAINT FK_confnot_sucursal          FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal),
    CONSTRAINT CK_confnot_tipo              CHECK       (tipo IN (
                                                'horas_post_visita',
                                                'mismo_dia_hora',
                                                'dia_siguiente_hora'))
);
GO

-- ============================================================
--  5. CAMPANA_WHATSAPP
--  Campañas de marketing manual o sugeridas por el sistema.
-- ============================================================
CREATE TABLE campana_whatsapp (
    id_campana          UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_sucursal         UNIQUEIDENTIFIER    NOT NULL,
    nombre              VARCHAR(120)        NOT NULL,
    mensaje             TEXT                NOT NULL,
    tipo                VARCHAR(15)         NOT NULL,   -- manual / auto_sugerida
    segmento            NVARCHAR(MAX)       NULL,       -- JSON: filtros aplicados
    estado              VARCHAR(15)         NOT NULL    DEFAULT 'borrador',
    programada_para     DATETIMEOFFSET      NULL,
    enviada_en          DATETIMEOFFSET      NULL,
    creada_por          UNIQUEIDENTIFIER    NOT NULL,

    CONSTRAINT PK_campana_whatsapp          PRIMARY KEY (id_campana),
    CONSTRAINT FK_campana_sucursal          FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal),
    CONSTRAINT FK_campana_creada_por        FOREIGN KEY (creada_por)
                                            REFERENCES  usuario(id_usuario),
    CONSTRAINT CK_campana_tipo              CHECK       (tipo IN ('manual', 'auto_sugerida')),
    CONSTRAINT CK_campana_estado            CHECK       (estado IN (
                                                'borrador', 'programada',
                                                'enviada', 'cancelada'))
);
GO

-- ============================================================
--  6. CAMPANA_ENVIO
--  Registro individual de cada envío dentro de una campaña.
-- ============================================================
CREATE TABLE campana_envio (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_campana      UNIQUEIDENTIFIER    NOT NULL,
    id_comensal     UNIQUEIDENTIFIER    NOT NULL,
    estado          VARCHAR(15)         NOT NULL    DEFAULT 'enviado',
    enviado_en      DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_campana_envio             PRIMARY KEY (id),
    CONSTRAINT FK_campenv_campana           FOREIGN KEY (id_campana)
                                            REFERENCES  campana_whatsapp(id_campana),
    CONSTRAINT FK_campenv_comensal          FOREIGN KEY (id_comensal)
                                            REFERENCES  comensal(id_comensal),
    CONSTRAINT CK_campenv_estado            CHECK       (estado IN (
                                                'enviado', 'entregado',
                                                'leido', 'fallido'))
);
GO

-- ============================================================
--  7. ENCUESTA_RESPUESTA
--  Respuestas a encuesta post-visita NPS.
--  Habilitada opcionalmente por el owner.
-- ============================================================
CREATE TABLE encuesta_respuesta (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_comanda      UNIQUEIDENTIFIER    NOT NULL,
    id_comensal     UNIQUEIDENTIFIER    NOT NULL,
    nps             SMALLINT            NULL,       -- 0-10
    comentario      TEXT                NULL,
    respondida_en   DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_encuesta_respuesta        PRIMARY KEY (id),
    CONSTRAINT FK_encres_comanda            FOREIGN KEY (id_comanda)
                                            REFERENCES  comanda(id_comanda),
    CONSTRAINT FK_encres_comensal           FOREIGN KEY (id_comensal)
                                            REFERENCES  comensal(id_comensal),
    CONSTRAINT CK_encres_nps               CHECK       (nps BETWEEN 0 AND 10)
);
GO
