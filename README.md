# INF432_PF_GPowerBi · Inteligencia comercial de las exportaciones de Bolivia 2017-2025

Proyecto final de **INF432 · Sistemas para el Soporte a la Toma de Decisiones** (UAGRM, gestión II/2026).
Docente: ing. Abuawad Lorite Oscar Javier.

## Grupo Power Bi

| Integrante | Registro | Rol | Aporte |
|---|---|---|---|
| Chambi Aguilar Renny Marcelo | 216158605 | Datos, ETL y minería (Bronce, Plata, Oro, Prophet, ARIMA, k-means, árbol) | 50 % |
| Laime Choque Max Alejandro | 220001596 | Modelo dimensional y Power BI (consultas, informes, informe técnico, diapositivas) | 50 % |

## Rubro y escenario

Comercio exterior. La organización es la **Unidad de Inteligencia Comercial de una cámara de exportadores de Santa Cruz** (escenario construido sobre datos públicos, sin datos personales). El sistema apoya tres decisiones:

| N.º | Decisión | Técnica | Resultado |
|---|---|---|---|
| D1 | Cuánta capacidad logística reservar cada mes | Prophet y ARIMA sobre el FOB mensual no tradicional | ARIMA SARIMAX(1,0,1)x(0,1,1,12), MAPE 17,2 % (Prophet 20,4 %); USD 3 010 millones pronosticados para 2026 |
| D2 | A qué países enviar misiones comerciales | k-means de países destino | 60 países en 4 segmentos (silueta 0,358); 5 mercados emergentes |
| D3 | Qué productos poner en alerta | Árbol de decisión (caída > 20 % al año siguiente) | F1 0,563, AUC 0,693; 56 productos en alerta alta para 2026 |

## Fuentes de datos

1. **Instituto Nacional de Estadística (INE) de Bolivia**, Base de Datos de Exportaciones 2017-2025 (9 libros Excel, 189 472 filas).
   https://www.ine.gob.bo/index.php/estadisticas-economicas/comercio-exterior/bases-de-datos-exportaciones/
   Los 9 libros ya están en `data/raw/ine/EXPORTACIONES_2017.xlsx` … `EXPORTACIONES_2025.xlsx` (cada uno pesa menos de 25 MB). El CSV que genera el script (unos 147 MB) no se sube: se vuelve a crear con el paso 1.
2. **DataHub, Country codes** (ISO 3166, licencia ODC-PDDL): `data/raw/country_codes.csv` (incluido).
   https://github.com/datasets/country-codes

## Estructura

```
INF432_PF_GPowerBi/
├── README.md
├── .gitignore
├── data/
│   ├── convertir_xlsx_a_csv.py      Excel del INE → data/processed/ine_exportaciones.csv (sin cambiar valores)
│   ├── raw/country_codes.csv        códigos ISO de países
│   ├── raw/ine/EXPORTACIONES_AAAA.xlsx  los 9 Excel del INE (2017-2025)
│   └── processed/ine_exportaciones_control.csv   filas y suma por archivo (control)
├── sql/
│   ├── 00_base_y_esquemas/          base, esquemas bronze/silver/gold/control y tablas de control
│   ├── 01_bronze/                   tablas y procedimiento de carga de Bronce
│   ├── 02_silver/                   tablas, función de limpieza y procedimiento de Plata
│   ├── 03_gold/                     modelo estrella, procedimiento de Oro, tablas y vistas de minería
│   ├── 04_consultas/                5 consultas analíticas (ROLLUP, CUBE, LAG, RANK, NTILE)
│   └── ejecutar_todo.sql            carga completa Bronce → Plata → Oro (modo SQLCMD)
├── mineria/
│   ├── requirements.txt
│   ├── conexion.py                  conexión a la capa Oro (lee vistas y guarda resultados)
│   ├── 01_prophet.ipynb / .py
│   ├── 02_arima_y_comparacion.ipynb / .py
│   ├── 03_kmeans_destinos.ipynb / .py
│   ├── 04_arbol_decision_riesgo.ipynb / .py
│   └── figuras/
├── powerbi/
│   ├── INF432_PF_GPowerBi_Informes.pbix.zip   informe de Power BI comprimido (el .pbix pesa 32 MB)
│   ├── INF432_PF_GPowerBi_Informes.pdf        las 5 páginas exportadas
│   └── medidas_dax.txt              las 8 medidas DAX del modelo
└── docs/
    ├── INF432_PF_GPowerBi_Informe.docx y .pdf
    ├── INF432_PF_GPowerBi_Bitacora_ETL.pdf
    └── INF432_PF_GPowerBi_Diapositivas.pptx y .pdf
```

## Cómo reconstruir todo (en una base vacía)

Requisitos: SQL Server 2019 o posterior (probado en SQL Server 2025, instancia `localhost`, autenticación de Windows), SSMS, Python 3.11 y Power BI Desktop.

1. **Datos.** Descargue los 9 Excel del INE en `data\raw\ine\` y ejecute:
   ```
   python data\convertir_xlsx_a_csv.py
   ```
   Debe decir 189 472 filas.
2. **Data warehouse.** Abra `sql\ejecutar_todo.sql` en SSMS, active **Consulta → Modo SQLCMD**, cambie `RUTA` por la carpeta del repositorio y ejecute (F5). Crea la base `DW_ExportacionesBO` y carga Bronce, Plata y Oro. Al final muestra las cifras de control (diferencia 0). Se puede ejecutar varias veces sin duplicar datos.
   También se puede ejecutar archivo por archivo en el orden de las carpetas 00 → 03 (cada carpeta tiene su script `03_ejecutar_carga_*.sql`).
3. **Consultas.** `sql\04_consultas\01_consultas_analiticas.sql`.
4. **Minería** (lee y escribe solo en la capa Oro):
   ```
   cd mineria
   pip install -r requirements.txt
   jupyter notebook
   ```
   Ejecute los notebooks en orden: 01 → 02 → 03 → 04 (también se pueden correr los `.py` con `python 01_prophet.py`, etc.). Semilla fija 42 y rutas relativas.
   La conexión usa `localhost` y autenticación de Windows; se puede cambiar con las variables de entorno `DW_SERVIDOR`, `DW_DRIVER` o `DW_URL`.
5. **Power BI.** Descomprima `powerbi\INF432_PF_GPowerBi_Informes.pbix.zip`, abra el `.pbix` y pulse **Inicio → Actualizar** (modo Importar, solo tablas `gold`).

## Resultados principales

- Bronce: 189 472 filas leídas, suma FOB USD 88 383 344 719,82, diferencia 0.
- Plata: 1 fila rechazada (R01), 50 003 filas repetidas consolidadas, 139 468 filas limpias, diferencia 0; 172 de 174 países con código ISO.
- Oro: modelo estrella con 7 dimensiones (dim_pais SCD 2) y 139 468 hechos; la segunda carga inserta 0 y actualiza 0 filas.
- Exportaciones 2025: USD 9 702 millones FOB (+7,1 % frente a 2024).
- Pronóstico 2026 (ARIMA): USD 3 010 millones FOB no tradicionales.

## Uso de IA

Se usó Claude (Anthropic) como asistente para el diseño, los borradores de scripts y la redacción. El grupo ejecutó, revisó y adaptó todo; el detalle está en el Anexo B del informe.
