"""
Carga el CSV socios_duplicados_act.csv a la tabla temporal #depuracion_universo2
en Redshift usando INSERT por lotes (sin necesidad de S3).

Ejecuta únicamente la creación y carga de #depuracion_universo2,
sin tocar depuracion_completa.sql.

Uso:
    python cargar_universo2.py
"""

import os
import sys
import logging

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", ".."))

import pandas as pd
import psycopg2
from psycopg2.extras import execute_values
from config.settings import get_redshift_config
from config.constants import CONNECTION_TIMEOUT

logging.basicConfig(level=logging.INFO, format="%(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger(__name__)

# Rutas
BASE_DIR = os.path.dirname(__file__)
CSV_PATH = os.path.join(BASE_DIR, "input", "socios_duplicados_act.csv")
SQL_PATH = os.path.join(BASE_DIR, "sql", "crear_universo2.sql")

# Tamaño de lote para inserciones
BATCH_SIZE = 5000


def main():
    if not os.path.exists(CSV_PATH):
        logger.error(f"No se encontró el archivo CSV: {CSV_PATH}")
        sys.exit(1)

    if not os.path.exists(SQL_PATH):
        logger.error(f"No se encontró el archivo SQL: {SQL_PATH}")
        sys.exit(1)

    # Leer DDL desde el archivo SQL
    with open(SQL_PATH, "r", encoding="utf-8") as f:
        create_table_sql = f.read()

    # Leer CSV con pandas
    logger.info(f"Leyendo CSV: {CSV_PATH}...")
    df = pd.read_csv(CSV_PATH, dtype=str, keep_default_na=False)
    logger.info(f"CSV leído: {len(df):,} registros, {len(df.columns)} columnas")
    logger.info(f"Columnas: {list(df.columns)}")

    # Reemplazar strings vacíos con None para que Redshift los tome como NULL
    df = df.replace("", None)

    config = get_redshift_config()

    logger.info("Conectando a Redshift...")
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

        # Crear tabla temporal
        logger.info("Creando tabla temporal #depuracion_universo2...")
        cursor.execute(create_table_sql)
        conn.commit()

        # Preparar INSERT
        columns = df.columns.tolist()
        cols_str = ", ".join(columns)
        insert_sql = f"INSERT INTO #depuracion_universo2 ({cols_str}) VALUES %s"

        # Convertir DataFrame a lista de tuplas
        records = [tuple(row) for row in df.values]
        total = len(records)

        # Insertar por lotes
        logger.info(f"Insertando {total:,} registros en lotes de {BATCH_SIZE:,}...")
        inserted = 0
        for i in range(0, total, BATCH_SIZE):
            batch = records[i : i + BATCH_SIZE]
            execute_values(cursor, insert_sql, batch, page_size=BATCH_SIZE)
            conn.commit()
            inserted += len(batch)
            if inserted % (BATCH_SIZE * 10) == 0 or inserted == total:
                logger.info(f"  Progreso: {inserted:,} / {total:,} ({100*inserted//total}%)")

        # Verificar conteo
        cursor.execute("SELECT COUNT(*) FROM #depuracion_universo2;")
        count = cursor.fetchone()[0]
        logger.info(f"Carga completada: {count:,} registros en #depuracion_universo2")

        # Muestra de datos
        cursor.execute("SELECT * FROM #depuracion_universo2 LIMIT 5;")
        rows = cursor.fetchall()
        cols = [desc[0] for desc in cursor.description]
        logger.info(f"Columnas verificadas: {cols}")
        for row in rows:
            logger.info(row)

        cursor.close()

    except Exception as e:
        conn.rollback()
        logger.error(f"Error durante la carga: {e}")
        raise
    finally:
        conn.close()
        logger.info("Conexión cerrada.")


if __name__ == "__main__":
    main()
