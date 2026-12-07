USE DW_ExportacionesBO;
GO
CREATE OR ALTER PROCEDURE gold.usp_cargar_gold
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_carga INT;
    DECLARE @acc TABLE (accion NVARCHAR(10));
    DECLARE @ins INT, @upd INT, @del INT, @filas INT, @s_or DECIMAL(19,2), @s_de DECIMAL(19,2);
    EXEC control.usp_iniciar_carga 'GOLD', 'gold.usp_cargar_gold', @id_carga OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        WITH n AS (SELECT TOP (DATEDIFF(DAY, '2015-01-01', '2027-12-31') + 1)
                          ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
                   FROM sys.all_objects a CROSS JOIN sys.all_objects b),
             d AS (SELECT DATEADD(DAY, i, CAST('2015-01-01' AS DATE)) AS f FROM n)
        INSERT INTO gold.dim_fecha (fecha_key, fecha, anio, semestre, trimestre, mes, nombre_mes, anio_mes, dia, es_inicio_mes)
        SELECT YEAR(f) * 10000 + MONTH(f) * 100 + DAY(f), f, YEAR(f), (MONTH(f) + 5) / 6, DATEPART(QUARTER, f), MONTH(f),
               CHOOSE(MONTH(f), N'Enero', N'Febrero', N'Marzo', N'Abril', N'Mayo', N'Junio', N'Julio',
                      N'Agosto', N'Septiembre', N'Octubre', N'Noviembre', N'Diciembre'),
               CONVERT(CHAR(7), f, 126), DAY(f), CASE WHEN DAY(f) = 1 THEN 1 ELSE 0 END
        FROM d
        WHERE NOT EXISTS (SELECT 1 FROM gold.dim_fecha x WHERE x.fecha_key = YEAR(f) * 10000 + MONTH(f) * 100 + DAY(f));

        WITH s AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY nandina ORDER BY fecha_mes DESC, id_exportacion DESC) AS rn
                   FROM silver.exportacion)
        MERGE gold.dim_producto AS t
        USING (SELECT nandina, ISNULL(desc_nandina, N'(sin descripción)') AS producto, capitulo, desc_capitulo, seccion,
                      desc_seccion, gce3, desc_gce3, actividad, producto_tnt, tipo_producto FROM s WHERE rn = 1) AS s
        ON t.nandina = s.nandina
        WHEN MATCHED AND EXISTS (SELECT t.producto, t.capitulo, t.desc_capitulo, t.seccion, t.desc_seccion, t.gce3, t.desc_gce3, t.actividad, t.producto_tnt, t.tipo_producto
                                 EXCEPT
                                 SELECT s.producto, s.capitulo, s.desc_capitulo, s.seccion, s.desc_seccion, s.gce3, s.desc_gce3, s.actividad, s.producto_tnt, s.tipo_producto)
            THEN UPDATE SET producto = s.producto, capitulo = s.capitulo, desc_capitulo = s.desc_capitulo, seccion = s.seccion,
                            desc_seccion = s.desc_seccion, gce3 = s.gce3, desc_gce3 = s.desc_gce3, actividad = s.actividad,
                            producto_tnt = s.producto_tnt, tipo_producto = s.tipo_producto, fecha_actualizacion = SYSDATETIME()
        WHEN NOT MATCHED THEN INSERT (nandina, producto, capitulo, desc_capitulo, seccion, desc_seccion, gce3, desc_gce3, actividad, producto_tnt, tipo_producto)
            VALUES (s.nandina, s.producto, s.capitulo, s.desc_capitulo, s.seccion, s.desc_seccion, s.gce3, s.desc_gce3, s.actividad, s.producto_tnt, s.tipo_producto)
        OUTPUT $action INTO @acc;
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_insertadas, filas_actualizadas, medida_control)
        SELECT @id_carga, N'silver.exportacion', N'gold.dim_producto', (SELECT COUNT(DISTINCT nandina) FROM silver.exportacion),
               SUM(CASE WHEN accion = 'INSERT' THEN 1 ELSE 0 END), SUM(CASE WHEN accion = 'UPDATE' THEN 1 ELSE 0 END), N'filas'
        FROM (SELECT accion FROM @acc UNION ALL SELECT NULL) x;
        DELETE FROM @acc;

        WITH m AS (SELECT codigo_pais_ine, fecha_mes, area,
                          ROW_NUMBER() OVER (PARTITION BY codigo_pais_ine, fecha_mes ORDER BY COUNT(*) DESC, area DESC) AS rn
                   FROM silver.exportacion GROUP BY codigo_pais_ine, fecha_mes, area),
             g AS (SELECT codigo_pais_ine, fecha_mes, area,
                          ROW_NUMBER() OVER (PARTITION BY codigo_pais_ine ORDER BY fecha_mes)
                        - ROW_NUMBER() OVER (PARTITION BY codigo_pais_ine, area ORDER BY fecha_mes) AS isla
                   FROM m WHERE rn = 1),
             v AS (SELECT codigo_pais_ine, area, MIN(fecha_mes) AS desde FROM g GROUP BY codigo_pais_ine, area, isla),
             w AS (SELECT codigo_pais_ine, area,
                          CASE WHEN ROW_NUMBER() OVER (PARTITION BY codigo_pais_ine ORDER BY desde) = 1
                               THEN CAST('1900-01-01' AS DATE) ELSE desde END AS fecha_inicio,
                          ISNULL(DATEADD(DAY, -1, LEAD(desde) OVER (PARTITION BY codigo_pais_ine ORDER BY desde)), '9999-12-31') AS fecha_fin
                   FROM v)
        MERGE gold.dim_pais AS t
        USING (SELECT w.codigo_pais_ine, COALESCE(i.nombre_es, c.nombre_pais_ine) AS pais, c.iso3, i.region, i.subregion,
                      i.continente, w.area AS bloque_comercial, w.fecha_inicio, w.fecha_fin,
                      CASE WHEN w.fecha_fin = '9999-12-31' THEN 1 ELSE 0 END AS es_actual
               FROM w JOIN silver.correspondencia_pais c ON c.codigo_pais_ine = w.codigo_pais_ine
               LEFT JOIN silver.pais_iso i ON i.iso3 = c.iso3) AS s
        ON t.codigo_pais_ine = s.codigo_pais_ine AND t.fecha_inicio = s.fecha_inicio
        WHEN MATCHED AND EXISTS (SELECT t.pais, t.iso3, t.region, t.subregion, t.continente, t.bloque_comercial, t.fecha_fin, t.es_actual
                                 EXCEPT
                                 SELECT s.pais, s.iso3, s.region, s.subregion, s.continente, s.bloque_comercial, s.fecha_fin, s.es_actual)
            THEN UPDATE SET pais = s.pais, iso3 = s.iso3, region = s.region, subregion = s.subregion, continente = s.continente,
                            bloque_comercial = s.bloque_comercial, fecha_fin = s.fecha_fin, es_actual = s.es_actual
        WHEN NOT MATCHED THEN INSERT (codigo_pais_ine, pais, iso3, region, subregion, continente, bloque_comercial, fecha_inicio, fecha_fin, es_actual)
            VALUES (s.codigo_pais_ine, s.pais, s.iso3, s.region, s.subregion, s.continente, s.bloque_comercial, s.fecha_inicio, s.fecha_fin, s.es_actual)
        OUTPUT $action INTO @acc;
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_insertadas, filas_actualizadas, medida_control)
        SELECT @id_carga, N'silver.exportacion + correspondencia_pais + pais_iso', N'gold.dim_pais',
               (SELECT COUNT(DISTINCT codigo_pais_ine) FROM silver.exportacion),
               SUM(CASE WHEN accion = 'INSERT' THEN 1 ELSE 0 END), SUM(CASE WHEN accion = 'UPDATE' THEN 1 ELSE 0 END), N'filas (versiones)'
        FROM (SELECT accion FROM @acc UNION ALL SELECT NULL) x;
        DELETE FROM @acc;

        MERGE gold.dim_departamento AS t
        USING (SELECT DISTINCT codigo_departamento, departamento,
                      CASE WHEN codigo_departamento IN (2, 4, 5) THEN N'Occidente'
                           WHEN codigo_departamento IN (1, 3, 6) THEN N'Valles' ELSE N'Oriente' END AS macroregion
               FROM silver.exportacion) AS s
        ON t.codigo_departamento = s.codigo_departamento
        WHEN MATCHED AND (t.departamento <> s.departamento OR ISNULL(t.macroregion, N'') <> s.macroregion)
            THEN UPDATE SET departamento = s.departamento, macroregion = s.macroregion
        WHEN NOT MATCHED THEN INSERT (codigo_departamento, departamento, macroregion) VALUES (s.codigo_departamento, s.departamento, s.macroregion);

        MERGE gold.dim_transporte AS t
        USING (SELECT codigo_medio, codigo_via, MAX(ISNULL(medio, N'Sin dato')) AS medio, MAX(ISNULL(via, N'Sin dato')) AS via
               FROM silver.exportacion GROUP BY codigo_medio, codigo_via) AS s
        ON t.codigo_medio = s.codigo_medio AND t.codigo_via = s.codigo_via
        WHEN MATCHED AND (t.medio <> s.medio OR t.via <> s.via) THEN UPDATE SET medio = s.medio, via = s.via
        WHEN NOT MATCHED THEN INSERT (codigo_medio, medio, codigo_via, via) VALUES (s.codigo_medio, s.medio, s.codigo_via, s.via);

        MERGE gold.dim_aduana AS t
        USING (SELECT codigo_aduana, MAX(ISNULL(aduana, N'Sin dato')) AS aduana
               FROM silver.exportacion WHERE codigo_aduana IS NOT NULL GROUP BY codigo_aduana) AS s
        ON t.codigo_aduana = s.codigo_aduana
        WHEN MATCHED AND t.aduana <> s.aduana THEN UPDATE SET aduana = s.aduana
        WHEN NOT MATCHED THEN INSERT (codigo_aduana, aduana) VALUES (s.codigo_aduana, s.aduana);

        MERGE gold.dim_flujo AS t
        USING (SELECT DISTINCT codigo_flujo, flujo FROM silver.exportacion) AS s
        ON t.codigo_flujo = s.codigo_flujo
        WHEN MATCHED AND t.flujo <> s.flujo THEN UPDATE SET flujo = s.flujo
        WHEN NOT MATCHED THEN INSERT (codigo_flujo, flujo) VALUES (s.codigo_flujo, s.flujo);

        SELECT ISNULL(f.fecha_key, -1) AS fecha_key, ISNULL(p.producto_key, -1) AS producto_key,
               ISNULL(pa.pais_key, -1) AS pais_key, ISNULL(d.departamento_key, -1) AS departamento_key,
               ISNULL(tr.transporte_key, -1) AS transporte_key, ISNULL(a.aduana_key, -1) AS aduana_key,
               ISNULL(fl.flujo_key, -1) AS flujo_key,
               e.valor_fob_usd, e.kilos_netos, e.kilos_brutos, e.filas_origen
        INTO #h
        FROM silver.exportacion e
        LEFT JOIN gold.dim_fecha f         ON f.fecha = e.fecha_mes
        LEFT JOIN gold.dim_producto p      ON p.nandina = e.nandina
        LEFT JOIN gold.dim_pais pa         ON pa.codigo_pais_ine = e.codigo_pais_ine
                                          AND e.fecha_mes BETWEEN pa.fecha_inicio AND pa.fecha_fin
        LEFT JOIN gold.dim_departamento d  ON d.codigo_departamento = e.codigo_departamento
        LEFT JOIN gold.dim_transporte tr   ON tr.codigo_medio = e.codigo_medio AND tr.codigo_via = e.codigo_via
        LEFT JOIN gold.dim_aduana a        ON a.codigo_aduana = e.codigo_aduana
        LEFT JOIN gold.dim_flujo fl        ON fl.codigo_flujo = e.codigo_flujo;

        MERGE gold.fact_exportacion AS t
        USING #h AS s
        ON  t.fecha_key = s.fecha_key AND t.producto_key = s.producto_key AND t.pais_key = s.pais_key
        AND t.departamento_key = s.departamento_key AND t.transporte_key = s.transporte_key
        AND t.aduana_key = s.aduana_key AND t.flujo_key = s.flujo_key
        WHEN MATCHED AND (t.valor_fob_usd <> s.valor_fob_usd OR t.kilos_netos <> s.kilos_netos
                          OR ISNULL(t.kilos_brutos, -1) <> ISNULL(s.kilos_brutos, -1) OR t.registros_origen <> s.filas_origen)
            THEN UPDATE SET valor_fob_usd = s.valor_fob_usd, kilos_netos = s.kilos_netos,
                            kilos_brutos = s.kilos_brutos, registros_origen = s.filas_origen
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (fecha_key, producto_key, pais_key, departamento_key, transporte_key, aduana_key, flujo_key,
                    valor_fob_usd, kilos_netos, kilos_brutos, registros_origen)
            VALUES (s.fecha_key, s.producto_key, s.pais_key, s.departamento_key, s.transporte_key, s.aduana_key, s.flujo_key,
                    s.valor_fob_usd, s.kilos_netos, s.kilos_brutos, s.filas_origen)
        WHEN NOT MATCHED BY SOURCE THEN DELETE
        OUTPUT $action INTO @acc;

        SELECT @ins = SUM(CASE WHEN accion = 'INSERT' THEN 1 ELSE 0 END), @upd = SUM(CASE WHEN accion = 'UPDATE' THEN 1 ELSE 0 END),
               @del = SUM(CASE WHEN accion = 'DELETE' THEN 1 ELSE 0 END)
        FROM (SELECT accion FROM @acc UNION ALL SELECT NULL) x;
        SELECT @filas = COUNT(*), @s_or = SUM(valor_fob_usd) FROM silver.exportacion;
        SELECT @s_de = SUM(valor_fob_usd) FROM gold.fact_exportacion;
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_rechazadas, filas_insertadas,
               filas_actualizadas, medida_control, suma_origen, suma_destino)
        VALUES (@id_carga, N'silver.exportacion', N'gold.fact_exportacion', @filas, 0, @ins, @upd,
                N'SUM(valor_fob_usd); filas en Oro = ' + CAST((SELECT COUNT(*) FROM gold.fact_exportacion) AS NVARCHAR(20))
                + N'; borradas = ' + CAST(@del AS NVARCHAR(20)), @s_or, @s_de);

        COMMIT;
        EXEC control.usp_finalizar_carga @id_carga, 'OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC control.usp_finalizar_carga @id_carga, 'ERROR', @msg;
        THROW;
    END CATCH;

    SELECT tabla_destino, filas_leidas, filas_insertadas, filas_actualizadas, medida_control, suma_origen, suma_destino, diferencia
    FROM control.carga_detalle WHERE id_carga = @id_carga;
END;
GO