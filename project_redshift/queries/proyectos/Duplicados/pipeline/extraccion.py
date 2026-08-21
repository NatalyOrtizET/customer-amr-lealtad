"""
Fase 1: Extracción desde Redshift y persistencia en Parquet.

Ejecuta la query SQL de candidatos y guarda el resultado
en un archivo parquet local para procesamiento posterior.
"""

import logging
from pathlib import Path

import polars as pl

from connection.redshift_connection import RedshiftConnection

logger = logging.getLogger(__name__)

# Ruta al archivo SQL de extracción
SQL_DIR = Path(__file__).resolve().parent.parent / "sql"
SQL_FILE = SQL_DIR / "duplicados.sql"


def _cargar_query() -> str:
    """
    Lee el archivo SQL de extracción.

    Si necesitas modificar la query, edita directamente:
        queries/proyectos/Duplicados/sql/duplicados.sql

    Returns:
        Contenido del archivo SQL como string.
    """
    if not SQL_FILE.exists():
        raise FileNotFoundError(
            f"No se encontró el archivo SQL: {SQL_FILE}\n"
            f"Verifica que exista en la carpeta sql/"
        )
    return SQL_FILE.read_text(encoding="utf-8")


def extraer_candidatos(output_path: Path) -> None:
    """
    Extrae candidatos a duplicados desde Redshift y los guarda en parquet.

    Args:
        output_path: Ruta donde guardar el archivo parquet resultante.
    """
    sql = _cargar_query()
    logger.info(f"Query cargada desde: {SQL_FILE.name}")

    # Conectar y ejecutar
    with RedshiftConnection() as rs:
        logger.info("Ejecutando query de extracción en Redshift (PROD)...")
        df_pandas = rs.execute_query(sql, query_name="candidatos_duplicados")

    logger.info(f"Registros extraídos: {len(df_pandas):,}")

    # Convertir a Polars y guardar como parquet
    df_polars = pl.from_pandas(df_pandas)
    df_polars.write_parquet(output_path)

    logger.info(f"Datos guardados en: {output_path}")
    logger.info(f"Tamaño del archivo: {output_path.stat().st_size / 1024 / 1024:.1f} MB")
