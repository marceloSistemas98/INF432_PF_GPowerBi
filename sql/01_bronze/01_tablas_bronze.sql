USE DW_ExportacionesBO;
GO
DROP VIEW  IF EXISTS bronze.vw_bulk_ine_exportaciones, bronze.vw_bulk_ine_control_archivo, bronze.vw_bulk_paises_iso;
DROP TABLE IF EXISTS bronze.ine_exportaciones, bronze.ine_control_archivo, bronze.paises_iso;
GO
CREATE TABLE bronze.ine_exportaciones (
    [ARCHIVO] NVARCHAR(1000), [HOJA] NVARCHAR(100), [FILA_EXCEL] NVARCHAR(100), [GESTION] NVARCHAR(100),
    [MES] NVARCHAR(100), [FLUJO] NVARCHAR(100), [NANDINA] NVARCHAR(100), [DESNAN] NVARCHAR(1000),
    [CAP] NVARCHAR(100), [DESCAP] NVARCHAR(1000), [SECC] NVARCHAR(100), [DESSEC] NVARCHAR(1000),
    [PAIS] NVARCHAR(100), [DESPAIS] NVARCHAR(1000), [AREA] NVARCHAR(100), [DESAREA] NVARCHAR(1000),
    [OTROS] NVARCHAR(1000), [MEDI] NVARCHAR(100), [DESMEDI] NVARCHAR(1000), [VIASAL] NVARCHAR(100),
    [DESVIA] NVARCHAR(1000), [DEPART] NVARCHAR(100), [DESDEP] NVARCHAR(1000), [CUCI3] NVARCHAR(100),
    [DESCUCI3] NVARCHAR(1000), [GCE3] NVARCHAR(100), [DESGCE3] NVARCHAR(1000), [CIIUR3] NVARCHAR(100),
    [DESCIIU3] NVARCHAR(1000), [CLACT] NVARCHAR(100), [CODACT2] NVARCHAR(100), [DESACT2] NVARCHAR(1000),
    [TNT] NVARCHAR(100), [DESTNT] NVARCHAR(1000), [CLTNT] NVARCHAR(100), [KILNET] NVARCHAR(100),
    [VALOR] NVARCHAR(100), [TCP] NVARCHAR(100), [KILBRU] NVARCHAR(100), [PFINO] NVARCHAR(100),
    [ADUDES] NVARCHAR(100), [DESADU] NVARCHAR(1000), [FINO] NVARCHAR(100), [VIASAL2] NVARCHAR(100),
    [DESVIA2] NVARCHAR(1000),
    id_carga INT NULL, fecha_carga DATETIME2(0) NOT NULL DEFAULT SYSDATETIME());
CREATE TABLE bronze.ine_control_archivo (
    [ARCHIVO] NVARCHAR(200), [FILAS] NVARCHAR(50), [SUMA_VALOR] NVARCHAR(50),
    id_carga INT NULL, fecha_carga DATETIME2(0) NOT NULL DEFAULT SYSDATETIME());
