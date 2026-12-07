# 03 · K-means: segmentación de países destino (D2)
import warnings
warnings.filterwarnings("ignore")
from pathlib import Path
import numpy as np, pandas as pd, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from sklearn.preprocessing import StandardScaler
from sklearn.cluster import KMeans
from sklearn.metrics import silhouette_score, davies_bouldin_score
from sklearn.decomposition import PCA
from conexion import leer, modelo_key, guardar

SEMILLA = 42
np.random.seed(SEMILLA)
FIG = Path("figuras"); FIG.mkdir(exist_ok=True)

d = leer("SELECT pais_key_actual, pais, anio, producto_key, fob_usd, kilos_netos FROM gold.vw_mineria_pais_anio WHERE anio >= 2021")
d[["fob_usd", "kilos_netos"]] = d[["fob_usd", "kilos_netos"]].astype(float)
anual = d.groupby(["pais_key_actual", "anio"]).fob_usd.sum().unstack(fill_value=0)

X = pd.DataFrame({
    "fob_promedio_anual_usd": anual.mean(axis=1),
    "crecimiento_pct": (anual[2025] / anual[[2021, 2022, 2023]].mean(axis=1).replace(0, np.nan) - 1) * 100,
    "volatilidad": anual.std(axis=1) / anual.mean(axis=1),
    "valor_por_kilo_usd": d.groupby("pais_key_actual").fob_usd.sum() / d.groupby("pais_key_actual").kilos_netos.sum().replace(0, np.nan),
    "num_productos": d.groupby("pais_key_actual").producto_key.nunique()})
X = X[X.fob_promedio_anual_usd >= 1e6].replace([np.inf, -np.inf], np.nan).dropna()
X["crecimiento_pct"] = X.crecimiento_pct.clip(-100, 300)
print("Países a segmentar:", len(X))

Z = pd.DataFrame({"log_fob": np.log10(X.fob_promedio_anual_usd), "crecimiento": X.crecimiento_pct,
                  "volatilidad": X.volatilidad, "log_valor_kilo": np.log10(X.valor_por_kilo_usd),
                  "log_productos": np.log10(X.num_productos)})
Zs = StandardScaler().fit_transform(Z)

ks, inercias, siluetas = range(2, 9), [], []
for k in ks:
    km = KMeans(n_clusters=k, n_init=20, random_state=SEMILLA).fit(Zs)
    inercias.append(km.inertia_); siluetas.append(silhouette_score(Zs, km.labels_))
fig, ax = plt.subplots(1, 2, figsize=(10, 4))
ax[0].plot(list(ks), inercias, "o-"); ax[0].set_title("Codo (inercia)"); ax[0].set_xlabel("k")
ax[1].plot(list(ks), siluetas, "o-"); ax[1].set_title("Silueta"); ax[1].set_xlabel("k")
fig.tight_layout(); fig.savefig(FIG / "03_kmeans_eleccion_k.png", dpi=120); plt.close(fig)
k = 4
km = KMeans(n_clusters=k, n_init=20, random_state=SEMILLA).fit(Zs)
X["segmento"] = km.labels_
sil, dbi = silhouette_score(Zs, km.labels_), davies_bouldin_score(Zs, km.labels_)
print("Silueta por k:", {kk: round(s, 3) for kk, s in zip(ks, siluetas)})
print(f"k = {k}: silueta = {sil:.3f}   Davies-Bouldin = {dbi:.3f}")

perfil = X.groupby("segmento").agg(paises=("num_productos", "size"), fob_mm=("fob_promedio_anual_usd", lambda v: v.mean() / 1e6),
                                   crecimiento=("crecimiento_pct", "median"), volatilidad=("volatilidad", "median"),
                                   usd_kilo=("valor_por_kilo_usd", "median"), productos=("num_productos", "median"))
nombres = {}
grande = perfil.fob_mm.idxmax(); nombres[grande] = "Grandes y consolidados"
resto = perfil.drop(grande)
crec = resto.crecimiento.idxmax(); nombres[crec] = "Emergentes en crecimiento"
resto = resto.drop(crec)
riesgo = resto.crecimiento.idxmin(); nombres[riesgo] = "En riesgo (caída fuerte)"
for s_ in resto.drop(riesgo).index: nombres[s_] = "Medianos a defender"
perfil["nombre"] = perfil.index.map(nombres); X["nombre_segmento"] = X.segmento.map(nombres)
print(perfil.round(2).to_string())

pc = PCA(n_components=2, random_state=SEMILLA).fit_transform(Zs)
nom = leer("SELECT pais_key, pais FROM gold.dim_pais").set_index("pais_key").pais
fig, ax = plt.subplots(figsize=(10, 6))
for s_ in range(k):
    m = X.segmento.values == s_
    ax.scatter(pc[m, 0], pc[m, 1], s=40, label=nombres[s_])
for i, pk in enumerate(X.index):
    if X.fob_promedio_anual_usd.iloc[i] > 2e8: ax.annotate(str(nom.get(pk, pk))[:14], pc[i], fontsize=7)
ax.set_title("Segmentos de países destino (k-means, vista PCA)"); ax.legend(); fig.tight_layout()
fig.savefig(FIG / "03_kmeans_segmentos.png", dpi=120); plt.close(fig)

mk = modelo_key("KMEANS_DESTINOS", "K-means", "D2", "Segmentación de países destino 2021-2025",
                f"k={k}, n_init=20, random_state={SEMILLA}, variables=log_fob, crecimiento, volatilidad, log_usd_kilo, log_productos")
out = X.reset_index().rename(columns={"pais_key_actual": "pais_key"})
out["modelo_key"] = mk; out["segmento"] = out.segmento + 1
guardar(out[["pais_key", "modelo_key", "segmento", "nombre_segmento", "fob_promedio_anual_usd", "crecimiento_pct",
             "volatilidad", "valor_por_kilo_usd", "num_productos"]], "fact_segmento_pais", mk)
guardar(pd.DataFrame({"modelo_key": mk, "metrica": ["Silueta", "Davies-Bouldin", "k", "Países"],
                      "conjunto": "Todos", "valor": [sil, dbi, k, len(X)]}), "fact_metrica_modelo", mk)