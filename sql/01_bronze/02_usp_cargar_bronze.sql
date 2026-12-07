USE DW_ExportacionesBO;
GO
CREATE OR ALTER PROCEDURE bronze.usp_cargar_bronze
    @ruta_proyecto NVARCHAR(400) = N'C:\INF432_PF_GProphets'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_carga INT, @sql NVARCHAR(MAX), @ruta NVARCHAR(500),
            @filas INT, @suma_dest DECIMAL(19,2), @filas_ctl INT, @suma_ctl DECIMAL(19,2);
    IF RIGHT(@ruta_proyecto, 1) = N'\' SET @ruta_proyecto = LEFT(@ruta_proyecto, LEN(@ruta_proyecto) - 1);
    EXEC control.usp_iniciar_carga 'BRONZE', 'bronze.usp_cargar_bronze', @id_carga OUTPUT;
    BEGIN TRY
        TRUNCATE TABLE bronze.ine_exportaciones;
        SET @ruta = @ruta_proyecto + N'\data\processed\ine_exportaciones.csv';
        SET @sql = N'BULK INSERT bronze.vw_bulk_ine_exportaciones FROM ''' + @ruta + N'''
            WITH (FORMAT=''CSV'', FIELDQUOTE=''"'', FIELDTERMINATOR=''|'', ROWTERMINATOR=''0x0a'',
                  FIRSTROW=2, CODEPAGE=''65001'', TABLOCK);';
        EXEC sys.sp_executesql @sql;
        UPDATE bronze.ine_exportaciones SET id_carga = @id_carga;

        TRUNCATE TABLE bronze.ine_control_archivo;
        SET @ruta = @ruta_proyecto + N'\data\processed\ine_exportaciones_control.csv';
        SET @sql = N'BULK INSERT bronze.vw_bulk_ine_control_archivo FROM ''' + @ruta + N'''
            WITH (FORMAT=''CSV'', FIELDTERMINATOR=''|'', ROWTERMINATOR=''0x0a'', FIRSTROW=2, CODEPAGE=''65001'');';
        EXEC sys.sp_executesql @sql;
        UPDATE bronze.ine_control_archivo SET id_carga = @id_carga;

        SELECT @filas = COUNT(*), @suma_dest = SUM(TRY_CONVERT(DECIMAL(19,2), TRY_CONVERT(FLOAT, VALOR)))
        FROM bronze.ine_exportaciones;
        SELECT @filas_ctl = SUM(TRY_CONVERT(INT, FILAS)), @suma_ctl = SUM(TRY_CONVERT(DECIMAL(19,2), SUMA_VALOR))
        FROM bronze.ine_control_archivo;
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_insertadas,
                                           medida_control, suma_origen, suma_destino)
        VALUES (@id_carga, N'data/raw/ine/EXPORTACIONES_2017..2025.xlsx', N'bronze.ine_exportaciones',
                @filas_ctl, @filas, N'SUM(VALOR) USD FOB', @suma_ctl, @suma_dest);

        TRUNCATE TABLE bronze.paises_iso;
        SET @ruta = @ruta_proyecto + N'\data\raw\country_codes.csv';
        SET @sql = N'BULK INSERT bronze.vw_bulk_paises_iso FROM ''' + @ruta + N'''
            WITH (FORMAT=''CSV'', FIELDQUOTE=''"'', FIELDTERMINATOR='','', ROWTERMINATOR=''0x0a'',
                  FIRSTROW=2, CODEPAGE=''65001'', TABLOCK);';
        EXEC sys.sp_executesql @sql;
        UPDATE bronze.paises_iso SET id_carga = @id_carga;
        SELECT @filas = COUNT(*) FROM bronze.paises_iso;
        INSERT INTO control.carga_detalle (id_carga, tabla_origen, tabla_destino, filas_leidas, filas_insertadas, medida_control)
        VALUES (@id_carga, N'data/raw/country_codes.csv', N'bronze.paises_iso', @filas, @filas, N'filas');

        EXEC control.usp_finalizar_carga @id_carga, 'OK';
    END TRY
    BEGIN CATCH
        DECLARE @msg NVARCHAR(4000) = ERROR_MESSAGE();
        EXEC control.usp_finalizar_carga @id_carga, 'ERROR', @msg;
        THROW;
    END CATCH;

    SELECT tabla_destino, filas_leidas AS filas_origen, filas_insertadas AS filas_bronce,
           suma_origen, suma_destino, diferencia
    FROM control.carga_detalle WHERE id_carga = @id_carga;
END;
GO