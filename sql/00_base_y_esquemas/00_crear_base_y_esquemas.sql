IF DB_ID(N'DW_ExportacionesBO') IS NULL
    CREATE DATABASE DW_ExportacionesBO;
GO
USE DW_ExportacionesBO;
GO
IF SCHEMA_ID(N'bronze')  IS NULL EXEC(N'CREATE SCHEMA bronze');
IF SCHEMA_ID(N'silver')  IS NULL EXEC(N'CREATE SCHEMA silver');
IF SCHEMA_ID(N'gold')    IS NULL EXEC(N'CREATE SCHEMA gold');
IF SCHEMA_ID(N'control') IS NULL EXEC(N'CREATE SCHEMA control');
GO
SELECT name AS esquema FROM sys.schemas
WHERE name IN (N'bronze', N'silver', N'gold', N'control');
