"""
Fase 2: Filtrado y Normalización Vectorizada con Polars Lazy API.

Aplica las reglas de limpieza definidas en el prompt:
- Exclusión de socios anónimos/nulos
- Normalización de direcciones (building/locality)
- Limpieza y validación de teléfonos
"""

import logging
from pathlib import Path

import polars as pl

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Constantes de normalización
# ---------------------------------------------------------------------------

# Abreviaturas de dirección -> expansión
ABREVIATURAS_DIRECCION: dict[str, str] = {
    "AV": "AVENIDA",
    "AVE": "AVENIDA",
    "BLVD": "BOULEVARD",
    "COL": "COLONIA",
    "MZ": "MANZANA",
    "MZA": "MANZANA",
    "LT": "LOTE",
    "FRACC": "FRACCIONAMIENTO",
    "PRIV": "PRIVADA",
    "PROL": "PROLONGACION",
    "CDA": "CERRADA",
    "EDIF": "EDIFICIO",
    "DEPTO": "DEPARTAMENTO",
    "SE": "SECCION",
    "INT": "INTERIOR",
    "EXT": "EXTERIOR",
}

# Stopwords a eliminar de direcciones
STOPWORDS_DIRECCION: set[str] = {
    "NUM", "NUMERO", "NO", "COL", "COLONIA", "CP", "SN",
}

# Mapa de caracteres acentuados -> sin acento
MAPA_ACENTOS: dict[str, str] = {
    "Á": "A", "É": "E", "Í": "I", "Ó": "O", "Ú": "U",
    "Ä": "A", "Ë": "E", "Ï": "I", "Ö": "O", "Ü": "U",
    "À": "A", "È": "E", "Ì": "I", "Ò": "O", "Ù": "U",
    "Â": "A", "Ê": "E", "Î": "I", "Ô": "O", "Û": "U",
}


def _eliminar_acentos(expr: pl.Expr) -> pl.Expr:
    """Reemplaza caracteres acentuados por su equivalente sin acento."""
    result = expr
    for acento, reemplazo in MAPA_ACENTOS.items():
        result = result.str.replace_all(acento, reemplazo, literal=True)
    return result


def _normalizar_direccion(col_name: str) -> pl.Expr:
    """
    Normaliza una columna de dirección aplicando las 5 reglas:
    1. Mayúsculas
    2. Eliminar acentos
    3. Solo alfanuméricos y espacios
    4. Expandir abreviaturas
    5. Eliminar stopwords
    """
    expr = pl.col(col_name).cast(pl.Utf8).fill_null("")

    # 1. Mayúsculas
    expr = expr.str.to_uppercase()

    # 2. Eliminar acentos
    expr = _eliminar_acentos(expr)

    # 3. Reemplazar separadores (comas, dos puntos, guiones, puntos, slashes) por espacio
    expr = expr.str.replace_all(r"[,.:;/\\-]", " ")

    # 4. Solo alfanuméricos y espacios (quitar lo que quede)
    expr = expr.str.replace_all(r"[^A-Z0-9 ]", "")

    # 5. Expandir abreviaturas (palabra completa con word boundaries)
    for abrev, expansion in ABREVIATURAS_DIRECCION.items():
        expr = expr.str.replace_all(rf"\b{abrev}\b", expansion)

    # 6. Eliminar stopwords
    for stopword in STOPWORDS_DIRECCION:
        expr = expr.str.replace_all(rf"\b{stopword}\b", "")

    # Limpiar espacios múltiples
    expr = expr.str.replace_all(r"\s+", " ").str.strip_chars()

    return expr


def _limpiar_telefono(col_name: str) -> pl.Expr:
    """
    Limpia y valida un teléfono:
    1. Extraer solo dígitos y tomar últimos 10
    2. Invalidar si: <8 dígitos, inicia con 0, todos iguales,
       solo 2 dígitos únicos, secuencia 1234567890, termina en 6+ ceros
    """
    # Extraer solo dígitos
    expr = (
        pl.col(col_name)
        .cast(pl.Utf8)
        .fill_null("")
        .str.replace_all(r"\D", "")
        .str.slice(-10)  # Últimos 10 dígitos
    )
    return expr.alias(f"{col_name}_clean")


