USE DW_ExportacionesBO;
GO
IF OBJECT_ID(N'gold.dim_modelo', N'U') IS NULL
CREATE TABLE gold.dim_modelo (
    modelo_key INT IDENTITY(1,1) CONSTRAINT PK_dim_modelo PRIMARY KEY,
    codigo_modelo VARCHAR(40) NOT NULL CONSTRAINT UQ_dim_modelo UNIQUE,
    algoritmo NVARCHAR(60) NOT NULL, decision CHAR(2) NOT NULL, descripcion NVARCHAR(300) NULL,
    parametros NVARCHAR(1000) NULL, fecha_entrenamiento DATETIME2(0) NULL, es_elegido BIT NOT NULL DEFAULT 0);
IF OBJECT_ID(N'gold.fact_pronostico', N'U') IS NULL
CREATE TABLE gold.fact_pronostico (
    modelo_key INT NOT NULL CONSTRAINT FK_fpro_modelo REFERENCES gold.dim_modelo(modelo_key),
    fecha_key INT NOT NULL CONSTRAINT FK_fpro_fecha REFERENCES gold.dim_fecha(fecha_key),
    tipo_periodo NVARCHAR(15) NOT NULL,
    valor_real_usd DECIMAL(19,2) NULL, pronostico_usd DECIMAL(19,2) NULL,
    limite_inferior_usd DECIMAL(19,2) NULL, limite_superior_usd DECIMAL(19,2) NULL,
    CONSTRAINT PK_fact_pronostico PRIMARY KEY (modelo_key, fecha_key));
IF OBJECT_ID(N'gold.fact_metrica_modelo', N'U') IS NULL
CREATE TABLE gold.fact_metrica_modelo (
    modelo_key INT NOT NULL CONSTRAINT FK_fmet_modelo REFERENCES gold.dim_modelo(modelo_key),
    metrica NVARCHAR(40) NOT NULL, conjunto NVARCHAR(20) NOT NULL, valor DECIMAL(19,4) NULL,
    CONSTRAINT PK_fact_metrica_modelo PRIMARY KEY (modelo_key, metrica, conjunto));
IF OBJECT_ID(N'gold.fact_segmento_pais', N'U') IS NULL
CREATE TABLE gold.fact_segmento_pais (
    pais_key INT NOT NULL CONSTRAINT FK_fseg_pais REFERENCES gold.dim_pais(pais_key),
    modelo_key INT NOT NULL CONSTRAINT FK_fseg_modelo REFERENCES gold.dim_modelo(modelo_key),
    segmento TINYINT NOT NULL, nombre_segmento NVARCHAR(60) NOT NULL,
    fob_promedio_anual_usd DECIMAL(19,2) NULL, crecimiento_pct DECIMAL(9,2) NULL,
    volatilidad DECIMAL(9,4) NULL, valor_por_kilo_usd DECIMAL(19,4) NULL, num_productos INT NULL,
    CONSTRAINT PK_fact_segmento_pais PRIMARY KEY (pais_key, modelo_key));
IF OBJECT_ID(N'gold.fact_riesgo_producto', N'U') IS NULL
CREATE TABLE gold.fact_riesgo_producto (
    producto_key INT NOT NULL CONSTRAINT FK_frie_producto REFERENCES gold.dim_producto(producto_key),
    modelo_key INT NOT NULL CONSTRAINT FK_frie_modelo REFERENCES gold.dim_modelo(modelo_key),
    anio_base SMALLINT NOT NULL, conjunto NVARCHAR(15) NOT NULL,
    probabilidad_caida DECIMAL(6,4) NOT NULL, prediccion_caida BIT NOT NULL, caida_real BIT NULL,
    nivel_riesgo NVARCHAR(10) NOT NULL, fob_anio_base_usd DECIMAL(19,2) NULL,
    CONSTRAINT PK_fact_riesgo_producto PRIMARY KEY (producto_key, modelo_key, anio_base));
GO
CREATE OR ALTER VIEW gold.vw_serie_fob_no_tradicional AS
SELECT f.fecha, f.fecha_key, SUM(h.valor_fob_usd) AS fob_usd, SUM(h.kilos_netos) AS kilos_netos
FROM gold.fact_exportacion h
JOIN gold.dim_fecha f    ON f.fecha_key = h.fecha_key
JOIN gold.dim_producto p ON p.producto_key = h.producto_key
JOIN gold.dim_flujo fl   ON fl.flujo_key = h.flujo_key
WHERE p.tipo_producto = N'No tradicionales' AND fl.codigo_flujo = 1
GROUP BY f.fecha, f.fecha_key;
GO
CREATE OR ALTER VIEW gold.vw_mineria_pais_anio AS
SELECT pa.codigo_pais_ine, MAX(CASE WHEN pa.es_actual = 1 THEN pa.pais_key END) OVER (PARTITION BY pa.codigo_pais_ine) AS pais_key_actual,
       pa.pais, f.anio, h.producto_key, SUM(h.valor_fob_usd) AS fob_usd, SUM(h.kilos_netos) AS kilos_netos
FROM gold.fact_exportacion h
JOIN gold.dim_fecha f  ON f.fecha_key = h.fecha_key
JOIN gold.dim_pais pa  ON pa.pais_key = h.pais_key
JOIN gold.dim_flujo fl ON fl.flujo_key = h.flujo_key
WHERE fl.codigo_flujo = 1 AND pa.codigo_pais_ine NOT IN (-1, 990, 999)
GROUP BY pa.codigo_pais_ine, pa.pais_key, pa.es_actual, pa.pais, f.anio, h.producto_key;
GO
CREATE OR ALTER VIEW gold.vw_mineria_producto_mes AS
SELECT h.producto_key, p.nandina, p.capitulo, p.seccion, p.tipo_producto, f.anio, f.mes,
       h.pais_key, t.codigo_medio, SUM(h.valor_fob_usd) AS fob_usd, SUM(h.kilos_netos) AS kilos_netos
FROM gold.fact_exportacion h
JOIN gold.dim_fecha f      ON f.fecha_key = h.fecha_key
JOIN gold.dim_producto p   ON p.producto_key = h.producto_key
JOIN gold.dim_transporte t ON t.transporte_key = h.transporte_key
JOIN gold.dim_flujo fl     ON fl.flujo_key = h.flujo_key
WHERE fl.codigo_flujo = 1
GROUP BY h.producto_key, p.nandina, p.capitulo, p.seccion, p.tipo_producto, f.anio, f.mes, h.pais_key, t.codigo_medio;
GO
SELECT COUNT(*) AS meses_en_la_serie, MIN(fecha) AS desde, MAX(fecha) AS hasta,
       CAST(SUM(fob_usd) / 1e6 AS DECIMAL(12,1)) AS fob_total_mm
FROM gold.vw_serie_fob_no_tradicional;