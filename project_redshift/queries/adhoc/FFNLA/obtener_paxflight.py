"""
╔══════════════════════════════════════════════════════════════════╗
║   AD-HOC: OBTENER DATOS DE PAXFLIGHT                             ║
║   Añade vendorcode, frequenttravelernbr a los archivos           ║
║                                                                  ║
║   Lógica:                                                        ║
║   - vendorcode, frequenttravelernbr → stg_sabre.cdd_acspaxflight║
║   - Cruce: PNR + FECHA VUELO + ORIGEN + DESTINO                 ║
║   - frequenttravelernbr normalizado:                             ║
║       AM = 11 caracteres con ceros al inicio                     ║
║       LA = 12 caracteres con ceros al inicio                     ║
║                                                                  ║
║   Archivos de entrada NO se modifican                            ║
╚══════════════════════════════════════════════════════════════════╝

Uso:
    python adhoc/FFNLA/obtener_paxflight.py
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
        "output": os.path.join(OUTPUT_DIR, "FFNAM_MKAM_OPLA_PAXFLIGHT.xlsx"),
        "prefijo": "AM",
        "ffn_length": 11,
    },
    {
        "nombre": "FFNLA_MKLA_OPAM (FFN LA, Opera AM)",
        "excel": os.path.join(SCRIPT_DIR, "FFNLA_MKLA_OPAM_FIN.xlsx"),
        "output": os.path.join(OUTPUT_DIR, "FFNLA_MKLA_OPAM_PAXFLIGHT.xlsx"),
        "prefijo": "LA",
        "ffn_length": 12,
    },
]

# ============================================================
# QUERIES SQL
# ============================================================

# vendorcode, frequenttravelernbr de paxflight
QUERY_PAXFLIGHT = """
SELECT DISTINCT
    a.pnrlocatorid AS pnr_sql,
    a.servicestartdate,
    a.paxpnrorigin AS origen_sql,
    a.paxpnrdest AS destino_sql,
    a.vendorcode,
    a.frequenttravelernbr
FROM stg_sabre.cdd_acspaxflight a
WHERE a.onbrdind = 'Y'
    AND a.servicestartdate >= '2023-01-01'
    AND a.servicestartdate < '2026-01-01'
    AND a.pnrlocatorid IN ({pnrs_placeholder})
"""

# nivel AM: golden_record
QUERY_TIER_AM = """
SELECT membership_number, tier
FROM ldz_cust_eng.ldz_dm_golden_record
WHERE membership_number IN ({socios_placeholder})
"""

# nivel LA: editcode de paxhistory
QUERY_EDITCODE_LA = """
SELECT DISTINCT
    e.pnrlocatorid AS pnr_sql,
    e.schdservicestartdate AS servicestartdate,
    e.airlineorigairport AS origen_sql,
    e.airlinedestairport AS destino_sql,
    e.editcode
FROM stg_sabre.cdd_acspaxhistory e
WHERE e.editcode IN ('LBS', 'LBL', 'LPT', 'LGP', 'LGD')
    AND e.schdservicestartdate >= '2023-01-01'
    AND e.schdservicestartdate < '2026-01-01'
    AND e.pnrlocatorid IN ({pnrs_placeholder})
