# 02 · ARIMA (SARIMA) y comparación con Prophet (D1)
import warnings, itertools
warnings.filterwarnings("ignore")
from pathlib import Path
import numpy as np, pandas as pd, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from statsmodels.tsa.statespace.sarimax import SARIMAX
from statsmodels.stats.diagnostic import acorr_ljungbox
from statsmodels.graphics.tsaplots import plot_acf
from conexion import leer, modelo_key, guardar, motor
from sqlalchemy import text

np.random.seed(42)
FIG = Path("figuras"); FIG.mkdir(exist_ok=True)

s = leer("SELECT fecha, fob_usd FROM gold.vw_serie_fob_no_tradicional ORDER BY fecha")
s = s.set_index(pd.to_datetime(s.fecha)).fob_usd.asfreq("MS")
y = np.log(s)
corte = pd.Timestamp("2025-01-01")
y_tr, y_te = y[y.index < corte], y[y.index >= corte]

mejor = None
with warnings.catch_warnings():
    warnings.simplefilter("ignore")
    for p, d, q, P, Q in itertools.product([0, 1, 2], [0, 1], [0, 1, 2], [0, 1], [0, 1]):
        try:
            r = SARIMAX(y_tr, order=(p, d, q), seasonal_order=(P, 1, Q, 12)).fit(disp=False)
            if mejor is None or r.aic < mejor[0]:
                mejor = (r.aic, (p, d, q), (P, 1, Q, 12), r)
        except Exception:
            pass
aic, orden, orden_est, res = mejor
print(f"Mejor modelo: SARIMAX{orden}x{orden_est}  AIC = {aic:.1f}")

lb = acorr_ljungbox(res.resid[13:], lags=[12], return_df=True)
p_lb = float(lb.lb_pvalue.iloc[0])
print(f"Ljung-Box (12 rezagos): p = {p_lb:.3f}", "-> residuos sin autocorrelación" if p_lb > 0.05 else "-> revisar")
fig, ax = plt.subplots(figsize=(9, 4)); plot_acf(res.resid[13:], lags=24, ax=ax)
ax.set_title("ACF de los residuos del ARIMA"); fig.savefig(FIG / "02_arima_acf_residuos.png", dpi=120); plt.close(fig)

f = res.get_forecast(steps=len(y_te)); ci = f.conf_int(alpha=0.05)
pred, lo, hi = np.exp(f.predicted_mean), np.exp(ci.iloc[:, 0]), np.exp(ci.iloc[:, 1])
real = s[s.index >= corte]
def metricas(r, p):
    e = r.values - p.values
    return np.mean(np.abs(e / r.values)) * 100, np.sqrt(np.mean(e ** 2))
mape_a, rmse_a = metricas(real, pred)
cob_a = np.mean((real.values >= lo.values) & (real.values <= hi.values)) * 100

ref = s.shift(12)[s.index >= corte]
mape_r, rmse_r = metricas(real, ref)

mp = leer("""SELECT m.valor FROM gold.fact_metrica_modelo m JOIN gold.dim_modelo d ON d.modelo_key = m.modelo_key
             WHERE d.codigo_modelo = 'PROPHET_FOB_NT' AND m.metrica IN ('MAPE %', 'RMSE USD') AND m.conjunto = 'Prueba 2025'
             ORDER BY m.metrica""").valor.astype(float).tolist()
tabla = pd.DataFrame({"modelo": ["Prophet", f"ARIMA SARIMAX{orden}x{orden_est}", "Referencia ingenua estacional"],
                      "MAPE %": [mp[0], mape_a, mape_r], "RMSE MM USD": [mp[1] / 1e6, rmse_a / 1e6, rmse_r / 1e6]}).round(2)
print(tabla.to_string(index=False))
candidatos = tabla.iloc[:2]
ganador = candidatos.loc[candidatos["MAPE %"].idxmin(), "modelo"]
print("Modelo elegido para la decisión D1 (menor MAPE entre Prophet y ARIMA):", ganador)
print("Frente a la referencia: el elegido", "le gana" if candidatos["MAPE %"].min() < mape_r else "NO le gana",
      "en MAPE y", "le gana" if tabla.set_index("modelo").loc[ganador, "RMSE MM USD"] < rmse_r / 1e6 else "NO le gana", "en RMSE")

