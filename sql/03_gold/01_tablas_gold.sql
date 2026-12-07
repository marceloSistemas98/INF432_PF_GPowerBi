USE DW_ExportacionesBO;
GO
IF OBJECT_ID(N'gold.dim_fecha', N'U') IS NULL
CREATE TABLE gold.dim_fecha (
    fecha_key INT NOT NULL CONSTRAINT PK_dim_fecha PRIMARY KEY,
    fecha DATE NULL, anio SMALLINT NULL, semestre TINYINT NULL, trimestre TINYINT NULL,
    mes TINYINT NULL, nombre_mes NVARCHAR(12) NULL, anio_mes CHAR(7) NULL, dia TINYINT NULL,
    es_inicio_mes BIT NULL);
IF OBJECT_ID(N'gold.dim_producto', N'U') IS NULL
CREATE TABLE gold.dim_producto (
    producto_key INT IDENTITY(1,1) CONSTRAINT PK_dim_producto PRIMARY KEY,
    nandina CHAR(10) NOT NULL CONSTRAINT UQ_dim_producto UNIQUE,
    producto NVARCHAR(400) NOT NULL, capitulo CHAR(2) NULL, desc_capitulo NVARCHAR(400) NULL,
    seccion CHAR(2) NULL, desc_seccion NVARCHAR(400) NULL, gce3 VARCHAR(10) NULL, desc_gce3 NVARCHAR(200) NULL,
    actividad NVARCHAR(200) NULL, producto_tnt NVARCHAR(100) NULL, tipo_producto NVARCHAR(50) NULL,
    fecha_actualizacion DATETIME2(0) NOT NULL DEFAULT SYSDATETIME());
IF OBJECT_ID(N'gold.dim_pais', N'U') IS NULL
CREATE TABLE gold.dim_pais (
    pais_key INT IDENTITY(1,1) CONSTRAINT PK_dim_pais PRIMARY KEY,
    codigo_pais_ine INT NOT NULL, pais NVARCHAR(150) NOT NULL, iso3 CHAR(3) NULL,
    region NVARCHAR(60) NULL, subregion NVARCHAR(100) NULL, continente CHAR(2) NULL,
    bloque_comercial NVARCHAR(200) NULL,
    fecha_inicio DATE NOT NULL, fecha_fin DATE NOT NULL, es_actual BIT NOT NULL,
    CONSTRAINT UQ_dim_pais UNIQUE (codigo_pais_ine, fecha_inicio));
IF OBJECT_ID(N'gold.dim_departamento', N'U') IS NULL
CREATE TABLE gold.dim_departamento (
    departamento_key INT IDENTITY(1,1) CONSTRAINT PK_dim_departamento PRIMARY KEY,
    codigo_departamento TINYINT NOT NULL CONSTRAINT UQ_dim_departamento UNIQUE,
    departamento NVARCHAR(30) NOT NULL, macroregion NVARCHAR(20) NULL);
IF OBJECT_ID(N'gold.dim_transporte', N'U') IS NULL
CREATE TABLE gold.dim_transporte (
    transporte_key INT IDENTITY(1,1) CONSTRAINT PK_dim_transporte PRIMARY KEY,
    codigo_medio TINYINT NOT NULL, medio NVARCHAR(60) NOT NULL, codigo_via VARCHAR(10) NOT NULL, via NVARCHAR(150) NOT NULL,
    CONSTRAINT UQ_dim_transporte UNIQUE (codigo_medio, codigo_via));
IF OBJECT_ID(N'gold.dim_aduana', N'U') IS NULL
CREATE TABLE gold.dim_aduana (
    aduana_key INT IDENTITY(1,1) CONSTRAINT PK_dim_aduana PRIMARY KEY,
    codigo_aduana INT NOT NULL CONSTRAINT UQ_dim_aduana UNIQUE, aduana NVARCHAR(150) NOT NULL);
IF OBJECT_ID(N'gold.dim_flujo', N'U') IS NULL
CREATE TABLE gold.dim_flujo (
    flujo_key INT IDENTITY(1,1) CONSTRAINT PK_dim_flujo PRIMARY KEY,
    codigo_flujo TINYINT NOT NULL CONSTRAINT UQ_dim_flujo UNIQUE, flujo NVARCHAR(30) NOT NULL);