"""

# Mapeo de editcode a nombre de nivel LATAM
EDITCODE_MAP = {
    "LBS": "LATAM BLACK SIGNATURE",
    "LBL": "LATAM BLACK",
    "LPT": "LATAM PLATINUM",
    "LGP": "LATAM GOLD PLUS",
    "LGD": "LATAM GOLD",
}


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
    print("\n  [1/4] Cargando Excel...")
    df = cargar_excel(config["excel"])
    registros_entrada = len(df)

    # 2. Extraer num_socio y normalizar fecha
    print("\n  [2/4] Preparando campos...")
    prefijo = config["prefijo"]
    ffn_len = config["ffn_length"]

    # num_socio del FFN
    df["num_socio"] = (
        df["FFN"]
        .str.replace(f"^{prefijo}\\s*", "", regex=True)
        .str.strip()
        .str.zfill(ffn_len)
    )
    print(f"     Ejemplo FFN: {df['FFN'].head(3).tolist()}")
    print(f"     Ejemplo num_socio: {df['num_socio'].head(3).tolist()}")

    # Fecha para cruce
    df["fecha_vuelo_sql"] = pd.to_datetime(
        df["FECHA VUELO"], format="%Y%m%d", errors="coerce"
    ).dt.strftime("%Y-%m-%d")

    # 3. Consultar paxflight
    print(f"\n  [3/4] Consultando paxflight...")
    pnrs_unicos = df["PNR"].dropna().unique().tolist()
    print(f"     PNRs únicos: {len(pnrs_unicos):,}")

    df_pax = ejecutar_por_lotes(conn, QUERY_PAXFLIGHT, pnrs_unicos, "{pnrs_placeholder}")
    print(f"     Registros paxflight: {len(df_pax):,}")

    # 4. Merge
    print(f"\n  [4/4] Merge por PNR + fecha + origen + destino...")
    if not df_pax.empty:
        # Normalizar fecha SQL
        df_pax["servicestartdate"] = pd.to_datetime(
            df_pax["servicestartdate"], errors="coerce"
        ).dt.strftime("%Y-%m-%d")

        # Dedup para no multiplicar filas
        df_pax_dedup = df_pax.drop_duplicates(
            subset=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"]
        )
        print(f"     Registros paxflight dedup: {len(df_pax_dedup):,} (de {len(df_pax):,})")

        df = df.merge(
            df_pax_dedup[["pnr_sql", "servicestartdate", "origen_sql", "destino_sql",
                          "vendorcode", "frequenttravelernbr"]],
            left_on=["PNR", "fecha_vuelo_sql", "ORIGEN", "DESTINO"],
            right_on=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"],
            how="left"
        )

        # Limpiar columnas auxiliares
        cols_drop = ["pnr_sql", "servicestartdate", "origen_sql", "destino_sql", "fecha_vuelo_sql"]
        df.drop(columns=[c for c in cols_drop if c in df.columns], inplace=True)

        # Normalizar frequenttravelernbr a longitud correcta
        df["frequenttravelernbr"] = df["frequenttravelernbr"].apply(
            lambda x: str(x).strip().zfill(ffn_len) if pd.notna(x) else x
        )

        matches = df["vendorcode"].notna().sum()
        print(f"     Con vendorcode: {matches:,} / {len(df):,}")
        matches_ftn = df["frequenttravelernbr"].notna().sum()
        print(f"     Con frequenttravelernbr: {matches_ftn:,} / {len(df):,}")
    else:
        df["vendorcode"] = None
        df["frequenttravelernbr"] = None
        if "fecha_vuelo_sql" in df.columns:
            df.drop(columns=["fecha_vuelo_sql"], inplace=True)
        print("     ⚠️  No se obtuvieron datos de paxflight")

    # ── Obtener nivel de socio ──
    print(f"\n  🏅 Obteniendo nivel de socio...")
    if prefijo == "AM":
        # nivel AM: golden_record por num_socio (11 chars)
        socios_unicos = df["num_socio"].dropna().unique().tolist()
        print(f"     Método: golden_record (tier)")
        print(f"     Socios únicos: {len(socios_unicos):,}")
        df_tier = ejecutar_por_lotes(conn, QUERY_TIER_AM, socios_unicos, "{socios_placeholder}")
        if not df_tier.empty:
            df_tier_dedup = df_tier.drop_duplicates(subset=["membership_number"])
            df = df.merge(
                df_tier_dedup[["membership_number", "tier"]],
                left_on="num_socio",
                right_on="membership_number",
                how="left"
            )
            df.rename(columns={"tier": "nivel_AM"}, inplace=True)
            df.drop(columns=["membership_number"], inplace=True)
            print(f"     Con nivel_AM: {df['nivel_AM'].notna().sum():,} / {len(df):,}")
        else:
            df["nivel_AM"] = None
    else:
        # nivel LA: editcode de paxhistory (LBS, LBL, LPT, LGP, LGD)
        pnrs_unicos = df["PNR"].dropna().unique().tolist()
        print(f"     Método: paxhistory (editcode)")
        print(f"     PNRs únicos: {len(pnrs_unicos):,}")

        # Necesitamos fecha_vuelo_sql de nuevo para el cruce
        df["fecha_vuelo_sql"] = pd.to_datetime(
            df["FECHA VUELO"], format="%Y%m%d", errors="coerce"
        ).dt.strftime("%Y-%m-%d")

        df_edit = ejecutar_por_lotes(conn, QUERY_EDITCODE_LA, pnrs_unicos, "{pnrs_placeholder}")
        if not df_edit.empty:
            df_edit["servicestartdate"] = pd.to_datetime(
                df_edit["servicestartdate"], errors="coerce"
            ).dt.strftime("%Y-%m-%d")
            df_edit_dedup = df_edit.drop_duplicates(
                subset=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"]
            )
            df = df.merge(
                df_edit_dedup[["pnr_sql", "servicestartdate", "origen_sql", "destino_sql", "editcode"]],
                left_on=["PNR", "fecha_vuelo_sql", "ORIGEN", "DESTINO"],
                right_on=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"],
                how="left"
            )
            df["nivel_LA"] = df["editcode"].map(EDITCODE_MAP)
            cols_drop = ["pnr_sql", "servicestartdate", "origen_sql", "destino_sql", "fecha_vuelo_sql", "editcode"]
            df.drop(columns=[c for c in cols_drop if c in df.columns], inplace=True)
            print(f"     Con nivel_LA: {df['nivel_LA'].notna().sum():,} / {len(df):,}")
        else:
            df["nivel_LA"] = None
            df.drop(columns=["fecha_vuelo_sql"], inplace=True)

    # ── Validar y exportar ──
    registros_salida = len(df)
    print(f"\n  📊 Resumen:")
    print(f"     Registros entrada:  {registros_entrada:,}")
    print(f"     Registros salida:   {registros_salida:,}")
    if registros_salida != registros_entrada:
        print(f"     ⚠️  DIFERENCIA: {abs(registros_salida - registros_entrada):,}")
    else:
        print(f"     ✅ Sin pérdida de registros")

    # Exportar
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    df.to_excel(config["output"], index=False, engine="openpyxl")
    print(f"  📁 Salida: {config['output']}")
    print(f"  📋 Columnas finales: {list(df.columns)}")

    return df


def main():
    """Flujo principal."""
    print("\n" + "═" * 65)
    print("  AD-HOC: OBTENER DATOS DE PAXFLIGHT")
    print("  Columnas: vendorcode, frequenttravelernbr")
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
