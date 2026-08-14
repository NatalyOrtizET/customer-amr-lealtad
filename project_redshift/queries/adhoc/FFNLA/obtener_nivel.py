"""
╔══════════════════════════════════════════════════════════════════╗
║   AD-HOC: OBTENER NIVEL DE SOCIO                                 ║
║   Añade nivel_LA y nivel_AM a los archivos de entrada            ║
║                                                                  ║
║   Lógica:                                                        ║
║   - nivel_AM → ldz_cust_eng.ldz_dm_golden_record (campo tier)   ║
║     Cruce: FFN (sin prefijo AM, normalizado a 11 chars)          ║
║            = membership_number                                   ║
║                                                                  ║
║   - nivel_LA → stg_sabre.cdd_acspaxhistory (campo editcode)     ║
║     Cruce: PNR + FECHA VUELO + ORIGEN + DESTINO                 ║
║     Editcodes: LBS, LBL, LPT, LGP, LGD                         ║
║     Mapeo:                                                       ║
║       LBS = LATAM BLACK SIGNATURE                                ║
║       LBL = LATAM BLACK                                          ║
║       LPT = LATAM PLATINUM                                       ║
║       LGP = LATAM GOLD PLUS                                     ║
║       LGD = LATAM GOLD                                           ║
║                                                                  ║
║   Archivos de entrada NO se modifican, solo se añaden columnas   ║
╚══════════════════════════════════════════════════════════════════╝

Uso:
    python adhoc/FFNLA/obtener_nivel.py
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
        "prefijo": "AM",
        "ffn_length": 11,
    },
    {
        "nombre": "FFNLA_MKLA_OPAM (FFN LA, Opera AM)",
        "excel": os.path.join(SCRIPT_DIR, "FFNLA_MKLA_OPAM_FIN.xlsx"),
        "output": os.path.join(OUTPUT_DIR, "FFNLA_MKLA_OPAM_RESULTADO.xlsx"),
        "prefijo": "LA",
        "ffn_length": 12,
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
# QUERIES SQL
# ============================================================

# Para nivel AM: golden_record
QUERY_TIER_AM = """
SELECT membership_number, tier
FROM ldz_cust_eng.ldz_dm_golden_record
WHERE membership_number IN ({socios_placeholder})
"""

# Para nivel LA: editcode de paxhistory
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


def procesar_archivo_am(config: dict, conn):
    """Procesa archivo con FFN AM: obtiene nivel de golden_record."""
    nombre = config["nombre"]
    print(f"\n{'━' * 65}")
    print(f"  Procesando: {nombre}")
    print(f"  Método: golden_record (tier por membership_number)")
    print(f"{'━' * 65}")

    # 1. Cargar Excel
    print("\n  [1/3] Cargando Excel...")
    df = cargar_excel(config["excel"])
    registros_entrada = len(df)

    # 2. Extraer número de socio AM (11 chars)
    print("\n  [2/3] Extrayendo número de socio AM...")
    df["num_socio"] = (
        df["FFN"]
        .str.replace(r"^AM\s*", "", regex=True)
        .str.strip()
        .str.zfill(11)
    )
    print(f"     Ejemplo FFN: {df['FFN'].head(3).tolist()}")
    print(f"     Ejemplo num_socio: {df['num_socio'].head(3).tolist()}")

    socios_unicos = df["num_socio"].dropna().unique().tolist()
    print(f"     Socios únicos: {len(socios_unicos):,}")

    # 3. Consultar tier
    print(f"\n  [3/3] Consultando tier en golden_record...")
    df_tier = ejecutar_por_lotes(conn, QUERY_TIER_AM, socios_unicos, "{socios_placeholder}")
    print(f"     Registros tier: {len(df_tier):,}")

    # Merge
    print("\n  🔗 Merge: Excel + golden_record...")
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
        matches = df["nivel_AM"].notna().sum()
        print(f"     Con nivel_AM: {matches:,} / {len(df):,}")
    else:
        df["nivel_AM"] = None

    return df, registros_entrada


def procesar_archivo_la(config: dict, conn):
    """Procesa archivo con FFN LA: obtiene nivel de editcode en paxhistory."""
    nombre = config["nombre"]
    print(f"\n{'━' * 65}")
    print(f"  Procesando: {nombre}")
    print(f"  Método: editcode de cdd_acspaxhistory (LBS, LBL, LPT, LGP, LGD)")
    print(f"{'━' * 65}")

    # 1. Cargar Excel
    print("\n  [1/3] Cargando Excel...")
    df = cargar_excel(config["excel"])
    registros_entrada = len(df)

    # 2. Preparar fecha para cruce
    print("\n  [2/3] Normalizando campos...")
    df["fecha_vuelo_sql"] = pd.to_datetime(
        df["FECHA VUELO"], format="%Y%m%d", errors="coerce"
    ).dt.strftime("%Y-%m-%d")

    # Extraer num_socio de FFN (quitar prefijo LA, normalizar a 12 chars)
    df["num_socio"] = (
        df["FFN"]
        .str.replace(r"^LA\s*", "", regex=True)
        .str.strip()
        .str.zfill(12)
    )
    print(f"     Ejemplo FFN: {df['FFN'].head(3).tolist()}")
    print(f"     Ejemplo num_socio: {df['num_socio'].head(3).tolist()}")
    print(f"     Ejemplo PNR: {df['PNR'].head(3).tolist()}")
    print(f"     Ejemplo fecha: {df['fecha_vuelo_sql'].head(3).tolist()}")

    pnrs_unicos = df["PNR"].dropna().unique().tolist()
    print(f"     PNRs únicos: {len(pnrs_unicos):,}")

    # 3. Consultar editcode
    print(f"\n  [3/3] Consultando editcode en paxhistory...")
    df_edit = ejecutar_por_lotes(conn, QUERY_EDITCODE_LA, pnrs_unicos, "{pnrs_placeholder}")
    print(f"     Registros editcode: {len(df_edit):,}")

    # Merge
    print("\n  🔗 Merge: Excel + paxhistory (por PNR + fecha + origen + destino)...")
    if not df_edit.empty:
        df_edit["servicestartdate"] = pd.to_datetime(
            df_edit["servicestartdate"], errors="coerce"
        ).dt.strftime("%Y-%m-%d")

        # Dedup por PNR+fecha+origen+destino (tomar primer editcode)
        df_edit_dedup = df_edit.drop_duplicates(
            subset=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"]
        )
        print(f"     Registros editcode dedup: {len(df_edit_dedup):,}")

        df = df.merge(
            df_edit_dedup[["pnr_sql", "servicestartdate", "origen_sql", "destino_sql", "editcode"]],
            left_on=["PNR", "fecha_vuelo_sql", "ORIGEN", "DESTINO"],
            right_on=["pnr_sql", "servicestartdate", "origen_sql", "destino_sql"],
            how="left"
        )
        # Mapear editcode a nombre
        df["nivel_LA"] = df["editcode"].map(EDITCODE_MAP)

        # Limpiar
        cols_drop = ["pnr_sql", "servicestartdate", "origen_sql", "destino_sql", "fecha_vuelo_sql", "editcode"]
        df.drop(columns=[c for c in cols_drop if c in df.columns], inplace=True)

        matches = df["nivel_LA"].notna().sum()
        print(f"     Con nivel_LA: {matches:,} / {len(df):,}")
    else:
        df["nivel_LA"] = None
        if "fecha_vuelo_sql" in df.columns:
            df.drop(columns=["fecha_vuelo_sql"], inplace=True)

    return df, registros_entrada


def exportar(df, config, registros_entrada):
    """Valida y exporta resultado."""
    registros_salida = len(df)
    print(f"\n  📊 Resumen:")
    print(f"     Registros entrada:  {registros_entrada:,}")
    print(f"     Registros salida:   {registros_salida:,}")
    if registros_salida != registros_entrada:
        print(f"     ⚠️  DIFERENCIA: {abs(registros_salida - registros_entrada):,}")
    else:
        print(f"     ✅ Sin pérdida de registros")

    # Distribución de nivel
    col_nivel = "nivel_AM" if config["prefijo"] == "AM" else "nivel_LA"
    if col_nivel in df.columns:
        print(f"\n     📊 Distribución de {col_nivel}:")
        dist = df[col_nivel].value_counts()
        for nivel, count in dist.items():
            print(f"        {nivel}: {count:,}")
        sin_nivel = df[col_nivel].isna().sum()
        print(f"        (sin nivel): {sin_nivel:,}")

    os.makedirs(OUTPUT_DIR, exist_ok=True)
    df.to_excel(config["output"], index=False, engine="openpyxl")
    print(f"  📁 Salida: {config['output']}")


def main():
    """Flujo principal."""
    print("\n" + "═" * 65)
    print("  AD-HOC: OBTENER NIVEL DE SOCIO")
    print("  nivel_AM → golden_record (tier)")
    print("  nivel_LA → paxhistory (editcode: LBS, LBL, LPT, LGP, LGD)")
    print("═" * 65)

    conn = conectar()
    try:
        for config in ARCHIVOS:
            if config["prefijo"] == "AM":
                df, reg_entrada = procesar_archivo_am(config, conn)
            else:
                df, reg_entrada = procesar_archivo_la(config, conn)
            exportar(df, config, reg_entrada)
    finally:
        conn.close()
        print("\n  🔒 Conexión cerrada")

    print("\n" + "═" * 65)
    print("  ✅ Proceso completado para ambos archivos")
    print("═" * 65)


if __name__ == "__main__":
    main()
