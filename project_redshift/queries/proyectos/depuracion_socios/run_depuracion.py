"""
Depuración de Socios - Ejecución con Tablas Temporales
=====================================================

Ejecuta el pipeline completo usando tablas temporales en Redshift.
Reutiliza queries de queries.py vía temp_tables.py.

Uso:
    python run_depuracion.py
    python run_depuracion.py --export csv
    python run_depuracion.py --con-detalle
    python run_depuracion.py --skip-errors
"""

import sys
import time
import logging
import argparse
from pathlib import Path
from datetime import datetime

import pandas as pd

# Path setup: __file__ -> depuracion_socios/ -> proyectos/ -> queries/ -> project_redshift/
PROJECT_ROOT = Path(__file__).resolve().parent.parent.parent.parent
sys.path.insert(0, str(PROJECT_ROOT))

from connection.redshift_connection import RedshiftConnection
from config.settings import EXPORTS_DIR, LOGS_DIR
from config.constants import LOG_FORMAT, LOG_DATE_FORMAT

# Import local (mismo paquete)
sys.path.insert(0, str(Path(__file__).resolve().parent.parent.parent))
from proyectos.depuracion_socios.temp_tables import PIPELINE, build_create_temp


# ============================================================
# Logging
# ============================================================
def setup_logging() -> logging.Logger:
    """Configura logging a archivo y consola."""
    LOGS_DIR.mkdir(parents=True, exist_ok=True)
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    log_file = LOGS_DIR / f"execution_depuracion_{timestamp}.log"

    logging.basicConfig(
        level=logging.INFO,
        format=LOG_FORMAT,
        datefmt=LOG_DATE_FORMAT,
        handlers=[
            logging.FileHandler(log_file, encoding="utf-8"),
            logging.StreamHandler(sys.stdout),
        ],
    )
    return logging.getLogger(__name__)


# ============================================================
# Ejecución del pipeline
# ============================================================
def run_pipeline(
    rs: RedshiftConnection,
    logger: logging.Logger,
    skip_errors: bool = False,
) -> list[str]:
    """
    Ejecuta cada paso del PIPELINE creando tablas temporales.

    Args:
        rs: Conexión activa a Redshift.
        logger: Logger.
        skip_errors: Si True, continúa con el siguiente paso ante un error.

    Returns:
        Lista de nombres de tablas creadas exitosamente.
    """
    logger.info(f"\n{'='*60}")
    logger.info("DEPURACIÓN DE SOCIOS - Pipeline Tablas Temporales")
    logger.info(f"{'='*60}")
    logger.info(f"Total de pasos: {len(PIPELINE)}")
    if skip_errors:
        logger.info("Modo tolerante a errores: ON")

    total_start = time.time()
    created_tables = []
    errors = []

    for step_info in PIPELINE:
        step_num = step_info["step"]
        name = step_info["name"]
        desc = step_info["description"]
        sql = step_info["sql"]

        logger.info(f"\n[{step_num}/{len(PIPELINE)}] {name}: {desc}")

        # Construir el DDL
        ddl = build_create_temp(name, sql)

        try:
            start = time.time()
            cursor = rs._connection.cursor()
            cursor.execute(ddl)
            cursor.close()
            elapsed = time.time() - start

            created_tables.append(name)
            logger.info(f"  ✓ #tmp_{name} creada en {elapsed:.2f}s")

        except Exception as e:
            elapsed = time.time() - start
            error_msg = str(e).strip().split("\n")[0]
            errors.append((name, error_msg))
            logger.error(f"  ✗ Error en #tmp_{name} ({elapsed:.2f}s): {error_msg}")

            if not skip_errors:
                raise

    total_elapsed = time.time() - total_start
    logger.info(f"\n{'='*60}")
    logger.info(f"Pipeline completado en {total_elapsed:.2f}s ({total_elapsed/60:.1f} min)")
    logger.info(f"Tablas creadas: {len(created_tables)}/{len(PIPELINE)}")
    if errors:
        logger.warning(f"Errores: {len(errors)}")
        for name, msg in errors:
            logger.warning(f"  - {name}: {msg}")
    logger.info(f"{'='*60}")

    return created_tables


