"""
╔══════════════════════════════════════════════════════════════════╗
║   AD-HOC: UNIR EXCEL CON SQL                                     ║
║   Agrega vendorcode, frequenttravelernbr, editcode              ║
║   a los archivos de entrada (LA y AM)                            ║
║                                                                  ║
║   Lógica:                                                        ║
║   - vendorcode, frequenttravelernbr → stg_sabre.cdd_acspaxflight║
║   - editcode       → stg_sabre.cdd_acspaxhistory                ║
║                                                                  ║
║   Cruce: PNR + FECHA VUELO + ORIGEN + DESTINO (del Excel)       ║
║   valcpn_rvn ya viene en los archivos de entrada, no se toca    ║
╚══════════════════════════════════════════════════════════════════╝

Uso:
    python adhoc/FFNLA/unir_excel_sql.py
"""

import os
import re
import sys
import pandas as pd

# Asegurar path del proyecto raíz
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

from conexion import conectar

# ============================================================
# CONFIGURACIÓN
# ============================================================

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUTPUT_DIR = os.path.join(SCRIPT_DIR, "output")

# Archivos de entrada
ARCHIVOS = [
    {
        "nombre": "FFNAM_MKAM_OPLA (FFN AM, Opera LA)",
        "excel": os.path.join(SCRIPT_DIR, "FFNAM_MKAM_OPLA_FIN.xlsx"),
        "output": os.path.join(OUTPUT_DIR, "FFNAM_MKAM_OPLA_RESULTADO.xlsx"),
        "ffn_length": 11,  # AM = 11 caracteres
    },
    {
        "nombre": "FFNLA_MKLA_OPAM (FFN LA, Opera AM)",
        "excel": os.path.join(SCRIPT_DIR, "FFNLA_MKLA_OPAM_FIN.xlsx"),
        "output": os.path.join(OUTPUT_DIR, "FFNLA_MKLA_OPAM_RESULTADO.xlsx"),
        "ffn_length": 12,  # LA = 12 caracteres
    },
]

# Mapeo de editcode a nombre de nivel LATAM
EDITCODE_MAP = {
    "LBS": "LATAM BLACK SIGNATURE",
    "LBL": "LATAM BLACK",
    "LPT": "LATAM PLATINUM",
    "LGP": "LATAM GOLD PLUS",
    "LGD": "LATAM GOLD",
}


# ============================================================
# QUERY SQL: vendorcode, frequenttravelernbr, editcode
# Cruce por PNR + fecha vuelo + origen + destino
# ============================================================

QUERY_VUELOS = """
SELECT DISTINCT
    a.pnrlocatorid AS pnr_sql,
    a.servicestartdate,
    a.paxpnrorigin AS origen_sql,
    a.paxpnrdest AS destino_sql,
    a.vendorcode,
    a.frequenttravelernbr,
    e.editcode
FROM stg_sabre.cdd_acspaxflight a
    LEFT JOIN stg_sabre.cdd_acspaxhistory e
        ON a.pnrlocatorid = e.pnrlocatorid
        AND a.servicestartdate = e.schdservicestartdate
        AND a.paxpnrorigin = e.airlineorigairport
        AND a.paxpnrdest = e.airlinedestairport
        AND a.respaxid = e.paxid
        AND e.editcode IN ('EL', 'ELP', 'DLS', 'DLG', 'DLP', 'DLD',
                           'LBS', 'LBL', 'LPT', 'LGP', 'LGD')
WHERE a.onbrdind = 'Y'
    AND a.servicestartdate >= '2023-01-01'
    AND a.servicestartdate < '2026-01-01'
    AND a.pnrlocatorid IN ({pnrs_placeholder})
"""


# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

def decode_xlsx_escape(val):
    """Decodifica escapes de XML tipo _xHHHH_ que openpyxl deja en los valores."""
    if pd.isna(val):
        return val
    val = str(val)
    def replacer(m):
        return chr(int(m.group(1), 16))
    return re.sub(r'_x([0-9A-Fa-f]{4})_', replacer, val)


def cargar_excel(ruta: str) -> pd.DataFrame:
    """Lee el archivo Excel de entrada y decodifica escapes XML."""
    print("  📂 Leyendo archivo Excel de entrada...")
    if not os.path.exists(ruta):
        raise FileNotFoundError(f"No se encontró el archivo: {ruta}")
    df = pd.read_excel(ruta, dtype=str)

    # Decodificar escapes _xHHHH_ en nombres de columnas y valores
    df.columns = [decode_xlsx_escape(c) for c in df.columns]
    for col in df.columns:
        df[col] = df[col].apply(decode_xlsx_escape)

    print(f"     Registros: {len(df):,}")
    print(f"     Columnas: {list(df.columns)}")
    return df


def normalizar_fecha_vuelo(df: pd.DataFrame) -> pd.DataFrame:
    """Convierte FECHA VUELO de formato YYYYMMDD a YYYY-MM-DD para comparar con SQL."""
    df["fecha_vuelo_sql"] = pd.to_datetime(df["FECHA VUELO"], format="%Y%m%d", errors="coerce").dt.strftime("%Y-%m-%d")
    return df


