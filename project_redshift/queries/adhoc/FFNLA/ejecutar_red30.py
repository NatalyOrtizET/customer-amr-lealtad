"""
╔══════════════════════════════════════════════════════════════════╗
║   AD-HOC: CRUCE TDI + DATOS (RED30)                             ║
║   Une TDI con datos por ticket = txt_primarydocnbr              ║
║   Añade valcpn_rvn y txt_ftn1                                   ║
╚══════════════════════════════════════════════════════════════════╝

Uso:
    python adhoc/FFNLA/ejecutar_red30.py
"""

import os
import sys
import pandas as pd

# Asegurar path del proyecto raíz
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

from conexion import conectar

# ============================================================
# CONFIGURACIÓN
# ============================================================

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SQL_FILE = os.path.join(SCRIPT_DIR, "RED30.SQL")
INPUT_EXCEL = os.path.join(SCRIPT_DIR, "FFNAM_MKAM_OPLA_FIN.xlsx")
OUTPUT_DIR = os.path.join(SCRIPT_DIR, "output")
OUTPUT_FILE = os.path.join(OUTPUT_DIR, "RED30_RESULTADO.csv")


def cargar_excel(ruta: str) -> pd.DataFrame:
    """Lee el archivo Excel de entrada para contar registros esperados."""
    print("  📂 Leyendo archivo Excel de entrada...")
    if not os.path.exists(ruta):
        raise FileNotFoundError(f"No se encontró el archivo: {ruta}")
    df = pd.read_excel(ruta, dtype=str)
    print(f"     Registros de entrada: {len(df):,}")
    print(f"     Columnas: {list(df.columns)}")
    return df


def leer_sql(filepath: str) -> str:
    """Lee el archivo SQL."""
    with open(filepath, "r", encoding="utf-8") as f:
        return f.read()


def ejecutar_query(conn, query: str) -> pd.DataFrame:
    """Ejecuta la query en Redshift y retorna un DataFrame."""
    print("  🔍 Ejecutando query RED30 en Redshift...")
    print("     (esto puede tomar unos minutos)...")
    df = pd.read_sql(query, conn)
    print(f"     Registros obtenidos: {len(df):,}")
    return df


def main():
    """Flujo principal."""
    print("\n" + "═" * 65)
    print("  AD-HOC: CRUCE TDI + DATOS (RED30)")
    print("  Añade valcpn_rvn y txt_ftn1 al resultado")
    print("═" * 65)

    # 1. Cargar Excel para referencia de registros de entrada
    print("\n  [1/4] Cargando archivo de entrada como referencia...")
    df_entrada = cargar_excel(INPUT_EXCEL)
    registros_entrada = len(df_entrada)

    # 2. Leer SQL
    print("\n  [2/4] Leyendo query SQL...")
    query = leer_sql(SQL_FILE)
    print(f"     Archivo: {SQL_FILE}")

    # 3. Ejecutar en Redshift
    print("\n  [3/4] Conectando y ejecutando en Redshift...")
    conn = conectar()
    try:
        df_resultado = ejecutar_query(conn, query)
    finally:
        conn.close()
        print("     🔒 Conexión cerrada")

    # 4. Validar que los registros de salida coincidan con la entrada
    print("\n  [4/4] Validando resultados...")
    registros_salida = len(df_resultado)
    print(f"     Registros entrada (Excel):  {registros_entrada:,}")
    print(f"     Registros salida (query):   {registros_salida:,}")

    if registros_salida != registros_entrada:
        print(f"     ⚠️  DIFERENCIA: {abs(registros_salida - registros_entrada):,} registros")
        print(f"     (Se esperaban {registros_entrada:,}, se obtuvieron {registros_salida:,})")
    else:
        print(f"     ✅ Coinciden los registros de entrada y salida")

    # Exportar CSV
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    df_resultado.to_csv(OUTPUT_FILE, index=False, encoding="utf-8-sig")

    print("\n" + "═" * 65)
    print(f"  ✅ Proceso completado")
    print(f"  📁 Archivo de salida: {OUTPUT_FILE}")
    print(f"  📊 Registros: {registros_salida:,}")
    print(f"  📋 Columnas: {list(df_resultado.columns)}")
    print("═" * 65)


if __name__ == "__main__":
    main()
