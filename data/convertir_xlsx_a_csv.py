import csv
from pathlib import Path
from openpyxl import load_workbook

BASE = Path(__file__).resolve().parent
ENTRADA = BASE / "raw" / "ine"
SALIDA = BASE / "processed" / "ine_exportaciones.csv"
CONTROL = BASE / "processed" / "ine_exportaciones_control.csv"

def hojas(ruta):
    for hoja in load_workbook(ruta, read_only=True, data_only=True).worksheets:
        filas = hoja.iter_rows(values_only=True)
        enc = next(filas, None)
        if enc and "VALOR" in enc:
            yield hoja.title, [str(c).strip() for c in enc], filas

def texto(v):
    if v is None: return ""
    if isinstance(v, float) and v.is_integer(): return str(int(v))
    return str(v)

archivos = sorted(ENTRADA.glob("EXPORTACIONES_*.xlsx"))
columnas = []
for r in archivos:
    for _, enc, _ in hojas(r):
        columnas += [c for c in enc if c not in columnas]

SALIDA.parent.mkdir(exist_ok=True)
control = []
with open(SALIDA, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f, delimiter="|", lineterminator="\n")
    w.writerow(["ARCHIVO", "HOJA", "FILA_EXCEL"] + columnas)
    for r in archivos:
        n, suma = 0, 0.0
        for hoja, enc, filas in hojas(r):
            pos = {c: i for i, c in enumerate(enc)}
            for num, fila in enumerate(filas, start=2):
                if fila is None or all(v is None for v in fila): continue
                w.writerow([r.name, hoja, num] + [texto(fila[pos[c]]) if c in pos else "" for c in columnas])
                n += 1
                suma += float(fila[pos["VALOR"]] or 0)
        control.append([r.name, n, round(suma, 2)])
        print(f"{r.name}: {n:>7,} filas   VALOR = {suma:,.2f}")

with open(CONTROL, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f, delimiter="|", lineterminator="\n")
    w.writerow(["ARCHIVO", "FILAS", "SUMA_VALOR"])
    w.writerows(control)
print(f"TOTAL: {sum(c[1] for c in control):,} filas  ->  {SALIDA}")