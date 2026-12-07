
USE DW_ExportacionesBO;
GO
DROP TABLE IF EXISTS silver.exportacion, silver.correspondencia_pais, silver.pais_iso, silver.pais_ine_manual;
GO
CREATE TABLE silver.pais_iso (
    iso3 CHAR(3) NOT NULL PRIMARY KEY, iso2 CHAR(2) NULL, nombre_es NVARCHAR(150) NOT NULL,
    nombre_en NVARCHAR(150) NULL, region NVARCHAR(60) NULL, subregion NVARCHAR(100) NULL,
    continente CHAR(2) NULL, id_carga INT NOT NULL);
CREATE TABLE silver.pais_ine_manual (
    codigo_pais_ine INT NOT NULL PRIMARY KEY, iso3 CHAR(3) NULL, motivo NVARCHAR(200) NOT NULL);
INSERT INTO silver.pais_ine_manual VALUES
 (190,'KOR',N'Nombre INE "COREA (SUR). REPUBLICA DE"'),(249,'USA',N'ISO: Estados Unidos de América'),
 (628,'GBR',N'ISO: Reino Unido de Gran Bretaña e Irlanda del Norte'),(351,'HKG',N'ISO: China, RAE de Hong Kong'),
 (827,'TUR',N'ISO: Türkiye'),(245,'ESP',N'Letra dañada en el INE: ESPAÐA'),(676,'RUS',N'ISO: Federación de Rusia'),
 (850,'VEN',N'ISO: Venezuela (República Bolivariana de)'),(756,'ZAF',N'ISO: Sudáfrica'),(145,'CMR',N'ISO: Camerún'),
 (375,'IRL',N'Nombre INE "IRLANDA (EIRE)"'),(177,'COG',N'ISO: Congo'),(91,'BLR',N'ISO: Belarús'),
 (187,'PRK',N'ISO: República Popular Democrática de Corea'),(644,'CZE',N'ISO: Chequia'),(193,'CIV',N'ISO: Côte d''Ivoire'),
 (815,'TTO',N'ISO: Trinidad y Tabago'),(677,'SLB',N'ISO: Islas Salomón'),(770,'SUR',N'ISO: Suriname'),
 (369,'IRQ',N'ISO: Iraq'),(652,'BLM',N'ISO: Saint-Barthélemy'),(447,'MAC',N'ISO: China, RAE de Macao'),
 (780,'TZA',N'ISO: República Unida de Tanzanía'),(410,'KEN',N'ISO: Kenya'),(744,'SYR',N'ISO: República Árabe Siria'),
 (420,'LAO',N'ISO: República Democrática Popular Lao'),(788,'TLS',N'ISO: Timor-Leste'),(24,'ATA',N'ISO: Antártida'),
 (773,'SWZ',N'ISO: Eswatini'),(863,'VGB',N'ISO: Islas Vírgenes Británicas'),(496,'MDA',N'ISO: República de Moldova'),(855,'VNM',N'ISO: Viet Nam'),
 (990,NULL,N'Zona Franca de Bolivia: no es un país (miembro desconocido en Oro)'),
 (999,NULL,N'No declarado: país desconocido (miembro desconocido en Oro)');
CREATE TABLE silver.correspondencia_pais (
    codigo_pais_ine INT NOT NULL PRIMARY KEY, nombre_pais_ine NVARCHAR(150) NOT NULL,
    iso3 CHAR(3) NULL, metodo VARCHAR(10) NOT NULL);
CREATE TABLE silver.exportacion (
    id_exportacion INT IDENTITY(1,1) PRIMARY KEY,
    anio SMALLINT NOT NULL, mes TINYINT NOT NULL, fecha_mes DATE NOT NULL,
    codigo_flujo TINYINT NOT NULL, flujo NVARCHAR(30) NOT NULL,
    nandina CHAR(10) NOT NULL, desc_nandina NVARCHAR(400) NULL,
    capitulo CHAR(2) NULL, desc_capitulo NVARCHAR(400) NULL, seccion CHAR(2) NULL, desc_seccion NVARCHAR(400) NULL,
    cuci3 VARCHAR(10) NULL, desc_cuci3 NVARCHAR(400) NULL, gce3 VARCHAR(10) NULL, desc_gce3 NVARCHAR(200) NULL,
    ciiu3 VARCHAR(10) NULL, desc_ciiu3 NVARCHAR(400) NULL, codigo_actividad VARCHAR(10) NULL, actividad NVARCHAR(200) NULL,
    codigo_tnt VARCHAR(10) NULL, producto_tnt NVARCHAR(100) NULL, codigo_tipo TINYINT NULL, tipo_producto NVARCHAR(50) NULL,
    codigo_pais_ine INT NOT NULL, iso3 CHAR(3) NULL, codigo_area VARCHAR(10) NULL, area NVARCHAR(200) NULL,
    acuerdo NVARCHAR(200) NULL,
    codigo_medio TINYINT NOT NULL, medio NVARCHAR(60) NULL, codigo_via VARCHAR(10) NOT NULL, via NVARCHAR(150) NULL,
    codigo_departamento TINYINT NOT NULL, departamento NVARCHAR(30) NULL,
    codigo_aduana INT NULL, aduana NVARCHAR(150) NULL,
    kilos_netos DECIMAL(19,2) NOT NULL, kilos_brutos DECIMAL(19,2) NULL, valor_fob_usd DECIMAL(19,2) NOT NULL,
    filas_origen INT NOT NULL, id_carga INT NOT NULL);
GO
SELECT TABLE_NAME AS tabla, COUNT(*) AS columnas FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'silver' GROUP BY TABLE_NAME;