def _es_telefono_invalido(telefono: str | None) -> bool:
    """
    Valida un teléfono individual. Retorna True si es INVÁLIDO.

    Reglas de invalidación:
    - Menos de 8 dígitos
    - Inicia con 0
    - Todos los dígitos iguales (ej. 5555555555)
    - Solo 2 dígitos únicos (ej. 5550000000)
    - Secuencia tipo 1234567890
    - Termina en 6+ ceros
    """
    if not telefono or telefono == "":
        return True
    if len(telefono) < 8:
        return True
    if telefono[0] == "0":
        return True
    if telefono.endswith("000000"):
        return True
    # Todos dígitos iguales
    if len(set(telefono)) == 1:
        return True
    # Solo 2 dígitos únicos
    if len(set(telefono)) <= 2:
        return True
    # Secuencia ascendente
    if "1234567890" in telefono:
        return True
    return False


def _invalidar_telefono(col_name: str) -> pl.Expr:
    """
    Retorna null si el teléfono no pasa las validaciones.
    Se aplica después de _limpiar_telefono.
    Usa map_elements para validaciones que requieren lógica compleja.
    """
    return (
        pl.col(col_name)
        .map_elements(
            lambda tel: None if _es_telefono_invalido(tel) else tel,
            return_dtype=pl.Utf8,
        )
        .alias(col_name)
    )


def normalizar_datos(input_path: Path, output_path: Path) -> None:
    """
    Carga candidatos_base.parquet, aplica filtrado y normalización,
    y guarda el resultado normalizado.

    También exporta los socios anónimos/nulos excluidos a un CSV separado.

    Args:
        input_path: Ruta al parquet de candidatos extraídos.
        output_path: Ruta donde guardar el parquet normalizado.
    """
    logger.info(f"Cargando datos desde: {input_path}")

    lf = pl.scan_parquet(input_path)

    # Separar socios anónimos/nulos ANTES de filtrar
    lf_anonimos = lf.filter(
        pl.col("nombre").is_null()
        | (pl.col("nombre") == "")
        | (pl.col("nombre") == "ANONIMO")
        | (pl.col("primer_nombre") == "ANONIMO")
    )

    # Exportar anónimos a CSV en carpeta output
    df_anonimos = lf_anonimos.collect()
    output_dir = Path(__file__).resolve().parent.parent / "output"
    output_dir.mkdir(parents=True, exist_ok=True)
    anonimos_path = output_dir / "socios_anonimos.csv"
    df_anonimos.write_csv(anonimos_path)
    logger.info(f"Socios anónimos/nulos excluidos: {len(df_anonimos):,} -> {anonimos_path}")

    # Filtrar: excluir ANONIMO y nombres nulos
    lf = lf.filter(
        pl.col("nombre").is_not_null()
        & (pl.col("nombre") != "")
        & (pl.col("nombre") != "ANONIMO")
        & (pl.col("primer_nombre") != "ANONIMO")
    )

    # Normalizar direcciones
    lf = lf.with_columns([
        _normalizar_direccion("building").alias("building_norm"),
        _normalizar_direccion("locality").alias("locality_norm"),
    ])

    # Limpiar teléfonos
    lf = lf.with_columns([
        _limpiar_telefono("mobile_number"),
        _limpiar_telefono("home_number"),
    ])

    # Validar teléfonos (invalidar los que no pasan reglas)
    lf = lf.with_columns([
        _invalidar_telefono("mobile_number_clean"),
        _invalidar_telefono("home_number_clean"),
    ])

    # Normalizar email (lowercase, trim)
    lf = lf.with_columns(
        pl.col("email")
        .cast(pl.Utf8)
        .str.to_lowercase()
        .str.strip_chars()
        .alias("email_norm")
    )

    # Recolectar y guardar
    df = lf.collect()
    logger.info(f"Registros después de filtrado: {len(df):,}")

    df.write_parquet(output_path)
    logger.info(f"Datos normalizados guardados en: {output_path}")
