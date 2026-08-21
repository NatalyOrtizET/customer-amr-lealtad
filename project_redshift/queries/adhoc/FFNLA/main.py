"""
FFNLA - Enriquecimiento de Excel con precio y números de socio.

Flujo completo en una sola sesión de Redshift:
1. Subir Excel completo → tabla temporal
2. INNER JOIN tabla temporal con query original (por ticket, origen, destino, fecha, pnr)
   → obtiene num_uniid, valcpn_rvn, editcode
3. Con los uniids resultantes → CAT_NUM_SOCIO filtrado → deltas, aeromexico, latam
4. SELECT final juntando todo → bajar a CSV
"""

import os
import re
import sys
import logging
from pathlib import Path

import pandas as pd

# Forzar ambiente PROD
os.environ["ENVIRONMENT"] = "PROD"

PROJECT_ROOT = Path(__file__).resolve().parent.parent.parent.parent
sys.path.insert(0, str(PROJECT_ROOT))

from connection.redshift_connection import RedshiftConnection

# ─── Configuración ───────────────────────────────────────────────────────────
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger(__name__)

BASE_DIR = Path(__file__).resolve().parent
INPUT_DIR = BASE_DIR / "input"
OUTPUT_DIR = BASE_DIR / "output"
OUTPUT_DIR.mkdir(exist_ok=True)

ARCHIVOS = [
    {
        "excel": INPUT_DIR / "FFNAM_MKAM_OPLA_FIN.xlsx",
        "tabla_temp": "#tmp_ffnam_mkam_opla",
        "nombre": "FFNAM_MKAM_OPLA",
        "rcin": 33,
        "typeuse": "I",
        "output": OUTPUT_DIR / "FFNAM_MKAM_OPLA_RESULTADO.csv",
    },
    {
        "excel": INPUT_DIR / "FFNLA_MKLA_OPAM_FIN.xlsx",
        "tabla_temp": "#tmp_ffnla_mkla_opam",
        "nombre": "FFNLA_MKLA_OPAM",
        "rcin": 31,
        "typeuse": "T",
        "output": OUTPUT_DIR / "FFNLA_MKLA_OPAM_RESULTADO.csv",
    },
]

BATCH_SIZE = 1000


# ─── Utilidades ──────────────────────────────────────────────────────────────

def decodificar_xml_escape(valor) -> str:
    """Decodifica encoding XML de openpyxl."""
    if pd.isna(valor):
        return valor
    valor = str(valor)
    return re.sub(r'_x([0-9A-Fa-f]{4})_', lambda m: chr(int(m.group(1), 16)), valor)


def limpiar_dataframe(df: pd.DataFrame) -> pd.DataFrame:
    """Decodifica encoding XML en columnas y valores."""
    df.columns = [decodificar_xml_escape(c) for c in df.columns]
    df.columns = df.columns.str.lower().str.strip()
    for col in df.select_dtypes(include=["object"]).columns:
        df[col] = df[col].apply(decodificar_xml_escape)
    return df


def ejecutar_ddl(conn: RedshiftConnection, sql: str) -> None:
    """Ejecuta DDL que no retorna resultados."""
    cursor = conn._connection.cursor()
    cursor.execute(sql)
    cursor.close()


def escapar_valor(val) -> str:
    """Escapa un valor para SQL."""
    if pd.isna(val):
        return "NULL"
    val = str(val).replace("'", "''")
    return f"'{val}'"


# ─── Paso 1: Crear tabla temporal con todo el Excel ──────────────────────────

