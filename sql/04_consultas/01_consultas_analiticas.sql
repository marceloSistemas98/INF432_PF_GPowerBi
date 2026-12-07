USE DW_ExportacionesBO;
GO
-- C1 (D1) ROLLUP: valor FOB por año y tipo de producto, con subtotales
SELECT CASE WHEN GROUPING(f.anio) = 1 THEN N'TOTAL' ELSE CAST(f.anio AS NVARCHAR(10)) END AS anio,
       CASE WHEN GROUPING(p.tipo_producto) = 1 THEN N'Subtotal' ELSE p.tipo_producto END AS tipo_producto,
       CAST(SUM(h.valor_fob_usd) / 1e6 AS DECIMAL(12,1)) AS fob_millones_usd,
       CAST(SUM(h.kilos_netos) / 1e6 AS DECIMAL(12,1)) AS miles_toneladas
FROM gold.fact_exportacion h
JOIN gold.dim_fecha f ON f.fecha_key = h.fecha_key
JOIN gold.dim_producto p ON p.producto_key = h.producto_key
GROUP BY ROLLUP (f.anio, p.tipo_producto)
ORDER BY GROUPING(f.anio), f.anio, GROUPING(p.tipo_producto), p.tipo_producto;
GO
-- C2 (D1) LAG + media móvil: FOB mensual NO tradicional
WITH m AS (
    SELECT f.fecha, SUM(h.valor_fob_usd) / 1e6 AS fob
    FROM gold.fact_exportacion h
    JOIN gold.dim_fecha f ON f.fecha_key = h.fecha_key
    JOIN gold.dim_producto p ON p.producto_key = h.producto_key
    JOIN gold.dim_flujo fl ON fl.flujo_key = h.flujo_key
    WHERE p.tipo_producto = N'No tradicionales' AND fl.codigo_flujo = 1
    GROUP BY f.fecha)
SELECT FORMAT(fecha, 'yyyy-MM') AS mes, CAST(fob AS DECIMAL(10,1)) AS fob_mm,
       CAST(LAG(fob, 12) OVER (ORDER BY fecha) AS DECIMAL(10,1)) AS fob_mismo_mes_anio_anterior,
       CAST(100.0 * (fob / NULLIF(LAG(fob, 12) OVER (ORDER BY fecha), 0) - 1) AS DECIMAL(6,1)) AS variacion_interanual_pct,
       CAST(AVG(fob) OVER (ORDER BY fecha ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS DECIMAL(10,1)) AS media_movil_3m
FROM m ORDER BY fecha;
GO
-- C3 (D2) RANK: ranking de destinos 2025
WITH a AS (
    SELECT pa.pais, f.anio, SUM(h.valor_fob_usd) AS fob
    FROM gold.fact_exportacion h
    JOIN gold.dim_fecha f ON f.fecha_key = h.fecha_key
    JOIN gold.dim_pais pa ON pa.pais_key = h.pais_key
    WHERE f.anio IN (2024, 2025)
    GROUP BY pa.pais, f.anio),
p AS (
    SELECT pais, SUM(CASE WHEN anio = 2025 THEN fob END) AS fob_2025, SUM(CASE WHEN anio = 2024 THEN fob END) AS fob_2024
    FROM a GROUP BY pais)
SELECT TOP 15 RANK() OVER (ORDER BY fob_2025 DESC) AS puesto, pais,
       CAST(fob_2025 / 1e6 AS DECIMAL(10,1)) AS fob_2025_mm,
       CAST(100.0 * fob_2025 / SUM(fob_2025) OVER () AS DECIMAL(5,1)) AS participacion_pct,
       CAST(100.0 * SUM(fob_2025) OVER (ORDER BY fob_2025 DESC ROWS UNBOUNDED PRECEDING) / SUM(fob_2025) OVER () AS DECIMAL(5,1)) AS acumulado_pct,
       CAST(100.0 * (fob_2025 / NULLIF(fob_2024, 0) - 1) AS DECIMAL(7,1)) AS crecimiento_pct
FROM p WHERE fob_2025 IS NOT NULL
ORDER BY puesto;
GO
-- C4 (D1) CUBE: toneladas y FOB por medio de transporte y macrorregión (2025)
SELECT CASE WHEN GROUPING(t.medio) = 1 THEN N'TODOS' ELSE t.medio END AS medio,
       CASE WHEN GROUPING(d.macroregion) = 1 THEN N'TODAS' ELSE d.macroregion END AS macroregion,
       CAST(SUM(h.kilos_netos) / 1e6 AS DECIMAL(12,1)) AS miles_toneladas,
       CAST(SUM(h.valor_fob_usd) / 1e6 AS DECIMAL(12,1)) AS fob_mm
FROM gold.fact_exportacion h
JOIN gold.dim_fecha f ON f.fecha_key = h.fecha_key
JOIN gold.dim_transporte t ON t.transporte_key = h.transporte_key
JOIN gold.dim_departamento d ON d.departamento_key = h.departamento_key
WHERE f.anio = 2025
GROUP BY CUBE (t.medio, d.macroregion)
ORDER BY GROUPING(t.medio), t.medio, GROUPING(d.macroregion), d.macroregion;
GO
-- C5 (D3) LAG + NTILE: productos con caída > 20 % en 2025
WITH a AS (
    SELECT p.nandina, p.producto, f.anio, SUM(h.valor_fob_usd) AS fob
    FROM gold.fact_exportacion h
    JOIN gold.dim_fecha f ON f.fecha_key = h.fecha_key
    JOIN gold.dim_producto p ON p.producto_key = h.producto_key
    GROUP BY p.nandina, p.producto, f.anio),
b AS (
    SELECT *, LAG(fob) OVER (PARTITION BY nandina ORDER BY anio) AS fob_anterior,
           NTILE(5) OVER (PARTITION BY anio ORDER BY fob DESC) AS quintil_tamanio
    FROM a)
SELECT TOP 15 nandina, LEFT(producto, 60) AS producto, CAST(fob_anterior / 1e6 AS DECIMAL(10,2)) AS fob_2024_mm,
       CAST(fob / 1e6 AS DECIMAL(10,2)) AS fob_2025_mm,
       CAST(100.0 * (fob / fob_anterior - 1) AS DECIMAL(6,1)) AS variacion_pct, quintil_tamanio,
       CASE WHEN fob < 0.8 * fob_anterior THEN N'ALERTA: caída > 20 %' ELSE N'Normal' END AS alerta
FROM b
WHERE anio = 2025 AND fob_anterior >= 5e6
ORDER BY fob / fob_anterior;
GO