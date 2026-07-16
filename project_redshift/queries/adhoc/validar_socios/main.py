"""
Análisis: Validar Socios
Tipo: Ad Hoc

Validación del universo de socios, sus vuelos recientes
y estatus elite.
"""

import pandas as pd


def run(dataframes: dict[str, pd.DataFrame], config: dict) -> None:
    """
    Punto de entrada del análisis.

    Args:
        dataframes: Diccionario con los DataFrames resultantes de las queries.
        config: Configuración del análisis desde config.json.
    """
    # Acceder a los DataFrames
    df_universo = dataframes["universo"]
    df_vuelos = dataframes["vuelos"]
    df_elite = dataframes["elite"]

    # --- Procesamiento ---
    print(f"\n{'='*50}")
    print(f"ANÁLISIS: {config.get('name', 'validar_socios')}")
    print(f"{'='*50}")

    # Resumen del universo
    print(f"\nTotal socios activos: {len(df_universo):,}")
    print(f"Total registros de vuelos: {len(df_vuelos):,}")
    print(f"Total socios elite: {len(df_elite):,}")

    # Socios con vuelos
    socios_con_vuelos = df_vuelos["socio_id"].nunique()
    print(f"\nSocios con vuelos (últimos 12 meses): {socios_con_vuelos:,}")

    # Distribución elite
    if not df_elite.empty:
        print("\nDistribución por nivel elite:")
        print(df_elite["nivel_elite"].value_counts().to_string())

    print(f"\n{'='*50}")
    print("Análisis completado.")
