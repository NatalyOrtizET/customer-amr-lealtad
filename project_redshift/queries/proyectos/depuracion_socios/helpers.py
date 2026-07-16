"""
Funciones auxiliares para el proyecto Depuración de Socios.

Contiene utilidades reutilizables específicas de este proyecto.
"""

import pandas as pd
from pathlib import Path


def identificar_golden_record(df_golden: pd.DataFrame) -> pd.DataFrame:
    """
    Filtra únicamente los golden records (ranking = 1).

    Args:
        df_golden: DataFrame con todos los rankings de socios.

    Returns:
        DataFrame con solo los registros maestros.
    """
    return df_golden[df_golden["ranking"] == 1].copy()


def calcular_millas_consolidadas(
    df_acumulaciones: pd.DataFrame, df_duplicados: pd.DataFrame
) -> pd.DataFrame:
    """
    Consolida las millas de socios duplicados en el golden record.

    Args:
        df_acumulaciones: DataFrame con acumulaciones por socio.
        df_duplicados: DataFrame con la relación original-duplicado.

    Returns:
        DataFrame con millas consolidadas por socio golden.
    """
    # Agrupar millas por grupo de duplicados
    grupos = df_duplicados.groupby("socio_id_original")["socio_id_duplicado"].apply(list)

    consolidado = []
    for original, duplicados in grupos.items():
        ids_grupo = [original] + duplicados
        millas_grupo = df_acumulaciones[
            df_acumulaciones["socio_id"].isin(ids_grupo)
        ]["millas_totales"].sum()

        consolidado.append({
            "socio_id_golden": original,
            "millas_consolidadas": millas_grupo,
            "socios_fusionados": len(ids_grupo),
        })

    return pd.DataFrame(consolidado)


def exportar_resultados(
    df: pd.DataFrame,
    nombre: str,
    formato: str = "xlsx",
    output_dir: Path | None = None,
) -> Path:
    """
    Exporta un DataFrame al formato especificado.

    Args:
        df: DataFrame a exportar.
        nombre: Nombre del archivo (sin extensión).
        formato: Formato de salida (xlsx, csv, parquet, json).
        output_dir: Directorio de salida. Si None, usa exports/.

    Returns:
        Path al archivo generado.
    """
    if output_dir is None:
        output_dir = Path(__file__).resolve().parent.parent.parent.parent / "exports"

    output_dir.mkdir(parents=True, exist_ok=True)
    filepath = output_dir / f"{nombre}.{formato}"

    if formato == "xlsx":
        df.to_excel(filepath, index=False, engine="openpyxl")
    elif formato == "csv":
        df.to_csv(filepath, index=False, encoding="utf-8")
    elif formato == "parquet":
        df.to_parquet(filepath, index=False)
    elif formato == "json":
        df.to_json(filepath, orient="records", force_ascii=False, indent=2)
    else:
        raise ValueError(f"Formato no soportado: {formato}")

    print(f"Exportado: {filepath}")
    return filepath
