"""
Script para subir CSVs de resultados directamente a Redshift.

Sube los archivos del combinado a tablas en ldz_cust_eng.

Ejecución:
    cd project_redshift
    python queries/proyectos/Duplicados/upload_to_redshift.py
"""

import os
import sys
import logging
from pathlib import Path

os.environ["ENVIRONMENT"] = "PROD"

PROJECT_ROOT = Path(__file__).resolve().parent.parent.parent.parent
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

import polars as pl
from config.settings import get_redshift_config
from config.constants import CONNECTION_TIMEOUT, LOG_FORMAT, LOG_DATE_FORMAT

import psycopg2
from psycopg2.extras import execute_values

logging.basicConfig(level=logging.INFO, format=LOG_FORMAT, datefmt=LOG_DATE_FORMAT)
logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Configuración
# ---------------------------------------------------------------------------
SCHEMA = "ldz_cust_eng"
BATCH_SIZE = 5000

# Archivos a subir: (csv_path, table_name)
OUTPUT_DIR = Path(__file__).resolve().parent / "output" / "combinado"
ARCHIVOS = [
    ("socios_descartados_activos.csv", "ldz_socios_descartados_activos"),
    ("socios_duplicados_confirmados_activos.csv", "ldz_socios_duplicados_confirmados_activos"),
    ("socios_duplicados_posibles_activos.csv", "ldz_socios_duplicados_posibles_activos"),
]


def _crear_tabla(cursor, table_name: str, columns: list[str]) -> None:
    """Crea la tabla en Redshift (DROP IF EXISTS + CREATE)."""
    full_table = f"{SCHEMA}.{table_name}"
    cols_ddl = ",\n    ".join([f'"{col}" VARCHAR(500)' for col in columns])

    cursor.execute(f"DROP TABLE IF EXISTS {full_table};")
    cursor.execute(f"""
        CREATE TABLE {full_table} (
            {cols_ddl}
        );
    """)
    logger.info(f"  Tabla {full_table} creada.")


def _insertar_lotes(cursor, table_name: str, df: pl.DataFrame, columns: list[str]) -> None:
    """Inserta datos en lotes usando execute_values."""
    full_table = f"{SCHEMA}.{table_name}"
    cols_str = ", ".join([f'"{col}"' for col in columns])
    insert_sql = f"INSERT INTO {full_table} ({cols_str}) VALUES %s"

    df_str = df.cast({col: pl.Utf8 for col in df.columns})
    rows = df_str.rows()

    total = len(rows)
    insertados = 0

    for i in range(0, total, BATCH_SIZE):
        batch = rows[i:i + BATCH_SIZE]
        execute_values(cursor, insert_sql, batch, page_size=BATCH_SIZE)
        insertados += len(batch)

        if insertados % 50_000 == 0 or insertados == total:
            logger.info(f"    Insertados: {insertados:,}/{total:,}")


def upload_all() -> None:
    """Sube los 3 archivos CSV a Redshift."""
    config = get_redshift_config()

    logger.info(f"Conectando a Redshift ({config['host']})...")
    conn = psycopg2.connect(
        host=config["host"],
        port=config["port"],
        dbname=config["database"],
        user=config["user"],
        password=config["password"],
        connect_timeout=CONNECTION_TIMEOUT,
    )
    conn.autocommit = False

    try:
        cursor = conn.cursor()

        for csv_name, table_name in ARCHIVOS:
            csv_path = OUTPUT_DIR / csv_name

            if not csv_path.exists():
                logger.warning(f"  ⚠ {csv_name} no existe, saltando...")
                continue

            logger.info(f"\n{'='*50}")
            logger.info(f"Subiendo: {csv_name} -> {SCHEMA}.{table_name}")

            df = pl.read_csv(csv_path, infer_schema_length=0)
            logger.info(f"  Registros: {len(df):,}")

            columns = df.columns
            _crear_tabla(cursor, table_name, columns)
            _insertar_lotes(cursor, table_name, df, columns)

            conn.commit()
            logger.info(f"  ✓ {table_name} completada: {len(df):,} registros")

        logger.info(f"\n{'='*50}")
        logger.info("UPLOAD COMPLETADO")
        logger.info("Tablas creadas:")
        for _, table_name in ARCHIVOS:
            logger.info(f"  - {SCHEMA}.{table_name}")

    except Exception as e:
        conn.rollback()
        logger.error(f"Error durante upload: {e}")
        raise
    finally:
        conn.close()
        logger.info("Conexión cerrada.")


if __name__ == "__main__":
    upload_all()
