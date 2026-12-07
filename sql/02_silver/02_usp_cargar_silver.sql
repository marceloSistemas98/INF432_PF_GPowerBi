USE DW_ExportacionesBO;
GO
-- Arregla letras dañadas del INE (codificación antigua) y espacios de más
CREATE OR ALTER FUNCTION silver.fn_limpiar_texto (@t NVARCHAR(1000))
RETURNS NVARCHAR(1000)
AS
BEGIN
    IF @t IS NULL RETURN NULL;
    SET @t = REPLACE(REPLACE(REPLACE(@t, NCHAR(160), N' '), NCHAR(10), N' '), NCHAR(13), N' ');
    SET @t = REPLACE(REPLACE(REPLACE(REPLACE(@t, N'Ð', N'Ñ'), N'ð', N'ñ'), N'Ë', N'Ó'), N'╦', N'Ó');
    SET @t = REPLACE(REPLACE(REPLACE(REPLACE(@t, N'═', N'Í'), N'┴', N'Á'), N'╔', N'É'), N'┌', N'Ú');
    SET @t = REPLACE(REPLACE(REPLACE(REPLACE(@t, N'±', N'ñ'), N'¡', N'í'), N'¥', N'ó'), N'¿', N'á');
    WHILE CHARINDEX(N'  ', @t) > 0 SET @t = REPLACE(@t, N'  ', N' ');
    RETURN NULLIF(LTRIM(RTRIM(@t)), N'');
