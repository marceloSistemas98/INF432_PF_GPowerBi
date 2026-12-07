# 04 · Árbol de decisión: alerta de productos con riesgo de caída > 20 % (D3)
import warnings
warnings.filterwarnings("ignore")
from pathlib import Path
import numpy as np, pandas as pd, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from sklearn.tree import DecisionTreeClassifier, plot_tree
from sklearn.model_selection import GridSearchCV, GroupKFold
from sklearn.metrics import (accuracy_score, precision_score, recall_score, f1_score,
                             roc_auc_score, confusion_matrix, ConfusionMatrixDisplay)
from conexion import leer, modelo_key, guardar

SEMILLA = 42
FIG = Path("figuras"); FIG.mkdir(exist_ok=True)
UMBRAL_FOB = 100_000

d = leer("SELECT producto_key, capitulo, tipo_producto, anio, mes, pais_key, codigo_medio, fob_usd, kilos_netos "
         "FROM gold.vw_mineria_producto_mes")
d[["fob_usd", "kilos_netos"]] = d[["fob_usd", "kilos_netos"]].astype(float)

g = d.groupby(["producto_key", "anio"])
f = pd.DataFrame({"fob": g.fob_usd.sum(), "kilos": g.kilos_netos.sum(),
                  "meses_activos": g.mes.nunique(), "num_paises": g.pais_key.nunique()})
mensual = d.groupby(["producto_key", "anio", "mes"]).fob_usd.sum()
f["volatilidad_mensual"] = mensual.groupby(level=[0, 1]).std() / mensual.groupby(level=[0, 1]).mean()
s2 = d[d.mes > 6].groupby(["producto_key", "anio"]).fob_usd.sum()
f["peso_segundo_semestre"] = (s2 / f.fob).fillna(0)
pp = d.groupby(["producto_key", "anio", "pais_key"]).fob_usd.sum()
f["concentracion_pais"] = pp.groupby(level=[0, 1]).max() / f.fob
mm = d.groupby(["producto_key", "anio", "codigo_medio"]).fob_usd.sum()
f["peso_medio_principal"] = mm.groupby(level=[0, 1]).max() / f.fob
f = f.reset_index()
info = d.groupby("producto_key")[["capitulo", "tipo_producto"]].first()
f = f.join(info, on="producto_key")
f["es_tradicional"] = (f.tipo_producto == "Tradicionales").astype(int)
f["capitulo"] = pd.to_numeric(f.capitulo, errors="coerce").fillna(0)
f["log_fob"] = np.log10(f.fob.clip(lower=1))
f["log_usd_kilo"] = np.log10((f.fob / f.kilos.replace(0, np.nan)).clip(lower=1e-3)).fillna(0)
ant = f[["producto_key", "anio", "fob"]].assign(anio=f.anio + 1).rename(columns={"fob": "fob_anterior"})
sig = f[["producto_key", "anio", "fob"]].assign(anio=f.anio - 1).rename(columns={"fob": "fob_siguiente"})
f = f.merge(ant, on=["producto_key", "anio"], how="left").merge(sig, on=["producto_key", "anio"], how="left")
f["crecimiento_pct"] = ((f.fob / f.fob_anterior - 1) * 100).clip(-100, 300).fillna(300)

f = f[(f.fob >= UMBRAL_FOB) & (f.anio >= 2018)].copy()
f["fob_siguiente"] = f.fob_siguiente.fillna(0)
f["caida"] = (f.fob_siguiente < 0.8 * f.fob).astype(int)
VARS = ["log_fob", "crecimiento_pct", "meses_activos", "num_paises", "volatilidad_mensual", "peso_segundo_semestre",
        "concentracion_pais", "peso_medio_principal", "log_usd_kilo", "es_tradicional", "capitulo"]
f["volatilidad_mensual"] = f.volatilidad_mensual.fillna(0)

tr, te, fu = f[f.anio <= 2023], f[f.anio == 2024], f[f.anio == 2025]
print(f"Entrenamiento: {len(tr)} (caídas {tr.caida.mean():.1%})   Prueba: {len(te)} (caídas {te.caida.mean():.1%})   Alerta 2026: {len(fu)}")

