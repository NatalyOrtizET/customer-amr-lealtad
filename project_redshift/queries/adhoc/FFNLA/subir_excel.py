"""
Sube los 2 Excel completos a tablas temporales en Redshift.

Tablas creadas:
- #tmp_ffnam_mkam_opla  (de FFNAM_MKAM_OPLA_FIN.xlsx)
- #tmp_ffnla_mkla_opam  (de FFNLA_MKLA_OPAM_FIN.xlsx)

Todas las columnas del Excel se suben tal cual.
"""

import os
import re
import sys
import logging
from pathlib import Path

import pandas as pd

os.environ["ENVIRONMENT"] = "PROD"

PROJECT_ROOT = Path(__file__).resolve().parent.parent.parent.parent
sys.path.insert(0, str(PROJECT_ROOT))

from connection.redshift_connection import RedshiftConnection

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger(__name__)

BASE_DIR = Path(__file__).resolve().parent
INPUT_DIR = BASE_DIR / "input"

ARCHIVOS = [
    {
        "excel": INPUT_DIR / "FFNAM_MKAM_OPLA_FIN.xlsx",
        "tabla": "ldz_cust_eng.ldz_FFNAM_MKAM_OPLA",
        "nombre": "FFNAM_MKAM_OPLA",
    },
    {
        "excel": INPUT_DIR / "FFNLA_MKLA_OPAM_FIN.xlsx",
        "tabla": "ldz_cust_eng.ldz_FFNLA_MKLA_OPAM",
        "nombre": "FFNLA_MKLA_OPAM",
    },
]

BATCH_SIZE = 1000


def decodificar_xml_escape(valor) -> str:
    if pd.isna(valor):
        return valor
    valor = str(valor)
    return re.sub(r'_x([0-9A-Fa-f]{4})_', lambda m: chr(int(m.group(1), 16)), valor)


def limpiar_dataframe(df: pd.DataFrame) -> pd.DataFrame:
    df.columns = [decodificar_xml_escape(c) for c in df.columns]
    df.columns = df.columns.str.lower().str.strip()
    for col in df.select_dtypes(include=["object"]).columns:
        df[col] = df[col].apply(decodificar_xml_escape)
    return df


def ejecutar_ddl(conn, sql):
    cursor = conn._connection.cursor()
    cursor.execute(sql)
    cursor.close()


def escapar_valor(val) -> str:
    if pd.isna(val):
        return "NULL"
    val = str(val).replace("'", "''")
    return f"'{val}'"


def crear_tabla(conn, df: pd.DataFrame, tabla: str):
    """Crea la tabla temporal y sube todo el DataFrame."""

    # Tipos por columna
    tipos = {
        "ffn": "VARCHAR(50)",
        "ticket": "VARCHAR(50)",
        "cupon": "VARCHAR(10)",
        "origen": "VARCHAR(10)",
        "destino": "VARCHAR(10)",
        "pnr": "VARCHAR(10)",
        "fecha vuelo": "VARCHAR(20)",
        "clase reservacion": "VARCHAR(10)",
        "aerolinea mercadea": "VARCHAR(10)",
        "aerolinea opera": "VARCHAR(10)",
        "ticket_norm": "VARCHAR(20)",
        "valcpn_rvn": "VARCHAR(30)",
    }

    cols_def = []
    col_names = []
    for col in df.columns:
        tipo = tipos.get(col, "VARCHAR(100)")
        col_sql = col.replace(" ", "_")
        cols_def.append(f"{col_sql} {tipo}")
        col_names.append(col_sql)

    # Crear tabla
    ejecutar_ddl(conn, f"DROP TABLE IF EXISTS {tabla}")
    ejecutar_ddl(conn, f"CREATE TABLE {tabla} ({', '.join(cols_def)})")
    logger.info(f"  Tabla creada: {tabla} ({len(cols_def)} columnas)")

    # Insertar por lotes
    total_lotes = (len(df) + BATCH_SIZE - 1) // BATCH_SIZE
    for i in range(0, len(df), BATCH_SIZE):
        lote = df.iloc[i : i + BATCH_SIZE]
        lote_num = (i // BATCH_SIZE) + 1

        rows = []
        for _, row in lote.iterrows():
            valores = ", ".join(escapar_valor(row[col]) for col in df.columns)
            rows.append(f"({valores})")

        sql = f"INSERT INTO {tabla} ({', '.join(col_names)}) VALUES {', '.join(rows)}"
        ejecutar_ddl(conn, sql)

        if lote_num % 5 == 0 or lote_num == total_lotes:
            logger.info(f"    Lote {lote_num}/{total_lotes}")

    logger.info(f"  {len(df)} registros insertados")


def main():
    logger.info("Subiendo Excel a Redshift (tablas temporales)")

    with RedshiftConnection() as conn:
        for config in ARCHIVOS:
            logger.info(f"{'='*50}")
            logger.info(f"{config['nombre']}")

            if not config["excel"].exists():
                logger.error(f"  No encontrado: {config['excel']}")
                continue

            df = pd.read_excel(config["excel"], engine="openpyxl")
            df = limpiar_dataframe(df)
            logger.info(f"  Leído: {len(df)} registros")
            logger.info(f"  Columnas: {list(df.columns)}")

            crear_tabla(conn, df, config["tabla"])

            # Verificar
            df_cnt = conn.execute_query(
                f"SELECT COUNT(*) as cnt FROM {config['tabla']}",
                query_name="count",
            )
            logger.info(f"  Verificación: {df_cnt['cnt'].iloc[0]} registros OK")

            # Muestra 5 registros
            df_sample = conn.execute_query(
                f"SELECT * FROM {config['tabla']} LIMIT 5",
                query_name="sample",
            )
            print(f"\n  Muestra {config['tabla']}:")
            print(df_sample.to_string(index=False))
            print()

    logger.info("Listo. Tablas temporales creadas.")


if __name__ == "__main__":
    main()
