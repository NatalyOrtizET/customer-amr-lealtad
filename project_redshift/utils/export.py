"""
Utilidad de exportación reutilizable.

Uso desde cualquier main.py:

    from utils.export import exportar

    exportar(df, "nombre_archivo", formato="xlsx")
    exportar(df, "nombre_archivo", formato="csv")
    exportar(df, "nombre_archivo")  # usa el --export del comando
"""

import pandas as pd
from pathlib import Path
from typing import Optional


def exportar(
    df: pd.DataFrame,
    nombre: str,
    formato: Optional[str] = None,
    directorio: Optional[Path] = None,
    **kwargs,
) -> Path:
    """
    Exporta un DataFrame al formato especificado.

    Args:
        df: DataFrame a exportar.
        nombre: Nombre del archivo (sin extensión).
        formato: Formato de salida (csv, xlsx, parquet, json).
                 Si es None, usa "csv" por defecto.
        directorio: Carpeta donde guardar. Si es None, usa la carpeta
                    desde donde se invoca (caller's directory).
        **kwargs: Argumentos adicionales para el método de exportación.
            - sheet_name: Nombre de la hoja en Excel (default: "Sheet1")
            - encoding: Encoding para CSV (default: "utf-8")
            - orient: Orientación para JSON (default: "records")

    Returns:
        Path al archivo generado.

    Ejemplo:
        from utils.export import exportar

        exportar(df_resultado, "socios_merge", formato="xlsx")
        exportar(df_resultado, "socios_merge", formato="csv", directorio=Path("./output"))
    """
    if formato is None:
        formato = "csv"

    formato = formato.lower()

    if directorio is None:
        # Obtener la carpeta del archivo que llamó a esta función
        import inspect
        caller_frame = inspect.stack()[1]
        caller_file = caller_frame.filename
        directorio = Path(caller_file).resolve().parent

    directorio = Path(directorio)
    directorio.mkdir(parents=True, exist_ok=True)

    filepath = directorio / f"{nombre}.{formato}"

    if formato == "csv":
        encoding = kwargs.get("encoding", "utf-8")
        df.to_csv(filepath, index=False, encoding=encoding)

    elif formato == "xlsx":
        sheet_name = kwargs.get("sheet_name", "Sheet1")
        df.to_excel(filepath, index=False, engine="openpyxl", sheet_name=sheet_name)

    elif formato == "parquet":
        df.to_parquet(filepath, index=False)

    elif formato == "json":
        orient = kwargs.get("orient", "records")
        df.to_json(filepath, orient=orient, force_ascii=False, indent=2)

    else:
        raise ValueError(
            f"Formato '{formato}' no soportado. "
            f"Usa: csv, xlsx, parquet, json"
        )

    print(f"✓ Exportado: {filepath}")
    return filepath
