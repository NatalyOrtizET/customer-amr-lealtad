"""
Análisis: Ejemplo
Tipo: Ad Hoc

Merge de socios con vuelos AM contra golden record
(mayores de edad con balance positivo).
"""

import pandas as pd
from utils.export import exportar


def run(dataframes: dict[str, pd.DataFrame], config: dict, **kwargs) -> None:
    df_am = dataframes["AM"]
    df_golden = dataframes["golden"]

    export_format = kwargs.get("export_format", "csv")
    verbose = kwargs.get("verbose", False)

    # --- Resumen ---
    print(f"\n{'='*60}")
    print(f"ANÁLISIS: {config.get('name', 'ejemplo')}")
    print(f"{config.get('description', '')}")
    print(f"{'='*60}")
    print(f"\nRegistros vuelos AM: {len(df_am):,}")
    print(f"Registros golden record: {len(df_golden):,}")

    # --- Merge ---
    # df_merge = pd.merge(
    #     df_am,
    #     df_golden,
    #     on="membership_number",
    #     how="inner",
    #     suffixes=("_am", "_golden"),
    # )

    # print(f"\nResultado del merge: {len(df_merge):,} registros")
    # print(f"Socios únicos: {df_merge['membership_number'].nunique():,}")

    # --- Exportar ---
    if not df_merge.empty:
        exportar(df_merge, "ejemplo_merge_socios", formato=export_format)

    print("\nAnálisis completado.")