END;
GO
CREATE OR ALTER PROCEDURE silver.usp_cargar_silver
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_carga INT, @leidas INT, @rech INT, @ins INT,
            @s_origen DECIMAL(19,2), @s_rech DECIMAL(19,2), @s_dest DECIMAL(19,2);
    EXEC control.usp_iniciar_carga 'SILVER', 'silver.usp_cargar_silver', @id_carga OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;
        TRUNCATE TABLE silver.exportacion;
        DELETE FROM silver.correspondencia_pais;
        DELETE FROM silver.pais_iso;

        INSERT INTO control.rechazo (id_carga, tabla_origen, codigo_regla, descripcion, valor_observado)
        SELECT @id_carga, N'bronze.paises_iso', 'P05', N'País sin código ISO3', [official_name_es]
        FROM bronze.paises_iso WHERE LEN(LTRIM(RTRIM(ISNULL([ISO3166-1-Alpha-3], N'')))) <> 3;

        WITH p AS (
            SELECT UPPER(LTRIM(RTRIM([ISO3166-1-Alpha-3]))) AS iso3, UPPER(LTRIM(RTRIM([ISO3166-1-Alpha-2]))) AS iso2,
                   LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(
                       COALESCE([UNTERM Spanish Short], [official_name_es], [CLDR display name]),
                       N' (el)', N''), N' (la)', N''), N' (los)', N''), N' (las)', N''))) AS nombre_es,
                   COALESCE([CLDR display name], [official_name_en]) AS nombre_en,
                   [Region Name] AS region, [Sub-region Name] AS subregion, [Continent] AS continente,
                   ROW_NUMBER() OVER (PARTITION BY UPPER(LTRIM(RTRIM([ISO3166-1-Alpha-3]))) ORDER BY (SELECT 1)) AS rn
            FROM bronze.paises_iso
            WHERE LEN(LTRIM(RTRIM(ISNULL([ISO3166-1-Alpha-3], N'')))) = 3)
        INSERT INTO silver.pais_iso (iso3, iso2, nombre_es, nombre_en, region, subregion, continente, id_carga)
        SELECT iso3, iso2, nombre_es, nombre_en, region, subregion, LEFT(continente, 2), @id_carga
        FROM p WHERE rn = 1;

        SELECT  ARCHIVO, TRY_CONVERT(INT, FILA_EXCEL) AS fila,
                TRY_CONVERT(SMALLINT, GESTION) AS anio, TRY_CONVERT(TINYINT, MES) AS mes,
                TRY_CONVERT(TINYINT, LEFT(LTRIM(FLUJO), 1)) AS codigo_flujo,
                LTRIM(RTRIM(NANDINA)) AS nandina, silver.fn_limpiar_texto(DESNAN) AS desc_nandina,
                RIGHT('0' + LTRIM(RTRIM(CAP)), 2) AS capitulo, silver.fn_limpiar_texto(DESCAP) AS desc_capitulo,
                RIGHT('0' + LTRIM(RTRIM(SECC)), 2) AS seccion, silver.fn_limpiar_texto(DESSEC) AS desc_seccion,
                LTRIM(RTRIM(CUCI3)) AS cuci3, silver.fn_limpiar_texto(DESCUCI3) AS desc_cuci3,
                LTRIM(RTRIM(GCE3)) AS gce3, silver.fn_limpiar_texto(DESGCE3) AS desc_gce3,
                LTRIM(RTRIM(CIIUR3)) AS ciiu3, silver.fn_limpiar_texto(DESCIIU3) AS desc_ciiu3,
                LTRIM(RTRIM(CODACT2)) AS codigo_actividad, silver.fn_limpiar_texto(DESACT2) AS actividad,
                LTRIM(RTRIM(TNT)) AS codigo_tnt, silver.fn_limpiar_texto(DESTNT) AS producto_tnt,
                TRY_CONVERT(TINYINT, LEFT(LTRIM(CLTNT), 1)) AS codigo_tipo,
                TRY_CONVERT(INT, PAIS) AS codigo_pais_ine, silver.fn_limpiar_texto(DESPAIS) AS pais_ine,
                LTRIM(RTRIM(AREA)) AS codigo_area, silver.fn_limpiar_texto(DESAREA) AS area,
                silver.fn_limpiar_texto(OTROS) AS acuerdo,
                TRY_CONVERT(TINYINT, MEDI) AS codigo_medio, silver.fn_limpiar_texto(DESMEDI) AS medio,
                LTRIM(RTRIM(COALESCE(VIASAL, VIASAL2))) AS codigo_via,
                silver.fn_limpiar_texto(COALESCE(DESVIA, DESVIA2)) AS via,
                TRY_CONVERT(TINYINT, DEPART) AS codigo_departamento,
                TRY_CONVERT(INT, ADUDES) AS codigo_aduana, silver.fn_limpiar_texto(DESADU) AS aduana,
                TRY_CONVERT(DECIMAL(19,2), TRY_CONVERT(FLOAT, KILNET)) AS kilos_netos,
                TRY_CONVERT(DECIMAL(19,2), TRY_CONVERT(FLOAT, KILBRU)) AS kilos_brutos,
                TRY_CONVERT(DECIMAL(19,2), TRY_CONVERT(FLOAT, VALOR))  AS valor_fob_usd,
                CAST(NULL AS VARCHAR(3)) AS regla
        INTO #e
        FROM bronze.ine_exportaciones;

        UPDATE #e SET regla = CASE
            WHEN valor_fob_usd IS NULL OR valor_fob_usd <= 0                    THEN 'R01'
            WHEN anio NOT BETWEEN 2000 AND 2100 OR anio IS NULL
              OR mes NOT BETWEEN 1 AND 12 OR mes IS NULL                         THEN 'R02'
            WHEN LEN(nandina) <> 10 OR nandina LIKE '%[^0-9]%'                   THEN 'R03'
            WHEN codigo_pais_ine IS NULL OR codigo_medio IS NULL
              OR codigo_departamento NOT BETWEEN 1 AND 9 OR codigo_via IS NULL   THEN 'R04'
            WHEN kilos_netos IS NULL OR kilos_netos < 0                          THEN 'R05'
            WHEN codigo_flujo NOT IN (1, 2, 3) OR codigo_flujo IS NULL           THEN 'R06' END;

        INSERT INTO control.rechazo (id_carga, tabla_origen, id_fila_origen, codigo_regla, descripcion, valor_observado)
        SELECT @id_carga, N'bronze.ine_exportaciones (' + ARCHIVO + N')', fila, regla,
               CASE regla WHEN 'R01' THEN N'VALOR vacío, no numérico o <= 0'
                          WHEN 'R02' THEN N'Año o mes inválido'
                          WHEN 'R03' THEN N'NANDINA no tiene 10 dígitos'
                          WHEN 'R04' THEN N'Falta código de país, medio, vía o departamento'
                          WHEN 'R05' THEN N'Kilos netos vacíos o negativos'
                          ELSE N'Flujo desconocido' END,
               CONCAT(N'VALOR=', valor_fob_usd, N'; NANDINA=', nandina, N'; ', anio, N'-', mes)
        FROM #e WHERE regla IS NOT NULL;

        WITH n AS (SELECT codigo_pais_ine, MAX(pais_ine) AS nombre FROM #e WHERE regla IS NULL GROUP BY codigo_pais_ine)
        INSERT INTO silver.correspondencia_pais (codigo_pais_ine, nombre_pais_ine, iso3, metodo)
        SELECT n.codigo_pais_ine, n.nombre,
               CASE WHEN m.codigo_pais_ine IS NOT NULL THEN m.iso3 ELSE p.iso3 END,
               CASE WHEN m.codigo_pais_ine IS NOT NULL THEN CASE WHEN m.iso3 IS NULL THEN 'SIN_ISO' ELSE 'MANUAL' END
                    WHEN p.iso3 IS NOT NULL THEN 'NOMBRE' ELSE 'SIN_ISO' END
        FROM n
        LEFT JOIN silver.pais_ine_manual m ON m.codigo_pais_ine = n.codigo_pais_ine
        OUTER APPLY (SELECT TOP 1 iso3 FROM silver.pais_iso i
                     WHERE i.nombre_es COLLATE Latin1_General_CI_AI = n.nombre COLLATE Latin1_General_CI_AI) p;

        INSERT INTO silver.exportacion (anio, mes, fecha_mes, codigo_flujo, flujo, nandina, desc_nandina,
               capitulo, desc_capitulo, seccion, desc_seccion, cuci3, desc_cuci3, gce3, desc_gce3, ciiu3, desc_ciiu3,
               codigo_actividad, actividad, codigo_tnt, producto_tnt, codigo_tipo, tipo_producto,
               codigo_pais_ine, iso3, codigo_area, area, acuerdo, codigo_medio, medio, codigo_via, via,
               codigo_departamento, departamento, codigo_aduana, aduana,
               kilos_netos, kilos_brutos, valor_fob_usd, filas_origen, id_carga)
        SELECT e.anio, e.mes, DATEFROMPARTS(e.anio, e.mes, 1), e.codigo_flujo,
               CASE e.codigo_flujo WHEN 1 THEN N'Exportación' WHEN 2 THEN N'Reexportación' ELSE N'Efectos personales' END,
               e.nandina, MAX(e.desc_nandina), MAX(e.capitulo), MAX(e.desc_capitulo), MAX(e.seccion), MAX(e.desc_seccion),
               MAX(e.cuci3), MAX(e.desc_cuci3), MAX(e.gce3), MAX(e.desc_gce3), MAX(e.ciiu3), MAX(e.desc_ciiu3),
               MAX(e.codigo_actividad), MAX(e.actividad), MAX(e.codigo_tnt), MAX(e.producto_tnt), MAX(e.codigo_tipo),
               CASE MAX(e.codigo_tipo) WHEN 1 THEN N'Minerales' WHEN 2 THEN N'Hidrocarburos'
                                       WHEN 3 THEN N'No tradicionales' ELSE N'Efectos personales' END,
               e.codigo_pais_ine, MAX(c.iso3), MAX(e.codigo_area), MAX(e.area), MAX(e.acuerdo),
               e.codigo_medio, MAX(e.medio), e.codigo_via, MAX(e.via), e.codigo_departamento,
               CASE e.codigo_departamento WHEN 1 THEN N'Chuquisaca' WHEN 2 THEN N'La Paz' WHEN 3 THEN N'Cochabamba'
                    WHEN 4 THEN N'Oruro' WHEN 5 THEN N'Potosí' WHEN 6 THEN N'Tarija' WHEN 7 THEN N'Santa Cruz'
                    WHEN 8 THEN N'Beni' ELSE N'Pando' END,
               e.codigo_aduana, MAX(e.aduana),
               SUM(e.kilos_netos), SUM(e.kilos_brutos), SUM(e.valor_fob_usd), COUNT(*), @id_carga
        FROM #e e
        LEFT JOIN silver.correspondencia_pais c ON c.codigo_pais_ine = e.codigo_pais_ine
        WHERE e.regla IS NULL
        GROUP BY e.anio, e.mes, e.codigo_flujo, e.nandina, e.codigo_pais_ine, e.codigo_medio, e.codigo_via,
                 e.codigo_departamento, e.codigo_aduana;

        SELECT @leidas = COUNT(*), @s_origen = SUM(valor_fob_usd),
               @rech = SUM(CASE WHEN regla IS NOT NULL THEN 1 ELSE 0 END),
               @s_rech = ISNULL(SUM(CASE WHEN regla IS NOT NULL THEN valor_fob_usd END), 0)
        FROM #e;
        SELECT @ins = COUNT(*), @s_dest = SUM(valor_fob_usd) FROM silver.exportacion;
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_rechazadas,
               filas_insertadas, medida_control, suma_origen, suma_rechazada, suma_destino)
        VALUES (@id_carga, N'bronze.ine_exportaciones', N'silver.exportacion', @leidas, @rech, @ins,
                N'SUM(VALOR) USD FOB', @s_origen, @s_rech, @s_dest);
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_rechazadas, filas_insertadas, medida_control)
        SELECT @id_carga, N'bronze.paises_iso', N'silver.pais_iso', (SELECT COUNT(*) FROM bronze.paises_iso),
               (SELECT COUNT(*) FROM control.rechazo WHERE id_carga = @id_carga AND codigo_regla = 'P05'),
               (SELECT COUNT(*) FROM silver.pais_iso), N'filas';
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_insertadas, medida_control)
        SELECT @id_carga, N'códigos de país del INE', N'silver.correspondencia_pais', COUNT(*),
               SUM(CASE WHEN iso3 IS NOT NULL THEN 1 ELSE 0 END), N'filas (insertadas = con ISO3)'
        FROM silver.correspondencia_pais;

        COMMIT;
        EXEC control.usp_finalizar_carga @id_carga, 'OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        DECLARE @msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC control.usp_finalizar_carga @id_carga, 'ERROR', @msg;
        THROW;
    END CATCH;

    SELECT tabla_destino, filas_leidas, filas_rechazadas, filas_insertadas,
           filas_leidas - filas_rechazadas - filas_insertadas AS filas_consolidadas,
           suma_origen, suma_rechazada, suma_destino, diferencia
    FROM control.carga_detalle WHERE id_carga = @id_carga;
END;
GO