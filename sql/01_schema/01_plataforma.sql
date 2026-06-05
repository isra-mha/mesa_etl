-- ============================================================
--  Mesa · Módulo de Plataforma
--  Tablas: plan, owner, sucursal, usuario, usuario_sucursal,
--          turno, turno_instancia, turno_usuario
--  Ejecutar contra la base de datos [mesa]
-- ============================================================

USE mesa;
GO

-- ============================================================
--  1. PLANES
--  Definición de los tres niveles de producto
--  1=Fuego, 2=Sazón, 3=Brasa
-- ============================================================
CREATE TABLE planes (
    id_plan         SMALLINT        NOT NULL,
    nombre          VARCHAR(20)     NOT NULL,
    max_sucursales  SMALLINT        NULL,       -- NULL = ilimitado (Brasa)
    max_mesas       SMALLINT        NULL,
    max_usuarios    SMALLINT        NULL,
    precio_mensual  DECIMAL(10,2)   NOT NULL,
    precio_anual    DECIMAL(10,2)   NOT NULL,
    activo          BIT             NOT NULL    DEFAULT 1,

    CONSTRAINT PK_plan          PRIMARY KEY (id_plan),
    CONSTRAINT UQ_plan_nombre   UNIQUE      (nombre)
);
GO

-- ============================================================
--  2. OWNER
--  Dueño de una o más sucursales — cliente del SaaS
-- ============================================================
CREATE TABLE owner (
    id_owner            UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_plan             SMALLINT            NOT NULL,
    nombre_empresa      VARCHAR(120)        NOT NULL,
    rfc                 VARCHAR(13)         NULL,
    email_contacto      VARCHAR(180)        NOT NULL,
    telefono            VARCHAR(20)         NULL,
    suscripcion_activa  BIT                 NOT NULL    DEFAULT 1,
    modalidad_pago      VARCHAR(10)         NOT NULL,   -- mensual / anual
    fecha_renovacion    DATE                NULL,
    fecha_alta          DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_owner             PRIMARY KEY (id_owner),
    CONSTRAINT UQ_owner_rfc         UNIQUE      (rfc),
    CONSTRAINT UQ_owner_email       UNIQUE      (email_contacto),
    CONSTRAINT FK_owner_plan        FOREIGN KEY (id_plan)
                                    REFERENCES  planes(id_plan),
    CONSTRAINT CK_owner_modalidad   CHECK       (modalidad_pago IN ('mensual', 'anual'))
);
GO

-- ============================================================
--  3. SUCURSAL
--  Cada local físico. Un owner puede tener N sucursales (Brasa)
-- ============================================================
CREATE TABLE sucursal (
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_owner        UNIQUEIDENTIFIER    NOT NULL,
    nombre          VARCHAR(120)        NOT NULL,
    direccion       TEXT                NULL,
    ciudad          VARCHAR(80)         NULL,
    telefono        VARCHAR(20)         NULL,
    activa          BIT                 NOT NULL    DEFAULT 1,
    zona_horaria    VARCHAR(50)         NOT NULL,   -- ej. 'America/Mexico_City'
    created_at      DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_sucursal          PRIMARY KEY (id_sucursal),
    CONSTRAINT FK_sucursal_owner    FOREIGN KEY (id_owner)
                                    REFERENCES  owner(id_owner)
);
GO

-- ============================================================
--  4. USUARIO
--  Todos los perfiles del staff
-- ============================================================
CREATE TABLE usuario (
    id_usuario      UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_owner        UNIQUEIDENTIFIER    NOT NULL,
    nombre          VARCHAR(120)        NOT NULL,
    email           VARCHAR(180)        NOT NULL,
    password_hash   TEXT                NOT NULL,
    rol             VARCHAR(20)         NOT NULL,
    activo          BIT                 NOT NULL    DEFAULT 1,
    created_at      DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_usuario           PRIMARY KEY (id_usuario),
    CONSTRAINT UQ_usuario_email     UNIQUE      (email),
    CONSTRAINT FK_usuario_owner     FOREIGN KEY (id_owner)
                                    REFERENCES  owner(id_owner),
    CONSTRAINT CK_usuario_rol       CHECK       (rol IN (
                                        'admin_sys', 'owner', 'gerente',
                                        'mesero', 'cajero', 'cocina'))
);
GO