GO
IF OBJECT_ID(N'gold.fact_exportacion', N'U') IS NULL
CREATE TABLE gold.fact_exportacion (
    exportacion_key BIGINT IDENTITY(1,1) CONSTRAINT PK_fact_exportacion PRIMARY KEY,
    fecha_key INT NOT NULL CONSTRAINT FK_fexp_fecha REFERENCES gold.dim_fecha(fecha_key),
    producto_key INT NOT NULL CONSTRAINT FK_fexp_producto REFERENCES gold.dim_producto(producto_key),
    pais_key INT NOT NULL CONSTRAINT FK_fexp_pais REFERENCES gold.dim_pais(pais_key),
    departamento_key INT NOT NULL CONSTRAINT FK_fexp_depto REFERENCES gold.dim_departamento(departamento_key),
    transporte_key INT NOT NULL CONSTRAINT FK_fexp_transp REFERENCES gold.dim_transporte(transporte_key),
    aduana_key INT NOT NULL CONSTRAINT FK_fexp_aduana REFERENCES gold.dim_aduana(aduana_key),
    flujo_key INT NOT NULL CONSTRAINT FK_fexp_flujo REFERENCES gold.dim_flujo(flujo_key),
    valor_fob_usd DECIMAL(19,2) NOT NULL, kilos_netos DECIMAL(19,2) NOT NULL, kilos_brutos DECIMAL(19,2) NULL,
    registros_origen INT NOT NULL,
    CONSTRAINT UQ_fact_exportacion UNIQUE (fecha_key, producto_key, pais_key, departamento_key, transporte_key, aduana_key, flujo_key));
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fexp_fecha')
    CREATE INDEX IX_fexp_fecha    ON gold.fact_exportacion (fecha_key) INCLUDE (valor_fob_usd, kilos_netos);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fexp_producto')
    CREATE INDEX IX_fexp_producto ON gold.fact_exportacion (producto_key) INCLUDE (valor_fob_usd, kilos_netos);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fexp_pais')
    CREATE INDEX IX_fexp_pais     ON gold.fact_exportacion (pais_key) INCLUDE (valor_fob_usd, kilos_netos);
GO
IF NOT EXISTS (SELECT 1 FROM gold.dim_fecha WHERE fecha_key = -1)
    INSERT INTO gold.dim_fecha (fecha_key, nombre_mes, anio_mes) VALUES (-1, N'Desconocido', 'N/D');
SET IDENTITY_INSERT gold.dim_producto ON;
IF NOT EXISTS (SELECT 1 FROM gold.dim_producto WHERE producto_key = -1)
    INSERT INTO gold.dim_producto (producto_key, nandina, producto) VALUES (-1, '0000000000', N'Desconocido');
SET IDENTITY_INSERT gold.dim_producto OFF;
SET IDENTITY_INSERT gold.dim_pais ON;
IF NOT EXISTS (SELECT 1 FROM gold.dim_pais WHERE pais_key = -1)
    INSERT INTO gold.dim_pais (pais_key, codigo_pais_ine, pais, fecha_inicio, fecha_fin, es_actual)
    VALUES (-1, -1, N'Desconocido', '1900-01-01', '9999-12-31', 1);
SET IDENTITY_INSERT gold.dim_pais OFF;
SET IDENTITY_INSERT gold.dim_departamento ON;
IF NOT EXISTS (SELECT 1 FROM gold.dim_departamento WHERE departamento_key = -1)
    INSERT INTO gold.dim_departamento (departamento_key, codigo_departamento, departamento) VALUES (-1, 0, N'Desconocido');
SET IDENTITY_INSERT gold.dim_departamento OFF;
SET IDENTITY_INSERT gold.dim_transporte ON;
IF NOT EXISTS (SELECT 1 FROM gold.dim_transporte WHERE transporte_key = -1)
    INSERT INTO gold.dim_transporte (transporte_key, codigo_medio, medio, codigo_via, via) VALUES (-1, 0, N'Desconocido', '0', N'Desconocida');
SET IDENTITY_INSERT gold.dim_transporte OFF;
SET IDENTITY_INSERT gold.dim_aduana ON;
IF NOT EXISTS (SELECT 1 FROM gold.dim_aduana WHERE aduana_key = -1)
    INSERT INTO gold.dim_aduana (aduana_key, codigo_aduana, aduana) VALUES (-1, 0, N'No informada (2017-2018)');
SET IDENTITY_INSERT gold.dim_aduana OFF;
SET IDENTITY_INSERT gold.dim_flujo ON;
IF NOT EXISTS (SELECT 1 FROM gold.dim_flujo WHERE flujo_key = -1)
    INSERT INTO gold.dim_flujo (flujo_key, codigo_flujo, flujo) VALUES (-1, 0, N'Desconocido');
SET IDENTITY_INSERT gold.dim_flujo OFF;
GO
SELECT TABLE_NAME AS tabla, COUNT(*) AS columnas FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'gold' GROUP BY TABLE_NAME;