def ejecutar_por_lotes(conn, query_template: str, valores: list, placeholder: str, batch_size: int = 5000) -> pd.DataFrame:
    """Ejecuta query con filtro IN en lotes."""
    resultados = []
    total_lotes = (len(valores) + batch_size - 1) // batch_size

    for i in range(0, len(valores), batch_size):
        lote = valores[i:i + batch_size]
        num_lote = (i // batch_size) + 1
        print(f"       Lote {num_lote}/{total_lotes} ({len(lote):,} valores)...")

        valores_str = ", ".join([f"'{v}'" for v in lote])
        query = query_template.replace(placeholder, valores_str)
        df_lote = pd.read_sql(query, conn)
        resultados.append(df_lote)
        print(f"         → {len(df_lote):,} registros")

    if resultados:
        return pd.concat(resultados, ignore_index=True)
    return pd.DataFrame()


def procesar_archivo(config: dict, conn):
    """Procesa un archivo de entrada completo."""
    nombre = config["nombre"]
    print(f"\n{'━' * 65}")
    print(f"  Procesando: {nombre}")
    print(f"{'━' * 65}")

    # 1. Cargar Excel
    print("\n  [1/3] Cargando Excel...")
    df = cargar_excel(config["excel"])
    registros_entrada = len(df)

    # 2. Normalizar campos
    print("\n  [2/3] Normalizando campos...")
    df = normalizar_fecha_vuelo(df)

    print(f"     Ejemplo PNR: {df['PNR'].head(3).tolist()}")
    print(f"     Ejemplo fecha_vuelo_sql: {df['fecha_vuelo_sql'].head(3).tolist()}")
    print(f"     Ejemplo ORIGEN: {df['ORIGEN'].head(3).tolist()}")
    print(f"     Ejemplo DESTINO: {df['DESTINO'].head(3).tolist()}")

    # 3. Obtener vendorcode, frequenttravelernbr, editcode
    print(f"\n  [3/3] Obteniendo vendorcode, frequenttravelernbr, editcode...")
    pnrs_unicos = df["PNR"].dropna().unique().tolist()
    print(f"     PNRs únicos: {len(pnrs_unicos):,}")

    df_vuelos = ejecutar_por_lotes(conn, QUERY_VUELOS, pnrs_unicos, "{pnrs_placeholder}")
    print(f"     Registros vuelos: {len(df_vuelos):,}")

    # ── MERGE: vendorcode, frequenttravelernbr, editcode por PNR+fecha+origen+destino ──
    print("\n  🔗 Merge: Excel + vuelos (por PNR + fecha + origen + destino)...")

    if not df_vuelos.empty:
        # Normalizar fecha en SQL para comparar
        df_vuelos["servicestartdate"] = pd.to_datetime(
            df_vuelos["servicestartdate"], errors="coerce"
        ).dt.strftime("%Y-%m-%d")

        # Dedup vuelos para no multiplicar filas
        df_vuelos_dedup = df_vuelos.drop_duplicates(
            subset=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"]
        )
        print(f"     Registros vuelos dedup: {len(df_vuelos_dedup):,} (de {len(df_vuelos):,})")

        df = df.merge(
            df_vuelos_dedup[["pnr_sql", "servicestartdate", "origen_sql", "destino_sql",
                             "vendorcode", "frequenttravelernbr", "editcode"]],
            left_on=["PNR", "fecha_vuelo_sql", "ORIGEN", "DESTINO"],
            right_on=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"],
            how="left"
        )
        # Limpiar columnas auxiliares del merge
        cols_drop = ["pnr_sql", "servicestartdate", "origen_sql", "destino_sql", "fecha_vuelo_sql"]
        df.drop(columns=[c for c in cols_drop if c in df.columns], inplace=True)

        matches_vuelos = df["vendorcode"].notna().sum()
        print(f"     Con vendorcode: {matches_vuelos:,} / {len(df):,}")

        # Normalizar frequenttravelernbr a longitud correcta con ceros a la izquierda
        ffn_len = config["ffn_length"]
        df["frequenttravelernbr"] = df["frequenttravelernbr"].apply(
            lambda x: str(x).strip().zfill(ffn_len) if pd.notna(x) else x
        )
        print(f"     frequenttravelernbr normalizado a {ffn_len} chars")

        # Mapear editcode a nombre descriptivo
        df["nivel_latam"] = df["editcode"].map(EDITCODE_MAP)
    else:
        df["vendorcode"] = None
        df["frequenttravelernbr"] = None
        df["editcode"] = None
        df["nivel_latam"] = None
        if "fecha_vuelo_sql" in df.columns:
            df.drop(columns=["fecha_vuelo_sql"], inplace=True)
        print("     ⚠️  No se obtuvieron datos de vuelos")

    # ── Validar y exportar ──
    registros_salida = len(df)
    print(f"\n  📊 Resumen:")
    print(f"     Registros entrada:  {registros_entrada:,}")
    print(f"     Registros salida:   {registros_salida:,}")
    if registros_salida != registros_entrada:
        print(f"     ⚠️  DIFERENCIA: {abs(registros_salida - registros_entrada):,}")
    else:
        print(f"     ✅ Sin pérdida de registros")

    # Estadísticas
    for col in ["vendorcode", "frequenttravelernbr", "editcode", "nivel_latam"]:
        if col in df.columns:
            con = df[col].notna().sum()
            sin = df[col].isna().sum()
            print(f"     {col}: {con:,} con dato / {sin:,} sin dato")

    # Exportar
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    df.to_excel(config["output"], index=False, engine="openpyxl")
    print(f"  📁 Salida: {config['output']}")

    return df


def main():
    """Flujo principal."""
    print("\n" + "═" * 65)
    print("  AD-HOC: AGREGAR COLUMNAS A EXCELS (FFNLA)")
    print("  Columnas: vendorcode, frequenttravelernbr, editcode")
    print("  (valcpn_rvn se conserva del archivo de entrada)")
    print("═" * 65)

    conn = conectar()
    try:
        for config in ARCHIVOS:
            procesar_archivo(config, conn)
    finally:
        conn.close()
        print("\n  🔒 Conexión cerrada")

    print("\n" + "═" * 65)
    print("  ✅ Proceso completado para ambos archivos")
    print("═" * 65)


if __name__ == "__main__":
    main()