-- ============================================================
--  5. USUARIO_SUCURSAL
--  Relación M:N — un usuario puede rotar entre sucursales
-- ============================================================
CREATE TABLE usuario_sucursal (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_usuario      UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    fecha_inicio    DATE                NOT NULL,
    fecha_fin       DATE                NULL,       -- NULL = asignación vigente
    es_principal    BIT                 NOT NULL    DEFAULT 0,

    CONSTRAINT PK_usuario_sucursal          PRIMARY KEY (id),
    CONSTRAINT FK_usucsuc_usuario           FOREIGN KEY (id_usuario)
                                            REFERENCES  usuario(id_usuario),
    CONSTRAINT FK_usucsuc_sucursal          FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal)
);
GO

-- ============================================================
--  6. TURNO
--  Definición de turnos por sucursal
-- ============================================================
CREATE TABLE turno (
    id_turno        UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    nombre          VARCHAR(40)         NOT NULL,   -- Matutino / Vespertino / Nocturno
    hora_inicio     TIME                NOT NULL,
    hora_fin        TIME                NOT NULL,
    activo          BIT                 NOT NULL    DEFAULT 1,

    CONSTRAINT PK_turno             PRIMARY KEY (id_turno),
    CONSTRAINT FK_turno_sucursal    FOREIGN KEY (id_sucursal)
                                    REFERENCES  sucursal(id_sucursal)
);
GO

-- ============================================================
--  7. TURNO_INSTANCIA
--  Cada vez que se abre un turno real en un día específico
-- ============================================================
CREATE TABLE turno_instancia (
    id_instancia    UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_turno        UNIQUEIDENTIFIER    NOT NULL,
    id_sucursal     UNIQUEIDENTIFIER    NOT NULL,
    fecha           DATE                NOT NULL,
    abierto_por     UNIQUEIDENTIFIER    NOT NULL,
    cerrado_por     UNIQUEIDENTIFIER    NULL,
    hora_apertura   DATETIMEOFFSET      NOT NULL    DEFAULT SYSDATETIMEOFFSET(),
    hora_cierre     DATETIMEOFFSET      NULL,       -- NULL si sigue abierto
    estado          VARCHAR(10)         NOT NULL    DEFAULT 'abierto',

    CONSTRAINT PK_turno_instancia           PRIMARY KEY (id_instancia),
    CONSTRAINT FK_tins_turno                FOREIGN KEY (id_turno)
                                            REFERENCES  turno(id_turno),
    CONSTRAINT FK_tins_sucursal             FOREIGN KEY (id_sucursal)
                                            REFERENCES  sucursal(id_sucursal),
    CONSTRAINT FK_tins_abierto_por          FOREIGN KEY (abierto_por)
                                            REFERENCES  usuario(id_usuario),
    CONSTRAINT FK_tins_cerrado_por          FOREIGN KEY (cerrado_por)
                                            REFERENCES  usuario(id_usuario),
    CONSTRAINT CK_turno_instancia_estado    CHECK       (estado IN ('abierto', 'cerrado'))
);
GO

-- ============================================================
--  8. TURNO_USUARIO
--  Qué usuarios trabajaron en cada instancia de turno
--  Nota: candidata a revisar — info puede derivarse de
--        turno_instancia + usuario_sucursal
-- ============================================================
CREATE TABLE turno_usuario (
    id              UNIQUEIDENTIFIER    NOT NULL    DEFAULT NEWID(),
    id_instancia    UNIQUEIDENTIFIER    NOT NULL,
    id_usuario      UNIQUEIDENTIFIER    NOT NULL,
    hora_entrada    DATETIMEOFFSET      NOT NULL,
    hora_salida     DATETIMEOFFSET      NULL,

    CONSTRAINT PK_turno_usuario         PRIMARY KEY (id),
    CONSTRAINT FK_tusuario_instancia    FOREIGN KEY (id_instancia)
                                        REFERENCES  turno_instancia(id_instancia),
    CONSTRAINT FK_tusuario_usuario      FOREIGN KEY (id_usuario)
                                        REFERENCES  usuario(id_usuario)
);
GO