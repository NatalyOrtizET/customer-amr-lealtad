"""
Ejecutor rápido de queries SQL.

Ejecuta un archivo SQL, query inline, o una variable de un módulo Python.

Uso:
    # Ejecutar un archivo SQL:
    python scripts/run_sql.py --file queries/proyectos/depuracion_socios/sql/01_mtp.sql

    # Ejecutar query inline:
    python scripts/run_sql.py --sql "SELECT COUNT(*) FROM ldz_cust_eng.ldz_dm_status_enhancements"

    # Ejecutar una variable de queries.py:
    python scripts/run_sql.py --query queries.proyectos.depuracion_socios.queries.mtp
    python scripts/run_sql.py --query queries.proyectos.depuracion_socios.queries.socios_filtro
    python scripts/run_sql.py --query queries.proyectos.depuracion_socios.queries.histograma

    # Limitar filas mostradas:
    python scripts/run_sql.py --file mi_query.sql --limit 20

    # Exportar resultado:
    python scripts/run_sql.py --file mi_query.sql --export resultado.csv
"""

import sys
import argparse
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT_DIR))


def parse_arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Ejecuta un query SQL en Redshift y muestra el resultado.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )

    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument(
        "--file", "-f",
        help="Path al archivo .sql a ejecutar (relativo al project_redshift/)",
    )
    group.add_argument(
        "--sql", "-s",
        help="Query SQL inline a ejecutar",
    )
    group.add_argument(
        "--query", "-q",
        help="Variable de un módulo Python. Ej: queries.proyectos.depuracion_socios.queries.mtp",
    )

    parser.add_argument(
        "--limit", "-l",
        type=int,
        default=50,
        help="Máximo de filas a mostrar en terminal (default: 50, 0=todas)",
    )
    parser.add_argument(
        "--count", "-c",
        action="store_true",
        default=False,
        help="Envuelve la query en SELECT COUNT(*) FROM (...)",
    )
    parser.add_argument(
        "--export", "-x",
        default=None,
        help="Exportar resultado a archivo (csv/xlsx). Ej: resultado.csv",
    )
    parser.add_argument(
        "--env", "-e",
        default="DEV",
        help="Ambiente: DEV o PROD (default: DEV)",
    )

    return parser.parse_args()


def read_sql(file_path: str) -> str:
    """Lee un archivo SQL. Busca relativo a project_redshift/ o como path absoluto."""
    path = Path(file_path)

    if not path.is_absolute():
        path = ROOT_DIR / path

    if not path.exists():
        raise FileNotFoundError(f"No se encontró el archivo: {path}")

    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def load_query_variable(dotted_path: str) -> str:
    """
    Carga una variable SQL de un módulo Python.
    
    Ej: 'queries.proyectos.depuracion_socios.queries.mtp'
    -> importa el módulo y retorna el valor de la variable 'mtp'
    """
    import importlib

    parts = dotted_path.rsplit(".", 1)
    if len(parts) != 2:
        raise ValueError(
            f"Formato inválido: '{dotted_path}'. "
            f"Usa: modulo.variable (ej: queries.proyectos.depuracion_socios.queries.mtp)"
        )

    module_path, var_name = parts

    try:
        module = importlib.import_module(module_path)
    except ModuleNotFoundError as e:
        raise ModuleNotFoundError(
            f"No se pudo importar el módulo '{module_path}'. "
            f"Asegúrate de ejecutar desde project_redshift/. Error: {e}"
        ) from e

    if not hasattr(module, var_name):
        available = [k for k in dir(module) if not k.startswith("_")]
        raise AttributeError(
            f"El módulo '{module_path}' no tiene la variable '{var_name}'.\n"
            f"Variables disponibles: {', '.join(available)}"
        )

    sql = getattr(module, var_name)
    if not isinstance(sql, str):
        raise TypeError(f"La variable '{var_name}' no es un string SQL, es {type(sql).__name__}")

    return sql


def main() -> None:
    import os
    import pandas as pd

    args = parse_arguments()
    os.environ["ENVIRONMENT"] = args.env.upper()

    from connection.redshift_connection import RedshiftConnection

    # Obtener el SQL
    if args.file:
        sql = read_sql(args.file)
        query_name = Path(args.file).stem
        print(f"\n📄 Archivo: {args.file}")
    elif args.query:
        sql = load_query_variable(args.query)
        query_name = args.query.rsplit(".", 1)[-1]
        print(f"\n🔗 Variable: {args.query}")
    else:
        sql = args.sql
        query_name = "inline"
        print(f"\n📝 Query: {sql[:100]}{'...' if len(sql) > 100 else ''}")

    print(f"{'─' * 60}")

    # Wrap en COUNT si se pidió
    if args.count:
        sql = f"SELECT COUNT(*) AS total FROM ({sql}) _count"
        print("🔢 Modo COUNT activado")

    # Ejecutar
    with RedshiftConnection() as rs:
        df = rs.execute_query(sql, query_name=query_name)

    # Mostrar resultados
    print(f"\n✅ Resultado: {len(df):,} filas × {len(df.columns)} columnas")
    print(f"{'─' * 60}")

    if df.empty:
        print("(sin resultados)")
    else:
        pd.set_option("display.max_columns", None)
        pd.set_option("display.width", None)
        pd.set_option("display.max_colwidth", 40)

        if args.limit == 0:
            print(df.to_string(index=False))
        else:
            print(df.head(args.limit).to_string(index=False))
            if len(df) > args.limit:
                print(f"\n... ({len(df) - args.limit:,} filas más)")

    # Exportar si se pidió
    if args.export:
        export_path = ROOT_DIR / "exports" / args.export
        export_path.parent.mkdir(parents=True, exist_ok=True)

        if args.export.endswith(".csv"):
            df.to_csv(export_path, index=False, encoding="utf-8")
        elif args.export.endswith(".xlsx"):
            df.to_excel(export_path, index=False, engine="openpyxl")
        else:
            df.to_csv(export_path, index=False, encoding="utf-8")

        print(f"\n💾 Exportado: {export_path}")

    print()


if __name__ == "__main__":
    main()