CREATE TABLE bronze.paises_iso (
    [FIFA] NVARCHAR(1000), [Dial] NVARCHAR(1000), [ISO3166-1-Alpha-3] NVARCHAR(1000),
    [MARC] NVARCHAR(1000), [is_independent] NVARCHAR(1000), [ISO3166-1-numeric] NVARCHAR(1000),
    [GAUL] NVARCHAR(1000), [FIPS] NVARCHAR(1000), [WMO] NVARCHAR(1000),
    [ISO3166-1-Alpha-2] NVARCHAR(1000), [ITU] NVARCHAR(1000), [IOC] NVARCHAR(1000),
    [DS] NVARCHAR(1000), [UNTERM Spanish Formal] NVARCHAR(1000), [Global Code] NVARCHAR(1000),
    [Intermediate Region Code] NVARCHAR(1000), [official_name_fr] NVARCHAR(1000), [UNTERM French Short] NVARCHAR(1000),
    [ISO4217-currency_name] NVARCHAR(1000), [UNTERM Russian Formal] NVARCHAR(1000), [UNTERM English Short] NVARCHAR(1000),
    [ISO4217-currency_alphabetic_code] NVARCHAR(1000), [Small Island Developing States (SIDS)] NVARCHAR(1000), [UNTERM Spanish Short] NVARCHAR(1000),
    [ISO4217-currency_numeric_code] NVARCHAR(1000), [UNTERM Chinese Formal] NVARCHAR(1000), [UNTERM French Formal] NVARCHAR(1000),
    [UNTERM Russian Short] NVARCHAR(1000), [M49] NVARCHAR(1000), [Sub-region Code] NVARCHAR(1000),
    [Region Code] NVARCHAR(1000), [official_name_ar] NVARCHAR(1000), [ISO4217-currency_minor_unit] NVARCHAR(1000),
    [UNTERM Arabic Formal] NVARCHAR(1000), [UNTERM Chinese Short] NVARCHAR(1000), [Land Locked Developing Countries (LLDC)] NVARCHAR(1000),
    [Intermediate Region Name] NVARCHAR(1000), [official_name_es] NVARCHAR(1000), [UNTERM English Formal] NVARCHAR(1000),
    [official_name_cn] NVARCHAR(1000), [official_name_en] NVARCHAR(1000), [ISO4217-currency_country_name] NVARCHAR(1000),
    [Least Developed Countries (LDC)] NVARCHAR(1000), [Region Name] NVARCHAR(1000), [UNTERM Arabic Short] NVARCHAR(1000),
    [Sub-region Name] NVARCHAR(1000), [official_name_ru] NVARCHAR(1000), [Global Name] NVARCHAR(1000),
    [Capital] NVARCHAR(1000), [Continent] NVARCHAR(1000), [TLD] NVARCHAR(1000),
    [Languages] NVARCHAR(1000), [Geoname ID] NVARCHAR(1000), [CLDR display name] NVARCHAR(1000),
    [EDGAR] NVARCHAR(1000), [wikidata_id] NVARCHAR(1000),
    id_carga INT NULL, fecha_carga DATETIME2(0) NOT NULL DEFAULT SYSDATETIME());
GO
CREATE VIEW bronze.vw_bulk_ine_exportaciones AS
SELECT [ARCHIVO], [HOJA], [FILA_EXCEL], [GESTION], [MES], [FLUJO], [NANDINA], [DESNAN],
       [CAP], [DESCAP], [SECC], [DESSEC], [PAIS], [DESPAIS], [AREA], [DESAREA],
       [OTROS], [MEDI], [DESMEDI], [VIASAL], [DESVIA], [DEPART], [DESDEP], [CUCI3],
       [DESCUCI3], [GCE3], [DESGCE3], [CIIUR3], [DESCIIU3], [CLACT], [CODACT2], [DESACT2],
       [TNT], [DESTNT], [CLTNT], [KILNET], [VALOR], [TCP], [KILBRU], [PFINO],
       [ADUDES], [DESADU], [FINO], [VIASAL2], [DESVIA2]
FROM bronze.ine_exportaciones;
GO
CREATE VIEW bronze.vw_bulk_ine_control_archivo AS
SELECT [ARCHIVO], [FILAS], [SUMA_VALOR] FROM bronze.ine_control_archivo;
GO
CREATE VIEW bronze.vw_bulk_paises_iso AS
SELECT [FIFA], [Dial], [ISO3166-1-Alpha-3], [MARC], [is_independent], [ISO3166-1-numeric],
       [GAUL], [FIPS], [WMO], [ISO3166-1-Alpha-2], [ITU], [IOC],
       [DS], [UNTERM Spanish Formal], [Global Code], [Intermediate Region Code], [official_name_fr], [UNTERM French Short],
       [ISO4217-currency_name], [UNTERM Russian Formal], [UNTERM English Short], [ISO4217-currency_alphabetic_code], [Small Island Developing States (SIDS)], [UNTERM Spanish Short],
       [ISO4217-currency_numeric_code], [UNTERM Chinese Formal], [UNTERM French Formal], [UNTERM Russian Short], [M49], [Sub-region Code],
       [Region Code], [official_name_ar], [ISO4217-currency_minor_unit], [UNTERM Arabic Formal], [UNTERM Chinese Short], [Land Locked Developing Countries (LLDC)],
       [Intermediate Region Name], [official_name_es], [UNTERM English Formal], [official_name_cn], [official_name_en], [ISO4217-currency_country_name],
       [Least Developed Countries (LDC)], [Region Name], [UNTERM Arabic Short], [Sub-region Name], [official_name_ru], [Global Name],
       [Capital], [Continent], [TLD], [Languages], [Geoname ID], [CLDR display name],
       [EDGAR], [wikidata_id]
FROM bronze.paises_iso;
GO
SELECT TABLE_NAME AS tabla, COUNT(*) AS columnas
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'bronze' AND TABLE_NAME NOT LIKE 'vw%'
GROUP BY TABLE_NAME;