# ============================================================
# Exportación
# ============================================================
def export_result(
    rs: RedshiftConnection,
    query: str,
    name: str,
    export_format: str,
    logger: logging.Logger,
) -> pd.DataFrame:
    """Ejecuta un SELECT y exporta el resultado."""
    logger.info(f"\nExtrayendo: {name}")
    df = rs.execute_query(query, query_name=name)
    logger.info(f"  Registros: {len(df):,}")

    EXPORTS_DIR.mkdir(parents=True, exist_ok=True)
    filepath = EXPORTS_DIR / f"{name}.{export_format}"

    if export_format == "csv":
        df.to_csv(filepath, index=False, encoding="utf-8")
    elif export_format == "xlsx":
        df.to_excel(filepath, index=False, engine="openpyxl")
    elif export_format == "parquet":
        df.to_parquet(filepath, index=False)

    logger.info(f"  Exportado: {filepath}")
    return df


# ============================================================
# Queries de resultado final
# ============================================================
QUERY_RESULTADO = "SELECT * FROM #tmp_depuracion_final;"

QUERY_HISTOGRAMA = """
SELECT 
    flag_sin_tier,
    CASE 
        WHEN DATEDIFF(month, join_date, CURRENT_DATE) > 36 THEN '36+'
        WHEN DATEDIFF(month, join_date, CURRENT_DATE) > 24 THEN '24M'
        WHEN DATEDIFF(month, join_date, CURRENT_DATE) > 12 THEN '12M'
        ELSE 'SIN TXS'
    END AS flag_movimiento,
    CASE
        WHEN balance = 0 THEN '0'
        WHEN balance BETWEEN 1 AND 500 THEN '0001 - 0500'
        WHEN balance BETWEEN 501 AND 1000 THEN '0501 - 1000'
        WHEN balance BETWEEN 1001 AND 1500 THEN '1001 - 1500'
        WHEN balance BETWEEN 1501 AND 2000 THEN '1501 - 2000'
        WHEN balance BETWEEN 2001 AND 2500 THEN '2001 - 2500'
        WHEN balance BETWEEN 2501 AND 2999 THEN '2501 - 2999'
        ELSE '3000+'
    END AS rango_balance,
    COUNT(*) AS socios
FROM #tmp_depuracion_final
WHERE flag = 'Cuentas_filtro'
  AND status_cris = 'ACT'
  AND flag_dormido = 0
  AND flag_vuelo_fut = 0
GROUP BY flag_sin_tier, flag_movimiento, rango_balance
ORDER BY flag_sin_tier, flag_movimiento, rango_balance;
"""

QUERY_RESUMEN = """
SELECT 
    flag,
    COUNT(*) AS total_socios,
    SUM(flag_dormido) AS dormidos,
    SUM(flag_comun) AS comunicables,
    SUM(flag_sin_tier) AS sin_tier,
    SUM(flag_solo_acum) AS solo_acum,
    SUM(flag_sin_filtros) AS con_actividad_12m,
    SUM(flag_excluido_24m) AS excluidos_24m,
    SUM(flag_balance_bajo) AS balance_bajo,
    SUM(flag_vuelo_fut) AS con_vuelo_futuro
FROM #tmp_depuracion_final
GROUP BY flag
ORDER BY flag;
"""


# ============================================================
# CLI
# ============================================================
def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Depuración de Socios - Pipeline con Tablas Temporales"
    )
    parser.add_argument(
        "--export", choices=["csv", "xlsx", "parquet"], default="csv",
        help="Formato de exportación (default: csv)",
    )
    parser.add_argument(
        "--con-detalle", action="store_true",
        help="Exportar tabla completa de socios con banderas",
    )
    parser.add_argument(
        "--skip-errors", action="store_true",
        help="Continuar ejecución si un paso falla",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    logger = setup_logging()

    logger.info("Iniciando Depuración de Socios...")
    logger.info(f"Formato: {args.export} | Skip errors: {args.skip_errors}")

    try:
        with RedshiftConnection() as rs:
            # 1. Crear todas las tablas temporales
            created = run_pipeline(rs, logger, skip_errors=args.skip_errors)

            # 2. Solo exportar si la tabla final se creó
            if "depuracion_final" in created:
                export_result(rs, QUERY_RESUMEN, "depuracion_resumen", args.export, logger)
                export_result(rs, QUERY_HISTOGRAMA, "depuracion_histograma", args.export, logger)

                if args.con_detalle:
                    export_result(rs, QUERY_RESULTADO, "depuracion_completa", args.export, logger)
            else:
                logger.warning("No se pudo crear #tmp_depuracion_final. Sin exportación.")

        logger.info("\n✓ Proceso finalizado.")

    except ConnectionError as e:
        logger.error(f"Error de conexión: {e}")
        sys.exit(1)
    except Exception as e:
        logger.error(f"Error: {e}", exc_info=True)
        sys.exit(1)


if __name__ == "__main__":
    main()
