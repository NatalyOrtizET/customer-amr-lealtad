"""
Proyecto: Deduplicación de Socios
Tipo: Proyecto

Pipeline modular para identificar socios duplicados en el CRM
usando Polars LazyFrame API para control estricto de memoria.

Ejecución:
    cd project_redshift

    # Ejecutar TODO el pipeline (incluye extracción SQL):
    python queries/proyectos/Duplicados/main.py

    # Ejecutar SOLO la extracción (genera el parquet desde Redshift):
    python queries/proyectos/Duplicados/main.py --solo-extraccion

    # Ejecutar DESDE la fase 2 (usa el parquet existente, sin conectar a Redshift):
    python queries/proyectos/Duplicados/main.py --sin-extraccion
"""

import os
import sys
import logging
import argparse
from pathlib import Path

# FORZAR ambiente PROD antes de cualquier import de config
os.environ["ENVIRONMENT"] = "PROD"

# Asegurar que el proyecto raíz esté en el path
PROJECT_ROOT = Path(__file__).resolve().parent.parent.parent.parent
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from config.settings import EXPORTS_DIR, LOGS_DIR
from config.constants import LOG_FORMAT, LOG_DATE_FORMAT

from queries.proyectos.Duplicados.pipeline.extraccion import extraer_candidatos
from queries.proyectos.Duplicados.pipeline.normalizacion import normalizar_datos
from queries.proyectos.Duplicados.pipeline.validacion import validar_pares
from queries.proyectos.Duplicados.pipeline.clasificacion import clasificar_y_exportar

# ---------------------------------------------------------------------------
# Configuración de logging
# ---------------------------------------------------------------------------
logging.basicConfig(
    level=logging.INFO,
    format=LOG_FORMAT,
    datefmt=LOG_DATE_FORMAT,
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler(
            LOGS_DIR / "duplicados_pipeline.log", encoding="utf-8"
        ),
    ],
)
logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Directorio de salida del proyecto
# ---------------------------------------------------------------------------
OUTPUT_DIR = Path(__file__).resolve().parent / "output"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# Directorio de datos intermedios (parquet)
DATA_DIR = Path(__file__).resolve().parent / "data"
DATA_DIR.mkdir(parents=True, exist_ok=True)


def run_pipeline(solo_extraccion: bool = False, sin_extraccion: bool = False) -> None:
    """
    Ejecuta el pipeline de deduplicación de socios.

    Args:
        solo_extraccion: Si True, solo ejecuta Fase 1 (SQL -> parquet) y termina.
        sin_extraccion: Si True, salta Fase 1 y usa el parquet existente.

    Fases:
        1. Extracción desde Redshift -> candidatos_base.parquet
        2. Filtrado y normalización vectorizada
        3. Validación de pares dentro de cada grupo
        4. Clasificación y exportación segmentada
    """
    logger.info("=" * 60)
    logger.info("INICIO PIPELINE DE DEDUPLICACIÓN DE SOCIOS")
    logger.info("=" * 60)

    parquet_path = DATA_DIR / "candidatos_base.parquet"
    parquet_normalizado = DATA_DIR / "candidatos_normalizados.parquet"
    parquet_validado = DATA_DIR / "pares_validados.parquet"

    # Fase 1: Extracción
    if not sin_extraccion:
        logger.info("FASE 1: Extracción desde Redshift")
        extraer_candidatos(output_path=parquet_path)
        if solo_extraccion:
            logger.info("=" * 60)
            logger.info("EXTRACCIÓN COMPLETADA. Parquet generado en:")
            logger.info(f"  {parquet_path}")
            logger.info("Para continuar el proceso ejecuta con --sin-extraccion")
            logger.info("=" * 60)
            return
    else:
        if not parquet_path.exists():
            logger.error(
                f"No se encontró {parquet_path}.\n"
                f"Ejecuta primero sin --sin-extraccion para generar el parquet."
            )
            sys.exit(1)
        logger.info("FASE 1: OMITIDA (usando parquet existente)")
        logger.info(f"  Archivo: {parquet_path}")

    # Fase 2: Normalización
    logger.info("FASE 2: Filtrado y Normalización")
    normalizar_datos(input_path=parquet_path, output_path=parquet_normalizado)

    # Fase 3: Validación de pares
    logger.info("FASE 3: Validación de pares por grupo")
    validar_pares(input_path=parquet_normalizado, output_path=parquet_validado)

    # Fase 4: Clasificación y exportación
    logger.info("FASE 4: Clasificación y exportación")
    clasificar_y_exportar(
        pares_path=parquet_validado,
        candidatos_path=parquet_normalizado,
        output_dir=OUTPUT_DIR,
    )

    logger.info("=" * 60)
    logger.info("PIPELINE COMPLETADO EXITOSAMENTE")
    logger.info(f"Resultados en: {OUTPUT_DIR}")
    logger.info("=" * 60)


