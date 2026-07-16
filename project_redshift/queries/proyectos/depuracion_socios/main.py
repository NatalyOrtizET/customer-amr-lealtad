"""
Proyecto: Depuración de Socios
Tipo: Proyecto

Detecta socios duplicados, identifica golden records
y consolida millas/segmentos.
"""

import pandas as pd
from helpers import (
    identificar_golden_record,
    calcular_millas_consolidadas,
    exportar_resultados,
)


def run(dataframes: dict[str, pd.DataFrame], config: dict) -> None:
    """
    Punto de entrada del proyecto.

    Args:
        dataframes: Diccionario con los DataFrames resultantes de las queries.
        config: Configuración del análisis desde config.json.
    """
    # Acceder a los DataFrames
    df_universo = dataframes["universo"]
    df_duplicados = dataframes["duplicados"]
    df_golden = dataframes["golden_record"]
    df_vuelos = dataframes["vuelos"]
    df_acumulaciones = dataframes["acumulaciones"]

    # --- Procesamiento ---
    print(f"\n{'='*60}")
    print(f"PROYECTO: {config.get('name', 'depuracion_socios')}")
    print(f"{'='*60}")

    # 1. Resumen general
    print(f"\nUniverso total: {len(df_universo):,} socios")
    print(f"Pares duplicados detectados: {len(df_duplicados):,}")

    # 2. Identificar golden records
    df_masters = identificar_golden_record(df_golden)
    print(f"Golden records identificados: {len(df_masters):,}")

    # 3. Consolidar millas
    df_consolidado = calcular_millas_consolidadas(df_acumulaciones, df_duplicados)
    print(f"Socios con millas consolidadas: {len(df_consolidado):,}")

    # 4. Exportar resultados
    export_format = config.get("params", {}).get("export_format", "xlsx")

    exportar_resultados(df_duplicados, "duplicados_detectados", export_format)
    exportar_resultados(df_masters, "golden_records", export_format)
    exportar_resultados(df_consolidado, "millas_consolidadas", export_format)

    print(f"\n{'='*60}")
    print("Proyecto completado. Resultados exportados en /exports/")
