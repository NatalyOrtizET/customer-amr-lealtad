from sktime.forecasting.base import ForecastingHorizon
from sktime.forecasting.theta import ThetaForecaster
import pandas as pd
from datetime import datetime
from pathlib import Path


TIER_FILES = ["ACTIVOS.xlsx", "GOLD.xlsx", "PLATINUM.xlsx", "SILVER.xlsx", "TITANIUM.xlsx"]
FORECAST_PERIODS = 24
SEASONAL_PERIOD = 12


def load_tier_data(filepath: str) -> pd.Series:
    """Carga un archivo Excel de tier y retorna la serie de Socios con indice PeriodIndex."""
    df = pd.read_excel(filepath)
    df = df.set_index("Mes")
    df.index = pd.PeriodIndex(df.index, freq="M")
    return df["Socios"]


def forecast_tier(y: pd.Series, periodo: str) -> pd.Series:
    """Genera forecast de 24 meses usando ThetaForecaster."""
    fh = ForecastingHorizon(
        pd.period_range(periodo, periods=FORECAST_PERIODS, freq="M"),
        is_relative=False,
    )
    forecaster = ThetaForecaster(sp=SEASONAL_PERIOD)
    forecaster.fit(y)
    return forecaster.predict(fh)


def main():
    periodo = datetime.now().strftime("%Y-%m")
    results = {}

    for filepath in TIER_FILES:
        if not Path(filepath).exists():
            print(f"Archivo no encontrado: {filepath}, saltando...")
            continue

        tier_name = Path(filepath).stem
        print(f"Procesando {tier_name}...")

        y = load_tier_data(filepath)
        y_pred = forecast_tier(y, periodo)
        results[tier_name] = y_pred

        print(f"  {tier_name}: {len(y)} meses historicos -> {len(y_pred)} meses forecast")

    # Exportar cada tier a CSV
    for tier_name, y_pred in results.items():
        output_file = f"{tier_name}_forecast.csv"
        y_pred.to_csv(output_file, header=True)
        print(f"  Exportado: {output_file}")

    print(f"\nPeriodo inicio forecast: {periodo}")
    print(f"Tiers procesados: {len(results)}")
    return results


if __name__ == "__main__":
    main()