def run_pasada2() -> None:
    """
    Ejecuta la Pasada 2: blocking por segundo_nombre + paterno + DOB.
    Captura casos como "Juan Antonio" vs "Antonio".
    """
    from queries.proyectos.Duplicados.pipeline.extraccion import _cargar_query, SQL_DIR

    logger.info("=" * 60)
    logger.info("PASADA 2: segundo_nombre + app_paterno + DOB")
    logger.info("=" * 60)

    parquet_path = DATA_DIR / "candidatos_pasada2.parquet"
    parquet_normalizado = DATA_DIR / "candidatos_pasada2_normalizados.parquet"
    parquet_validado = DATA_DIR / "pares_pasada2_validados.parquet"

    # Fase 1: Extracción con query de pasada 2
    logger.info("FASE 1: Extracción desde Redshift (pasada 2)")
    sql_file = SQL_DIR / "duplicados_pasada2.sql"
    sql = sql_file.read_text(encoding="utf-8")

    import polars as pl
    from connection.redshift_connection import RedshiftConnection

    with RedshiftConnection() as rs:
        logger.info("Ejecutando query pasada 2...")
        df_pandas = rs.execute_query(sql, query_name="candidatos_pasada2")

    logger.info(f"Registros extraídos pasada 2: {len(df_pandas):,}")
    df_polars = pl.from_pandas(df_pandas)
    df_polars.write_parquet(parquet_path)

    # Fase 2: Normalización
    logger.info("FASE 2: Normalización pasada 2")
    from queries.proyectos.Duplicados.pipeline.normalizacion import normalizar_datos
    normalizar_datos(input_path=parquet_path, output_path=parquet_normalizado)

    # Fase 3: Validación
    logger.info("FASE 3: Validación pasada 2")
    from queries.proyectos.Duplicados.pipeline.validacion import validar_pares
    validar_pares(input_path=parquet_normalizado, output_path=parquet_validado)

    # Fase 4: Clasificación
    logger.info("FASE 4: Clasificación pasada 2")
    output_pasada2 = OUTPUT_DIR / "pasada2"
    output_pasada2.mkdir(parents=True, exist_ok=True)
    from queries.proyectos.Duplicados.pipeline.clasificacion import clasificar_y_exportar
    clasificar_y_exportar(
        pares_path=parquet_validado,
        candidatos_path=parquet_normalizado,
        output_dir=output_pasada2,
    )

    logger.info("=" * 60)
    logger.info("PASADA 2 COMPLETADA")
    logger.info(f"Resultados en: {output_pasada2}")
    logger.info("=" * 60)

    # Combinar automáticamente
    logger.info("Combinando resultados de pasada 1 + pasada 2...")
    combinar_pasadas()


def combinar_pasadas() -> None:
    """
    Combina los resultados de pasada 1 y pasada 2 en un solo set de CSVs.
    Elimina duplicados (socios que aparecen en ambas pasadas).
    """
    import polars as pl

    output_combinado = OUTPUT_DIR / "combinado"
    output_combinado.mkdir(parents=True, exist_ok=True)

    archivos = [
        "socios_duplicados_confirmados_activos.csv",
        "socios_duplicados_confirmados_mixtos.csv",
        "socios_duplicados_posibles_activos.csv",
        "socios_duplicados_posibles_mixtos.csv",
        "socios_descartados_activos.csv",
        "socios_descartados_mixtos.csv",
    ]

    pasada2_dir = OUTPUT_DIR / "pasada2"

    for archivo in archivos:
        path_p1 = OUTPUT_DIR / archivo
        path_p2 = pasada2_dir / archivo

        dfs = []
        if path_p1.exists():
            dfs.append(pl.read_csv(path_p1, infer_schema_length=0))
        if path_p2.exists():
            dfs.append(pl.read_csv(path_p2, infer_schema_length=0))

        if dfs:
            df_combinado = pl.concat(dfs, how="diagonal")
            # Eliminar duplicados por membership_number
            df_combinado = df_combinado.unique(subset=["membership_number"], keep="first")
            df_combinado.write_csv(output_combinado / archivo)
            logger.info(f"  ✓ {archivo}: {len(df_combinado):,} registros (combinado)")
        else:
            logger.info(f"  ○ {archivo}: no existe en ninguna pasada")

    # Copiar anónimos (solo de pasada 1)
    anonimos_src = OUTPUT_DIR / "socios_anonimos.csv"
    if anonimos_src.exists():
        import shutil
        shutil.copy2(anonimos_src, output_combinado / "socios_anonimos.csv")

    logger.info(f"\nResultados combinados en: {output_combinado}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Pipeline de deduplicación de socios"
    )
    parser.add_argument(
        "--solo-extraccion",
        action="store_true",
        help="Solo ejecuta la extracción SQL y genera el parquet (no procesa).",
    )
    parser.add_argument(
        "--sin-extraccion",
        action="store_true",
        help="Salta la extracción y usa el parquet existente en data/.",
    )
    parser.add_argument(
        "--pasada2",
        action="store_true",
        help="Ejecuta la pasada 2 (segundo_nombre + paterno + DOB).",
    )
    parser.add_argument(
        "--todo",
        action="store_true",
        help="Ejecuta pasada 1 + pasada 2 + combina resultados.",
    )
    args = parser.parse_args()

    if args.todo:
        run_pipeline()
        run_pasada2()
    elif args.pasada2:
        run_pasada2()
    elif args.solo_extraccion and args.sin_extraccion:
        print("ERROR: No puedes usar --solo-extraccion y --sin-extraccion juntos.")
        sys.exit(1)
    else:
        run_pipeline(
            solo_extraccion=args.solo_extraccion,
            sin_extraccion=args.sin_extraccion,
        )
