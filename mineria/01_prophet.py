# 01 · Pronóstico con Prophet (D1: planificación logística mensual)
import warnings, logging
warnings.filterwarnings("ignore")
from pathlib import Path
import numpy as np, pandas as pd, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from prophet import Prophet
from prophet.diagnostics import cross_validation, performance_metrics
from statsmodels.tsa.seasonal import seasonal_decompose
from conexion import leer, modelo_key, guardar
logging.getLogger("cmdstanpy").disabled = True

np.random.seed(42)
FIG = Path("figuras"); FIG.mkdir(exist_ok=True)

serie = leer("SELECT fecha, fob_usd FROM gold.vw_serie_fob_no_tradicional ORDER BY fecha")
serie["fecha"] = pd.to_datetime(serie["fecha"])
df = serie.rename(columns={"fecha": "ds", "fob_usd": "y"})
print(len(df), "meses:", df.ds.min().date(), "a", df.ds.max().date())

desc = seasonal_decompose(df.set_index("ds")["y"] / 1e6, model="multiplicative", period=12)
fig = desc.plot(); fig.set_size_inches(10, 7); fig.suptitle("Descomposición FOB no tradicional (MM USD)")
fig.tight_layout(); fig.savefig(FIG / "01_descomposicion.png", dpi=120); plt.close(fig)

corte = pd.Timestamp("2025-01-01")
train, test = df[df.ds < corte], df[df.ds >= corte]

def nuevo_prophet():
    return Prophet(yearly_seasonality=True, weekly_seasonality=False, daily_seasonality=False,
                   seasonality_mode="multiplicative", changepoint_prior_scale=0.1, interval_width=0.95)

m = nuevo_prophet().fit(train)
pred = m.predict(test[["ds"]])
err = test.y.values - pred.yhat.values
mape = np.mean(np.abs(err / test.y.values)) * 100
rmse = np.sqrt(np.mean(err ** 2))
cobertura = np.mean((test.y.values >= pred.yhat_lower.values) & (test.y.values <= pred.yhat_upper.values)) * 100
print(f"Prophet en prueba 2025 -> MAPE = {mape:.2f} %   RMSE = {rmse/1e6:.2f} MM USD   cobertura IC95 = {cobertura:.0f} %")

cv = cross_validation(m, initial="1460 days", period="182 days", horizon="365 days", parallel=None, disable_tqdm=True)
pm = performance_metrics(cv, rolling_window=1)
mape_cv = float(pm["mape"].iloc[0]) * 100
print(f"Validación cruzada: {cv.cutoff.nunique()} cortes, MAPE promedio = {mape_cv:.2f} %")

fig = m.plot_components(m.predict(df[["ds"]])); fig.set_size_inches(10, 6)
fig.savefig(FIG / "01_prophet_componentes.png", dpi=120); plt.close(fig)

mf = nuevo_prophet().fit(df)
fc = mf.predict(mf.make_future_dataframe(periods=12, freq="MS"))
fig = mf.plot(fc); plt.title("Prophet: FOB no tradicional y pronóstico 2026 (IC 95 %)")
fig.savefig(FIG / "01_prophet_pronostico.png", dpi=120); plt.close(fig)
print(fc[fc.ds >= "2026-01-01"][["ds", "yhat", "yhat_lower", "yhat_upper"]].assign(
    yhat=lambda x: (x.yhat / 1e6).round(1), yhat_lower=lambda x: (x.yhat_lower / 1e6).round(1),
    yhat_upper=lambda x: (x.yhat_upper / 1e6).round(1)).to_string(index=False))

mk = modelo_key("PROPHET_FOB_NT", "Prophet", "D1", "FOB mensual no tradicional; prueba 2025",
                "yearly=True, modo=multiplicative, changepoint_prior_scale=0.1, interval_width=0.95")
def a_filas(tabla, tipo):
    return pd.DataFrame({"modelo_key": mk, "fecha_key": tabla.ds.dt.strftime("%Y%m%d").astype(int),
                         "tipo_periodo": tipo, "valor_real_usd": tabla.get("y"),
                         "pronostico_usd": tabla.yhat.values, "limite_inferior_usd": tabla.yhat_lower.values,
                         "limite_superior_usd": tabla.yhat_upper.values})
ajuste = m.predict(train[["ds"]]).assign(y=train.y.values)
prueba = pred.assign(y=test.y.values)
fut = fc[fc.ds >= "2026-01-01"].assign(y=np.nan)
guardar(pd.concat([a_filas(ajuste, "Entrenamiento"), a_filas(prueba, "Prueba"), a_filas(fut, "Futuro")]),
        "fact_pronostico", mk)
guardar(pd.DataFrame({"modelo_key": mk, "metrica": ["MAPE %", "RMSE USD", "Cobertura IC95 %", "MAPE % (validación cruzada)"],
                      "conjunto": ["Prueba 2025", "Prueba 2025", "Prueba 2025", "CV"],
                      "valor": [mape, rmse, cobertura, mape_cv]}), "fact_metrica_modelo", mk)