pp = leer("""SELECT f.fecha_key, f.pronostico_usd FROM gold.fact_pronostico f JOIN gold.dim_modelo d ON d.modelo_key = f.modelo_key
             WHERE d.codigo_modelo = 'PROPHET_FOB_NT' AND f.tipo_periodo = 'Prueba' ORDER BY f.fecha_key""")
fig, ax = plt.subplots(figsize=(10, 4.5))
ax.plot(s[s.index >= "2023-01-01"] / 1e6, "k-o", ms=3, label="Real")
ax.plot(real.index, pp.pronostico_usd.astype(float).values / 1e6, "b--", label=f"Prophet (MAPE {mp[0]:.1f} %)")
ax.plot(real.index, pred / 1e6, "r--", label=f"ARIMA (MAPE {mape_a:.1f} %)")
ax.fill_between(real.index, lo / 1e6, hi / 1e6, color="r", alpha=.12, label="IC 95 % ARIMA")
ax.plot(real.index, ref / 1e6, ":", color="gray", label=f"Ingenuo estacional (MAPE {mape_r:.1f} %)")
ax.set_title("Prueba 2025: real vs. Prophet vs. ARIMA"); ax.set_ylabel("MM USD"); ax.legend()
fig.tight_layout(); fig.savefig(FIG / "02_comparacion.png", dpi=120); plt.close(fig)

with warnings.catch_warnings():
    warnings.simplefilter("ignore")
    rf = SARIMAX(y, order=orden, seasonal_order=orden_est).fit(disp=False)
ff = rf.get_forecast(steps=12); cf = ff.conf_int(alpha=0.05)

ka = modelo_key("ARIMA_FOB_NT", "ARIMA (SARIMAX)", "D1", "FOB mensual no tradicional (log); prueba 2025",
                f"order={orden}, seasonal_order={orden_est}, AIC={aic:.1f}", int(ganador.startswith("ARIMA")))
kr = modelo_key("NAIVE_FOB_NT", "Ingenuo estacional", "D1", "Referencia: mismo mes del año anterior", "lag=12", 0)
with motor().begin() as c:
    c.execute(text("UPDATE gold.dim_modelo SET es_elegido = :e WHERE codigo_modelo = 'PROPHET_FOB_NT'"),
              dict(e=int(ganador == "Prophet")))
def filas(mk, idx, tipo, real_v, p, l, h):
    return pd.DataFrame({"modelo_key": mk, "fecha_key": idx.strftime("%Y%m%d").astype(int), "tipo_periodo": tipo,
                         "valor_real_usd": real_v, "pronostico_usd": np.asarray(p), "limite_inferior_usd": l,
                         "limite_superior_usd": h})
aj = np.exp(res.fittedvalues[13:])
guardar(pd.concat([filas(ka, aj.index, "Entrenamiento", s[aj.index].values, aj.values, None, None),
                   filas(ka, real.index, "Prueba", real.values, pred.values, lo.values, hi.values),
                   filas(ka, ff.predicted_mean.index, "Futuro", None, np.exp(ff.predicted_mean).values,
                         np.exp(cf.iloc[:, 0]).values, np.exp(cf.iloc[:, 1]).values)]), "fact_pronostico", ka)
guardar(filas(kr, real.index, "Prueba", real.values, ref.values, None, None), "fact_pronostico", kr)
guardar(pd.DataFrame({"modelo_key": ka, "metrica": ["MAPE %", "RMSE USD", "Cobertura IC95 %", "AIC", "Ljung-Box p"],
                      "conjunto": ["Prueba 2025"] * 3 + ["Entrenamiento"] * 2,
                      "valor": [mape_a, rmse_a, cob_a, aic, p_lb]}), "fact_metrica_modelo", ka)
guardar(pd.DataFrame({"modelo_key": kr, "metrica": ["MAPE %", "RMSE USD"], "conjunto": ["Prueba 2025"] * 2,
                      "valor": [mape_r, rmse_r]}), "fact_metrica_modelo", kr)