grid = {"max_depth": [3, 4, 5, 6, 8], "min_samples_leaf": [10, 20, 40, 80], "criterion": ["gini", "entropy"]}
gs = GridSearchCV(DecisionTreeClassifier(class_weight="balanced", random_state=SEMILLA), grid,
                  scoring="f1", cv=GroupKFold(n_splits=6)).fit(tr[VARS], tr.caida, groups=tr.anio)
arbol = gs.best_estimator_
print("Mejores parámetros:", gs.best_params_, f"  F1 en validación cruzada = {gs.best_score_:.3f}")

p_te = arbol.predict_proba(te[VARS])[:, 1]; y_te = (p_te >= 0.5).astype(int)
met = {"Exactitud": accuracy_score(te.caida, y_te), "Precisión": precision_score(te.caida, y_te),
       "Recall": recall_score(te.caida, y_te), "F1": f1_score(te.caida, y_te), "AUC": roc_auc_score(te.caida, p_te)}
for k_, v in met.items(): print(f"{k_:10s} = {v:.3f}")
cm = confusion_matrix(te.caida, y_te); print("Matriz de confusión [[VN FP] [FN VP]]:\n", cm)
base = te.caida.mean(); print(f"Referencia: alertar todo da precisión = {base:.3f}")

fig, ax = plt.subplots(figsize=(5, 4))
ConfusionMatrixDisplay(cm, display_labels=["Sin caída", "Caída >20%"]).plot(ax=ax, colorbar=False)
ax.set_title("Árbol de decisión · prueba (año base 2024)"); fig.tight_layout()
fig.savefig(FIG / "04_arbol_matriz_confusion.png", dpi=120); plt.close(fig)
fig, ax = plt.subplots(figsize=(22, 10))
plot_tree(arbol, feature_names=VARS, class_names=["Sin caída", "Caída"], filled=True, max_depth=3, fontsize=8, ax=ax)
fig.savefig(FIG / "04_arbol_estructura.png", dpi=110); plt.close(fig)
imp = pd.Series(arbol.feature_importances_, VARS).sort_values()
fig, ax = plt.subplots(figsize=(7, 4)); imp.plot.barh(ax=ax); ax.set_title("Importancia de variables")
fig.tight_layout(); fig.savefig(FIG / "04_arbol_importancia.png", dpi=120); plt.close(fig)
print("Variables más importantes:", ", ".join(imp.sort_values(ascending=False).head(3).index))

mk = modelo_key("ARBOL_RIESGO_PROD", "Árbol de decisión", "D3", "Riesgo de caída >20 % del FOB anual por producto",
                str(gs.best_params_) + ", class_weight=balanced, random_state=42")
f["probabilidad_caida"] = arbol.predict_proba(f[VARS])[:, 1]
f["prediccion_caida"] = (f.probabilidad_caida >= 0.5).astype(int)
f["conjunto"] = np.select([f.anio <= 2023, f.anio == 2024], ["Entrenamiento", "Prueba"], "Futuro")
f["caida_real"] = f.caida.where(f.anio <= 2024)
f["nivel_riesgo"] = pd.cut(f.probabilidad_caida, [-1, 0.4, 0.65, 2], labels=["Bajo", "Medio", "Alto"]).astype(str)
out = f.rename(columns={"anio": "anio_base", "fob": "fob_anio_base_usd"}).assign(modelo_key=mk)
out["probabilidad_caida"] = out.probabilidad_caida.round(4)
guardar(out[["producto_key", "modelo_key", "anio_base", "conjunto", "probabilidad_caida", "prediccion_caida",
             "caida_real", "nivel_riesgo", "fob_anio_base_usd"]], "fact_riesgo_producto", mk)
guardar(pd.DataFrame({"modelo_key": mk, "metrica": list(met) + ["F1 validación cruzada"], "conjunto": ["Prueba"] * 5 + ["Entrenamiento"],
                      "valor": list(met.values()) + [gs.best_score_]}), "fact_metrica_modelo", mk)
print("Alertas 2026 (riesgo Alto):", int((f[f.anio == 2025].nivel_riesgo == "Alto").sum()))