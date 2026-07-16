"""
Ejecutor principal de análisis.

Este script es el punto de entrada para ejecutar cualquier análisis
(Ad Hoc o Proyecto) del framework.

Uso:
    python scripts/execute_query.py --type adhoc --name validar_socios
    python scripts/execute_query.py --type proyectos --name depuracion_socios --env prod
    python scripts/execute_query.py --type adhoc --name ejemplo --env dev --export csv --verbose
"""

import sys
import json
import time
import logging
import argparse
import importlib.util
from pathlib import Path

# Agregar el directorio raíz al path para importaciones
ROOT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT_DIR))

from config.constants import (
    VALID_ANALYSIS_TYPES,
    CONFIG_FILENAME,
    MAIN_FILENAME,
    SQL_DIR_NAME,
    EXPORT_FORMATS,
    LOG_FORMAT,
    LOG_DATE_FORMAT,
    LOG_FILENAME_PREFIX,
)


def parse_arguments() -> argparse.Namespace:
    """
    Parsea los argumentos de línea de comandos.

    Returns:
        Namespace con los argumentos parseados.
    """
    parser = argparse.ArgumentParser(
        description="Ejecutor de análisis Redshift",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Ejemplos:
  python scripts/execute_query.py --type adhoc --name ejemplo --env dev --export csv --verbose
  python scripts/execute_query.py --type proyectos --name depuracion_socios --env prod
  python scripts/execute_query.py --type adhoc --name validar_socios
        """,
    )

    parser.add_argument(
        "--type", "-t",
        required=True,
        choices=VALID_ANALYSIS_TYPES,
        help="Tipo de análisis (adhoc o proyectos)",
    )
    parser.add_argument(
        "--name", "-n",
        required=True,
        help="Nombre del análisis (carpeta dentro de queries/<type>/)",
    )
    parser.add_argument(
        "--env", "-e",
        default="DEV",
        help="Ambiente de ejecución: DEV o PROD (default: DEV)",
    )
    parser.add_argument(
        "--export", "-x",
        default=None,
        choices=EXPORT_FORMATS,
        help="Formato de exportación (csv, xlsx, parquet, json)",
    )
    parser.add_argument(
        "--verbose", "-v",
        action="store_true",
        default=False,
        help="Mostrar información detallada durante la ejecución",
    )

    return parser.parse_args()


def setup_logging(analysis_type: str, analysis_name: str, verbose: bool) -> logging.Logger:
    """
    Configura el sistema de logging para la ejecución actual.

    Args:
        analysis_type: Tipo de análisis (adhoc/proyectos).
        analysis_name: Nombre del análisis.
        verbose: Si es True, muestra logs DEBUG en consola.

    Returns:
        Logger configurado.
    """
    from config.settings import LOGS_DIR

    LOGS_DIR.mkdir(parents=True, exist_ok=True)

    log_filename = (
        LOGS_DIR
        / f"{LOG_FILENAME_PREFIX}_{analysis_type}_{analysis_name}_{time.strftime('%Y%m%d_%H%M%S')}.log"
    )

    console_level = logging.DEBUG if verbose else logging.INFO

    logging.basicConfig(
        level=logging.DEBUG,
        format=LOG_FORMAT,
        datefmt=LOG_DATE_FORMAT,
        handlers=[
            logging.FileHandler(log_filename, encoding="utf-8"),
            logging.StreamHandler(sys.stdout),
        ],
    )

    # Ajustar nivel de consola
    logging.getLogger().handlers[1].setLevel(console_level)

    logger = logging.getLogger(__name__)
    logger.info(f"Log guardado en: {log_filename}")
    return logger


def locate_analysis(analysis_type: str, analysis_name: str) -> Path:
    """
    Localiza la carpeta del análisis solicitado.

    Args:
        analysis_type: Tipo de análisis.
        analysis_name: Nombre del análisis.

    Returns:
        Path a la carpeta del análisis.

    Raises:
        FileNotFoundError: Si la carpeta no existe.
    """
    from config.settings import QUERIES_DIR

    analysis_path = QUERIES_DIR / analysis_type / analysis_name

    if not analysis_path.exists():
        # Mostrar análisis disponibles
        type_path = QUERIES_DIR / analysis_type
        available = []
        if type_path.exists():
            available = [d.name for d in type_path.iterdir() if d.is_dir()]

        msg = f"No se encontró el análisis: {analysis_path}"
        if available:
            msg += f"\nAnálisis disponibles en '{analysis_type}': {', '.join(available)}"

        raise FileNotFoundError(msg)

    return analysis_path


def load_config(analysis_path: Path) -> dict:
    """
    Carga el archivo config.json del análisis.

    Args:
        analysis_path: Path a la carpeta del análisis.

    Returns:
        Diccionario con la configuración del análisis.

    Raises:
        FileNotFoundError: Si no existe config.json.
        json.JSONDecodeError: Si el JSON es inválido.
    """
    config_path = analysis_path / CONFIG_FILENAME

    if not config_path.exists():
        raise FileNotFoundError(
            f"No se encontró {CONFIG_FILENAME} en: {analysis_path}\n"
            f"Cada análisis requiere un archivo {CONFIG_FILENAME}."
        )

    with open(config_path, "r", encoding="utf-8") as f:
        config = json.load(f)

    return config


def read_sql_file(analysis_path: Path, sql_filename: str) -> str:
    """
    Lee el contenido de un archivo SQL.

    Args:
        analysis_path: Path a la carpeta del análisis.
        sql_filename: Nombre del archivo SQL.

    Returns:
        Contenido del archivo SQL como string.

    Raises:
        FileNotFoundError: Si el archivo SQL no existe.
    """
    sql_path = analysis_path / SQL_DIR_NAME / sql_filename

    if not sql_path.exists():
        raise FileNotFoundError(
            f"No se encontró el archivo SQL: {sql_path}\n"
            f"Verifica que exista en la carpeta {SQL_DIR_NAME}/"
        )

    with open(sql_path, "r", encoding="utf-8") as f:
        return f.read()


def execute_queries(
    analysis_path: Path, config: dict, logger: logging.Logger, verbose: bool
) -> dict[str, "pd.DataFrame"]:
    """
    Ejecuta todas las consultas definidas en config.json.

    Args:
        analysis_path: Path a la carpeta del análisis.
        config: Configuración del análisis.
        logger: Logger para registro.
        verbose: Mostrar detalle adicional.

    Returns:
        Diccionario {nombre: DataFrame} con los resultados.
    """
    import pandas as pd
    from connection.redshift_connection import RedshiftConnection

    queries = config.get("queries", [])

    if not queries:
        logger.warning("No se encontraron queries en config.json.")
        return {}

    dataframes: dict[str, pd.DataFrame] = {}

    logger.info(f"Se ejecutarán {len(queries)} consultas.")
    logger.info("-" * 60)

    with RedshiftConnection() as rs:
        for i, query_info in enumerate(queries, 1):
            name = query_info["name"]
            sql_file = query_info["file"]

            logger.info(f"[{i}/{len(queries)}] Ejecutando: {name} ({sql_file})")

            sql_content = read_sql_file(analysis_path, sql_file)

            if verbose:
                logger.debug(f"SQL:\n{sql_content}")

            df = rs.execute_query(sql_content, query_name=name)
            dataframes[name] = df

            logger.info(
                f"[{i}/{len(queries)}] '{name}' completado: "
                f"{len(df):,} registros, {len(df.columns)} columnas"
            )

            if verbose:
                logger.debug(f"Columnas: {list(df.columns)}")
                logger.debug(f"Dtypes:\n{df.dtypes.to_string()}")

    logger.info("-" * 60)
    logger.info("Todas las consultas ejecutadas. DataFrames disponibles:")
    for name, df in dataframes.items():
        logger.info(f"  - dataframes['{name}'] -> {df.shape[0]:,} filas x {df.shape[1]} columnas")

    return dataframes


def run_main(
    analysis_path: Path,
    dataframes: dict,
    config: dict,
    logger: logging.Logger,
    **kwargs,
) -> None:
    """
    Ejecuta el main.py del análisis si existe.

    Args:
        analysis_path: Path a la carpeta del análisis.
        dataframes: Diccionario de DataFrames resultantes.
        config: Configuración del análisis.
        logger: Logger para registro.
        kwargs: Argumentos adicionales (export_format, verbose).
    """
    main_path = analysis_path / MAIN_FILENAME

    if not main_path.exists():
        logger.info(
            f"No se encontró {MAIN_FILENAME}. "
            f"Los DataFrames están disponibles pero no se procesarán."
        )
        return

    logger.info(f"Ejecutando {MAIN_FILENAME}...")

    try:
        spec = importlib.util.spec_from_file_location("analysis_main", main_path)
        module = importlib.util.module_from_spec(spec)

        # Agregar la carpeta del análisis al path para imports locales
        sys.path.insert(0, str(analysis_path))

        spec.loader.exec_module(module)

        if hasattr(module, "run"):
            module.run(dataframes=dataframes, config=config, **kwargs)
            logger.info(f"{MAIN_FILENAME} ejecutado exitosamente.")
        else:
            logger.warning(
                f"{MAIN_FILENAME} no tiene una función run(). "
                f"Define: def run(dataframes: dict, config: dict, **kwargs) -> None"
            )
    except Exception as e:
        logger.error(f"Error al ejecutar {MAIN_FILENAME}: {e}")
        raise
    finally:
        if str(analysis_path) in sys.path:
            sys.path.remove(str(analysis_path))


def main() -> None:
    """Punto de entrada principal del ejecutor."""
    total_start = time.time()

    # Parsear argumentos
    args = parse_arguments()

    # Setear el environment ANTES de importar settings
    import os
    os.environ["ENVIRONMENT"] = args.env.upper()

    # Ahora importar settings (que lee ENVIRONMENT)
    from config.settings import ENVIRONMENT

    # Configurar logging
    logger = setup_logging(args.type, args.name, args.verbose)

    logger.info("=" * 60)
    logger.info("INICIO DE EJECUCIÓN")
    logger.info(f"  Tipo:      {args.type}")
    logger.info(f"  Análisis:  {args.name}")
    logger.info(f"  Ambiente:  {args.env.upper()}")
    logger.info(f"  Export:    {args.export or 'ninguno'}")
    logger.info(f"  Verbose:   {args.verbose}")
    logger.info("=" * 60)

    try:
        # 1. Localizar análisis
        analysis_path = locate_analysis(args.type, args.name)
        logger.info(f"Análisis localizado en: {analysis_path}")

        # 2. Cargar configuración
        config = load_config(analysis_path)
        logger.info(f"Configuración cargada: {len(config.get('queries', []))} queries definidas")

        # 3. Ejecutar queries
        dataframes = execute_queries(analysis_path, config, logger, args.verbose)

        # 4. Ejecutar main.py
        run_main(
            analysis_path,
            dataframes,
            config,
            logger,
            export_format=args.export,
            verbose=args.verbose,
        )

        total_elapsed = time.time() - total_start
        logger.info("=" * 60)
        logger.info(f"EJECUCIÓN COMPLETADA en {total_elapsed:.2f}s")
        logger.info("=" * 60)

    except FileNotFoundError as e:
        logger.error(f"Archivo no encontrado: {e}")
        sys.exit(1)
    except ConnectionError as e:
        logger.error(f"Error de conexión: {e}")
        sys.exit(1)
    except KeyError as e:
        logger.error(f"Error de configuración: {e}")
        sys.exit(1)
    except Exception as e:
        logger.error(f"Error inesperado: {e}", exc_info=True)
        sys.exit(1)


if __name__ == "__main__":
    main()