def crear_tabla_temporal(conn: RedshiftConnection, df: pd.DataFrame, tabla: str) -> None:
    """Crea tabla temporal con todas las columnas del Excel."""
    columnas_sql = {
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
    for col in df.columns:
        tipo = columnas_sql.get(col, "VARCHAR(100)")
        col_name = col.replace(" ", "_")
        cols_def.append(f"{col_name} {tipo}")

    ejecutar_ddl(conn, f"DROP TABLE IF EXISTS {tabla}")
    ejecutar_ddl(conn, f"CREATE TEMPORARY TABLE {tabla} ({', '.join(cols_def)})")
    logger.info(f"  Tabla {tabla} creada con {len(cols_def)} columnas")

    total_lotes = (len(df) + BATCH_SIZE - 1) // BATCH_SIZE
    col_names = [col.replace(" ", "_") for col in df.columns]

    for i in range(0, len(df), BATCH_SIZE):
        lote = df.iloc[i : i + BATCH_SIZE]
        lote_num = (i // BATCH_SIZE) + 1

        rows = []
        for _, row in lote.iterrows():
            valores = ", ".join(escapar_valor(row[col]) for col in df.columns)
            rows.append(f"({valores})")

        ejecutar_ddl(conn, f"INSERT INTO {tabla} ({', '.join(col_names)}) VALUES {', '.join(rows)}")

        if lote_num % 5 == 0 or lote_num == total_lotes:
            logger.info(f"    Lote {lote_num}/{total_lotes}")

    logger.info(f"  {len(df)} registros insertados en {tabla}")


# ─── Paso 2: JOIN tabla temporal con query original ──────────────────────────

def construir_query_join(tabla_temp: str, rcin: int, typeuse: str) -> str:
    """
    Construye la query que hace INNER JOIN entre la tabla temporal y las tablas
    de Redshift, filtrada por los registros del Excel.

    JOIN por: ticket_norm = txt_primarydocnbr, origen, destino, fecha_vuelo, pnr
    """
    return f"""
    SELECT DISTINCT
        tmp.*,
        u.num_uniid,
        a.vendorcode,
        a.frequenttravelernbr AS num_socio_vuelo,
        e.editcode,
        r.valcpn_rvn AS valcpn_rvn_query
    FROM {tabla_temp} tmp
        INNER JOIN mdz_cust_eng.mdz_masters_ressuptktpax_tr b
            ON b.txt_primarydocnbr = tmp.ticket_norm
            AND b.txt_doctypecode = 'TKT'
            AND b.txt_docstatuscode IN ('A', 'E')
        INNER JOIN mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr u
            ON b.txt_pnrkey_id = u.txt_pnrkey_id
            AND b.dt_pnrcreatedate = u.dt_pnrcreatedate
        INNER JOIN stg_sabre.cdd_acspaxflight a
            ON a.pnrlocatorid = b.txt_pnrlocatorid
            AND a.pnrcreatedate = b.dt_pnrcreatedate
            AND a.onbrdind = 'Y'
            AND a.paxpnrorigin = tmp.origen
            AND a.paxpnrdest = tmp.destino
            AND CAST(a.servicestartdate AS VARCHAR) LIKE REPLACE(tmp.fecha_vuelo, '-', '') || '%'
        LEFT JOIN stg_sabre.cdd_acspaxhistory e
            ON a.pnrlocatorid = e.pnrlocatorid
            AND a.servicestartdate = e.schdservicestartdate
            AND a.paxpnrorigin = e.airlineorigairport
            AND a.paxpnrdest = e.airlinedestairport
            AND a.respaxid = e.paxid
            AND e.editcode IN ('EL','ELP','DLS','DLG','DLP','DLD','LBS','LBL','LPT','LGP','LGD')
        INNER JOIN stg_praxis.bi_int_rec30 r
            ON LPAD(CAST(r.cia AS VARCHAR), 3, '0') || CAST(r.formaserie AS VARCHAR) = b.txt_primarydocnbr
            AND r.rcin = {rcin}
            AND r.typeuse = '{typeuse}'
            AND r.fecuse >= '2023-01-01'
    WHERE a.servicestartdate >= '2023-01-01'
        AND a.servicestartdate < '2026-01-01'
        AND tmp.pnr = b.txt_pnrlocatorid
    """


# ─── Paso 3: Catálogo de socios ─────────────────────────────────────────────

def construir_query_catalogo(tabla_resultado: str) -> str:
    """
    CAT_NUM_SOCIO filtrado por los uniids del resultado del paso 2.
    """
    return f"""
    SELECT
        num_uniid,
        MAX(CASE WHEN vendorcode = 'DL' THEN frequenttravelernbr END) AS deltas,
        MAX(CASE WHEN vendorcode = 'AM' THEN frequenttravelernbr END) AS aeromexico,
        MAX(CASE WHEN vendorcode = 'LA' THEN frequenttravelernbr END) AS latam
    FROM mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr uid
    INNER JOIN stg_sabre.cdd_acspaxflight pxf
        ON uid.txt_pnrlocatorid = pxf.pnrlocatorid
        AND uid.dt_pnrcreatedate = pxf.pnrcreatedate
        AND uid.num_pnrpassengerseqid = pxf.respaxid
    WHERE uid.num_uniid IN (SELECT DISTINCT num_uniid FROM {tabla_resultado})
    GROUP BY num_uniid
    """


# ─── Paso 4: Query final con todo junto ─────────────────────────────────────

def construir_query_final(tabla_resultado: str, tabla_catalogo: str) -> str:
    """SELECT final: resultado + catálogo de socios."""
    return f"""
    SELECT
        r.*,
        c.deltas,
        c.aeromexico,
        c.latam
    FROM {tabla_resultado} r
    LEFT JOIN {tabla_catalogo} c ON r.num_uniid = c.num_uniid
    """


# ─── Procesamiento principal ─────────────────────────────────────────────────

def procesar_archivo(conn: RedshiftConnection, config: dict) -> None:
    excel_path = config["excel"]
    tabla_temp = config["tabla_temp"]
    nombre = config["nombre"]
    rcin = config["rcin"]
    typeuse = config["typeuse"]
    output_path = config["output"]

    tabla_resultado = f"#tmp_resultado_{nombre.lower()}"
    tabla_catalogo = f"#tmp_catalogo_{nombre.lower()}"

    logger.info(f"{'='*60}")
    logger.info(f"Procesando: {nombre}")
    logger.info(f"{'='*60}")

    # ─── Paso 1: Subir Excel a tabla temporal ────────────────────────────────
    if not excel_path.exists():
        logger.error(f"  Archivo no encontrado: {excel_path}")
        return

    df = pd.read_excel(excel_path, engine="openpyxl")
    df = limpiar_dataframe(df)
    logger.info(f"  Excel: {len(df)} registros, columnas: {list(df.columns)}")

    crear_tabla_temporal(conn, df, tabla_temp)

    # Verificar
    df_count = conn.execute_query(f"SELECT COUNT(*) as cnt FROM {tabla_temp}", query_name="count_tmp")
    logger.info(f"  Verificación: {df_count['cnt'].iloc[0]} registros en {tabla_temp}")

    # ─── Paso 2: JOIN tabla temporal con query → resultado con uniid + precio
    logger.info(f"  Paso 2: Ejecutando JOIN con query original...")
    sql_join = construir_query_join(tabla_temp, rcin, typeuse)

    # Guardar resultado en tabla temporal
    ejecutar_ddl(conn, f"DROP TABLE IF EXISTS {tabla_resultado}")
    ejecutar_ddl(conn, f"CREATE TEMPORARY TABLE {tabla_resultado} AS {sql_join}")

    df_count2 = conn.execute_query(f"SELECT COUNT(*) as cnt FROM {tabla_resultado}", query_name="count_resultado")
    logger.info(f"  Resultado JOIN: {df_count2['cnt'].iloc[0]} registros en {tabla_resultado}")

    if df_count2['cnt'].iloc[0] == 0:
        logger.warning("  Sin resultados del JOIN. Exportando Excel sin enriquecer.")
        df.to_csv(output_path, index=False, encoding="utf-8-sig")
        return

    # ─── Paso 3: Catálogo de socios con los uniids encontrados
    logger.info(f"  Paso 3: Creando catálogo de socios...")
    sql_catalogo = construir_query_catalogo(tabla_resultado)

    ejecutar_ddl(conn, f"DROP TABLE IF EXISTS {tabla_catalogo}")
    ejecutar_ddl(conn, f"CREATE TEMPORARY TABLE {tabla_catalogo} AS {sql_catalogo}")

    df_count3 = conn.execute_query(f"SELECT COUNT(*) as cnt FROM {tabla_catalogo}", query_name="count_catalogo")
    logger.info(f"  Catálogo: {df_count3['cnt'].iloc[0]} registros en {tabla_catalogo}")

    # ─── Paso 4: Query final → CSV
    logger.info(f"  Paso 4: Obteniendo resultado final...")
    sql_final = construir_query_final(tabla_resultado, tabla_catalogo)
    df_final = conn.execute_query(sql_final, query_name=f"FINAL_{nombre}")
    logger.info(f"  Resultado final: {len(df_final)} registros")

    # Exportar CSV
    df_final.to_csv(output_path, index=False, encoding="utf-8-sig")
    logger.info(f"  CSV exportado: {output_path}")
    logger.info(f"  Columnas: {list(df_final.columns)}")

    # Limpiar temporales
    ejecutar_ddl(conn, f"DROP TABLE IF EXISTS {tabla_temp}")
    ejecutar_ddl(conn, f"DROP TABLE IF EXISTS {tabla_resultado}")
    ejecutar_ddl(conn, f"DROP TABLE IF EXISTS {tabla_catalogo}")


def main():
    logger.info("Inicio - FFNLA Enriquecimiento completo")

    with RedshiftConnection() as conn:
        for config in ARCHIVOS:
            try:
                procesar_archivo(conn, config)
            except Exception as e:
                logger.error(f"Error procesando {config['nombre']}: {e}", exc_info=True)
                continue

    logger.info("Proceso completado.")


if __name__ == "__main__":
    main()
