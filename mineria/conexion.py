# INF432 · GProphets · Conexión a la capa Oro (SQL Server) y utilidades comunes
import os, urllib
import pandas as pd
from sqlalchemy import create_engine, text

def motor():
    """Conexión con autenticación de Windows a localhost/DW_ExportacionesBO."""
    if os.environ.get("DW_URL"):
        return create_engine(os.environ["DW_URL"])
    servidor = os.environ.get("DW_SERVIDOR", "localhost")
    driver = os.environ.get("DW_DRIVER", "ODBC Driver 17 for SQL Server")
    cadena = (f"DRIVER={{{driver}}};SERVER={servidor};DATABASE=DW_ExportacionesBO;"
              "Trusted_Connection=yes;TrustServerCertificate=yes;")
    return create_engine("mssql+pyodbc:///?odbc_connect=" + urllib.parse.quote_plus(cadena),
                         fast_executemany=True)

def leer(sql):
    with motor().connect() as c:
        return pd.read_sql(text(sql), c)

def modelo_key(codigo, algoritmo, decision, descripcion, parametros, elegido=0):
    """Crea o actualiza el modelo en gold.dim_modelo y devuelve su clave."""
    with motor().begin() as c:
        c.execute(text("""
            MERGE gold.dim_modelo AS t
            USING (SELECT :cod AS codigo_modelo) AS s ON t.codigo_modelo = s.codigo_modelo
            WHEN MATCHED THEN UPDATE SET algoritmo=:alg, decision=:dec, descripcion=:des, parametros=:par,
                                         fecha_entrenamiento=SYSDATETIME(), es_elegido=:ele
            WHEN NOT MATCHED THEN INSERT (codigo_modelo, algoritmo, decision, descripcion, parametros, fecha_entrenamiento, es_elegido)
                 VALUES (:cod, :alg, :dec, :des, :par, SYSDATETIME(), :ele);"""),
            dict(cod=codigo, alg=algoritmo, dec=decision, des=descripcion, par=parametros, ele=elegido))
        return c.execute(text("SELECT modelo_key FROM gold.dim_modelo WHERE codigo_modelo=:c"), dict(c=codigo)).scalar()

def guardar(df, tabla, modelo):
    """Borra los resultados anteriores de ese modelo y guarda los nuevos (se puede re-ejecutar)."""
    with motor().begin() as c:
        c.execute(text(f"DELETE FROM gold.{tabla} WHERE modelo_key = :m"), dict(m=int(modelo)))
        df.to_sql(tabla, c, schema="gold", if_exists="append", index=False, chunksize=500)
    print(f"gold.{tabla}: {len(df)} filas guardadas")