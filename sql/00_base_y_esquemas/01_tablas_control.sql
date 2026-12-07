USE DW_ExportacionesBO;
GO
IF OBJECT_ID(N'control.carga', N'U') IS NULL
CREATE TABLE control.carga (
    id_carga      INT IDENTITY(1,1) PRIMARY KEY,
    capa          VARCHAR(10)  NOT NULL,
    procedimiento SYSNAME      NOT NULL,
    fecha_inicio  DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    fecha_fin     DATETIME2(0) NULL,
    estado        VARCHAR(10)  NOT NULL DEFAULT 'EN CURSO',
    usuario       SYSNAME      NOT NULL DEFAULT SUSER_SNAME(),
    mensaje       NVARCHAR(4000) NULL);
GO
IF OBJECT_ID(N'control.carga_detalle', N'U') IS NULL
CREATE TABLE control.carga_detalle (
    id_detalle         INT IDENTITY(1,1) PRIMARY KEY,
    id_carga           INT NOT NULL REFERENCES control.carga(id_carga),
    tabla_origen       NVARCHAR(200) NOT NULL,
    tabla_destino      NVARCHAR(200) NOT NULL,
    filas_leidas       INT NOT NULL DEFAULT 0,
    filas_rechazadas   INT NOT NULL DEFAULT 0,
    filas_insertadas   INT NOT NULL DEFAULT 0,
    filas_actualizadas INT NOT NULL DEFAULT 0,
    medida_control     NVARCHAR(100) NULL,
    suma_origen        DECIMAL(19,2) NULL,
    suma_rechazada     DECIMAL(19,2) NULL,
    suma_destino       DECIMAL(19,2) NULL,
    diferencia AS (ISNULL(suma_origen,0) - ISNULL(suma_rechazada,0) - ISNULL(suma_destino,0)),
    fecha_registro     DATETIME2(0) NOT NULL DEFAULT SYSDATETIME());
GO
IF OBJECT_ID(N'control.rechazo', N'U') IS NULL
CREATE TABLE control.rechazo (
    id_rechazo      BIGINT IDENTITY(1,1) PRIMARY KEY,
    id_carga        INT NOT NULL REFERENCES control.carga(id_carga),
    tabla_origen    NVARCHAR(200) NOT NULL,
    id_fila_origen  INT NULL,
    codigo_regla    VARCHAR(10) NOT NULL,
    descripcion     NVARCHAR(300) NOT NULL,
    valor_observado NVARCHAR(400) NULL,
    fecha_registro  DATETIME2(0) NOT NULL DEFAULT SYSDATETIME());
GO
CREATE OR ALTER PROCEDURE control.usp_iniciar_carga
    @capa VARCHAR(10), @procedimiento SYSNAME, @id_carga INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO control.carga (capa, procedimiento) VALUES (@capa, @procedimiento);
    SET @id_carga = SCOPE_IDENTITY();
END;
GO
CREATE OR ALTER PROCEDURE control.usp_finalizar_carga
    @id_carga INT, @estado VARCHAR(10), @mensaje NVARCHAR(4000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE control.carga SET fecha_fin = SYSDATETIME(), estado = @estado, mensaje = @mensaje
    WHERE id_carga = @id_carga;
END;
GO
SELECT s.name + '.' + o.name AS objeto, o.type_desc AS tipo
FROM sys.objects o JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = 'control' AND o.type IN ('U','P');