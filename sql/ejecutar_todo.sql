/* =========================================================
   INF432 · Proyecto final · Grupo Power Bi (INF432_PF_GPowerBi)
   ejecutar_todo.sql · Reconstruye el DW completo en una base vacía:
   base y esquemas → Bronce → Plata → Oro → tablas y vistas de minería.

   Cómo usarlo en SSMS:
     1. Menú Consulta → Modo SQLCMD (debe quedar activado).
     2. Cambie RUTA por la carpeta donde descomprimió el repositorio.
        Esa carpeta debe tener data\processed\ine_exportaciones.csv
        (se genera con: python data\convertir_xlsx_a_csv.py).
     3. Ejecute (F5). Se puede ejecutar varias veces sin duplicar datos.
   ========================================================= */
:on error exit
:setvar RUTA "C:\INF432_PF_GPowerBi"

:r $(RUTA)\sql\00_base_y_esquemas\00_crear_base_y_esquemas.sql
:r $(RUTA)\sql\00_base_y_esquemas\01_tablas_control.sql
:r $(RUTA)\sql\01_bronze\01_tablas_bronze.sql
:r $(RUTA)\sql\01_bronze\02_usp_cargar_bronze.sql
:r $(RUTA)\sql\02_silver\01_tablas_silver.sql
:r $(RUTA)\sql\02_silver\02_usp_cargar_silver.sql
:r $(RUTA)\sql\03_gold\01_tablas_gold.sql
:r $(RUTA)\sql\03_gold\02_usp_cargar_gold.sql
:r $(RUTA)\sql\03_gold\03_tablas_mineria_y_vistas.sql
GO
USE DW_ExportacionesBO;
GO
EXEC bronze.usp_cargar_bronze @ruta_proyecto = N'$(RUTA)';
EXEC silver.usp_cargar_silver;
EXEC gold.usp_cargar_gold;
GO
-- Cifras de control de esta carga (diferencia debe ser 0)
SELECT c.id_carga, c.capa, c.estado, d.tabla_destino, d.filas_leidas, d.filas_rechazadas,
       d.filas_insertadas, d.filas_actualizadas, d.suma_origen, d.suma_destino, d.diferencia
FROM control.carga c JOIN control.carga_detalle d ON d.id_carga = c.id_carga
WHERE c.id_carga > (SELECT MAX(id_carga) - 3 FROM control.carga)
ORDER BY c.id_carga, d.id_detalle;
GO
