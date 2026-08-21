"""
Fase 3: Motor de Validación por Pares - VERSIÓN SCORING v2.

Flujo de validación dentro de cada grupo_id:
    1. Generar pares (self-join por grupo_id)
    2. Filtrar por compatibilidad de NOMBRES
    3. Evaluar APELLIDO MATERNO (determina umbral de exigencia)
    4. Comparar campos de contacto (building, locality, phone, email)
    5. Aplicar umbral según caso de apellido materno

Reglas de apellido materno:
    - Ambos iguales o ambos null   → umbral NORMAL (2+ campos)
    - Uno null, otro con valor     → umbral ESTRICTO (3+ campos)
    - Ambos diferentes             → RECHAZAR siempre

Scoring campos de contacto:
    Building  = 20 pts
    Locality  = 20 pts
    Phone     = 30 pts (home OR mobile)
    Email     = 30 pts
"""

import logging
from pathlib import Path

import polars as pl

logger = logging.getLogger(__name__)


def _nombres_compatibles(nombre_a: str, nombre_b: str) -> bool:
    """
    Evalúa si dos nombres completos son compatibles.

    Reglas:
    - Subconjuntos: "JOSE" vs "JOSE ALBERTO" -> COMPATIBLE
    - Iniciales: "J" vs "JOSE" -> COMPATIBLE
    - Conflicto: "JOSE LUIS" vs "JOSE ALBERTO" -> NO COMPATIBLE
    """
    if not nombre_a or not nombre_b:
        return True

    partes_a = nombre_a.split()
    partes_b = nombre_b.split()

    set_a = set(partes_a)
    set_b = set(partes_b)

    # Si uno es subconjunto del otro -> compatible
    if set_a.issubset(set_b) or set_b.issubset(set_a):
        return True

    # Verificar iniciales y conflictos
    for i, parte_a in enumerate(partes_a):
        for j, parte_b in enumerate(partes_b):
            if len(parte_a) <= 2 and parte_b.startswith(parte_a[0]):
                continue
            if len(parte_b) <= 2 and parte_a.startswith(parte_b[0]):
                continue
            if i == j and parte_a != parte_b:
                if len(parte_a) > 2 and len(parte_b) > 2:
                    return False

    return True


def _evaluar_materno(mat_a: str, mat_b: str) -> str:
    """
    Evalúa la compatibilidad del apellido materno.

    Returns:
        "AMBOS_NULL"  - Ambos vacíos → umbral normal (2 campos)
        "IGUALES"     - Ambos iguales o inicial compatible → umbral normal (2 campos)
        "UNO_NULL"    - Uno vacío, otro con valor → umbral estricto (3 campos)
        "DIFERENTES"  - Ambos con valor y son diferentes → RECHAZAR

    Detección de iniciales:
        "P" vs "PEINADO" → si la primera letra coincide y uno tiene 1-2 chars → IGUALES
    """
    a_vacio = not mat_a or mat_a.strip() == ""
    b_vacio = not mat_b or mat_b.strip() == ""

    # Ambos vacíos
    if a_vacio and b_vacio:
        return "AMBOS_NULL"

    # Uno vacío
    if a_vacio or b_vacio:
        return "UNO_NULL"

    # Ambos tienen valor - comparar
    if mat_a == mat_b:
        return "IGUALES"

    # Verificar si uno es inicial del otro
    # "P" vs "PEINADO" → compatible si primera letra coincide
    if len(mat_a) <= 2 and mat_b.startswith(mat_a[0]):
        return "IGUALES"
    if len(mat_b) <= 2 and mat_a.startswith(mat_b[0]):
        return "IGUALES"

    # Son diferentes
    return "DIFERENTES"


# Stopwords de dirección que no aportan a la comparación
_STOPWORDS_DIR = {
    "AV", "AVE", "AVENIDA", "CALLE", "BLVD", "BOULEVARD",
    "NUM", "NUMERO", "NO", "EXT", "INT", "INTERIOR", "EXTERIOR",
    "COL", "COLONIA", "MZ", "MZA", "MANZANA", "LT", "LOTE",
    "FRACC", "FRACCIONAMIENTO", "PRIV", "PRIVADA", "PROL",
    "PROLONGACION", "CDA", "CERRADA", "EDIF", "EDIFICIO",
    "DEPTO", "DEPARTAMENTO", "CP", "SN", "SECCION", "SEC",
}


def _similitud_tokens(texto_a: str, texto_b: str) -> float:
    """
    Calcula similitud entre dos textos usando intersección de tokens.

    1. Tokeniza por espacios
    2. Elimina stopwords de dirección
    3. Calcula: intersección / min(len_a, len_b)

    Esto permite que:
    - "NORTE 80 AV VICTORIA NO 6022" vs "NORTE 80 EXT 6022" → alta similitud
    - "SIERRA VERTIENTES NUM 840" vs "SIERRA VERTIENTES 840" → 100%
    - "GERTRUDIS SANCHEZ" vs "GERTRUDIS SANCHEZ 2A SECCION" → 100%

    Returns:
        Float entre 0.0 y 1.0
    """
    if not texto_a or not texto_b:
        return 0.0

    # Tokenizar y quitar stopwords
    tokens_a = {t for t in texto_a.split() if t not in _STOPWORDS_DIR and len(t) > 0}
    tokens_b = {t for t in texto_b.split() if t not in _STOPWORDS_DIR and len(t) > 0}

    if not tokens_a or not tokens_b:
        return 0.0

    # Intersección sobre el menor conjunto
    interseccion = tokens_a & tokens_b
    denominador = min(len(tokens_a), len(tokens_b))

    if denominador == 0:
        return 0.0

    return len(interseccion) / denominador


def validar_pares(input_path: Path, output_path: Path) -> None:
    """
    Evalúa pares de candidatos con el flujo:
    nombre → apellido materno → campos de contacto.
    """
    logger.info(f"Cargando datos normalizados desde: {input_path}")
    df = pl.read_parquet(input_path)

    total_registros = len(df)
    total_grupos = df["grupo_id"].n_unique()
    logger.info(f"Total de registros: {total_registros:,}")
    logger.info(f"Total de grupos: {total_grupos:,}")

    # -------------------------------------------------------------------------
    # Paso 1: Preparar columnas para join
    # -------------------------------------------------------------------------
    # Agregar home_country_code si no existe
    if "home_country_code" not in df.columns:
        df = df.with_columns(pl.lit("").alias("home_country_code"))

    df_join = df.select([
        "membership_number",
        "grupo_id",
        "nombre",
        "app_materno",
        "email_norm",
        "mobile_number_clean",
        "home_number_clean",
        "building_norm",
        "locality_norm",
        "home_country_code",
        "status_cris",
    ])

    # -------------------------------------------------------------------------
    # Paso 2: Self-join por grupo_id (pares A < B)
    # -------------------------------------------------------------------------
    logger.info("Generando pares por self-join en grupo_id...")

    df_pares = (
        df_join.join(df_join, on="grupo_id", suffix="_b")
        .filter(pl.col("membership_number") < pl.col("membership_number_b"))
    )

    logger.info(f"Pares totales generados: {len(df_pares):,}")

    if len(df_pares) == 0:
        _guardar_vacio(output_path)
        return

    # -------------------------------------------------------------------------
    # Paso 3: Filtrar por COMPATIBILIDAD DE NOMBRES
    # -------------------------------------------------------------------------
    logger.info("Filtrando por compatibilidad de nombres...")

    df_pares = df_pares.with_columns(
        pl.struct(["nombre", "nombre_b"])
        .map_elements(
            lambda row: _nombres_compatibles(row["nombre"] or "", row["nombre_b"] or ""),
            return_dtype=pl.Boolean,
        )
        .alias("nombres_ok")
    )

    df_pares = df_pares.filter(pl.col("nombres_ok"))
    logger.info(f"Pares con nombres compatibles: {len(df_pares):,}")

    if len(df_pares) == 0:
        _guardar_vacio(output_path)
        return

    # -------------------------------------------------------------------------
    # Paso 4: Evaluar APELLIDO MATERNO (determina umbral)
    # -------------------------------------------------------------------------
    logger.info("Evaluando apellido materno...")

    # Clasificación con detección de iniciales
    df_pares = df_pares.with_columns(
        pl.struct(["app_materno", "app_materno_b"])
        .map_elements(
            lambda row: _evaluar_materno(row["app_materno"] or "", row["app_materno_b"] or ""),
            return_dtype=pl.Utf8,
        )
        .alias("caso_materno")
    )

    # RECHAZAR pares con apellido materno diferente
    antes = len(df_pares)
    df_pares = df_pares.filter(pl.col("caso_materno") != "DIFERENTES")
    rechazados = antes - len(df_pares)
    logger.info(f"Pares rechazados por apellido materno diferente: {rechazados:,}")
    logger.info(f"Pares restantes: {len(df_pares):,}")

    if len(df_pares) == 0:
        _guardar_vacio(output_path)
        return

    # Definir umbral según caso de apellido materno:
    # IGUALES (exacto) → 1 campo (identidad muy fuerte)
    # INICIAL_OK / AMBOS_NULL / UNO_NULL → 2 campos
    df_pares = df_pares.with_columns(
        pl.when(pl.col("caso_materno") == "IGUALES")
        .then(pl.lit(1))
        .otherwise(pl.lit(2))
        .alias("umbral_campos")
    )

    # -------------------------------------------------------------------------
    # Paso 5: Comparar CAMPOS DE CONTACTO
    # -------------------------------------------------------------------------
    logger.info("Comparando campos de contacto...")

    # Building y Locality: similitud por tokens (no exacta)
    df_pares = df_pares.with_columns([
        pl.struct(["building_norm", "building_norm_b"])
        .map_elements(
            lambda row: _similitud_tokens(row["building_norm"] or "", row["building_norm_b"] or ""),
            return_dtype=pl.Float64,
        )
        .alias("sim_building"),

        pl.struct(["locality_norm", "locality_norm_b"])
        .map_elements(
            lambda row: _similitud_tokens(row["locality_norm"] or "", row["locality_norm_b"] or ""),
            return_dtype=pl.Float64,
        )
        .alias("sim_locality"),
    ])

    # Umbral de similitud para building/locality (configurable)
    UMBRAL_SIMILITUD = 0.50

    df_pares = df_pares.with_columns([
        (pl.col("sim_building") >= UMBRAL_SIMILITUD).alias("match_building"),
        (pl.col("sim_locality") >= UMBRAL_SIMILITUD).alias("match_locality"),

        # Phone coincide (home OR mobile) - comparación exacta
        (
            (
                (pl.col("mobile_number_clean").is_not_null())
                & (pl.col("mobile_number_clean") != "")
                & (pl.col("mobile_number_clean_b").is_not_null())
                & (pl.col("mobile_number_clean_b") != "")
                & (pl.col("mobile_number_clean") == pl.col("mobile_number_clean_b"))
            )
            |
            (
                (pl.col("home_number_clean").is_not_null())
                & (pl.col("home_number_clean") != "")
                & (pl.col("home_number_clean_b").is_not_null())
                & (pl.col("home_number_clean_b") != "")
                & (pl.col("home_number_clean") == pl.col("home_number_clean_b"))
            )
        ).alias("match_phone"),

        # Email coincide - comparación exacta
        (
            (pl.col("email_norm").is_not_null())
            & (pl.col("email_norm") != "")
            & (pl.col("email_norm_b").is_not_null())
            & (pl.col("email_norm_b") != "")
            & (pl.col("email_norm") == pl.col("email_norm_b"))
        ).alias("match_email"),

        # Country code coincide - campo de bajo peso (no cuenta para umbral)
        (
            (pl.col("home_country_code").is_not_null())
            & (pl.col("home_country_code") != "")
            & (pl.col("home_country_code_b").is_not_null())
            & (pl.col("home_country_code_b") != "")
            & (pl.col("home_country_code") == pl.col("home_country_code_b"))
        ).alias("match_country"),
    ])

    # Contar campos coincidentes (sin country - no cuenta para umbral)
    df_pares = df_pares.with_columns(
        (
            pl.col("match_building").cast(pl.Int8)
            + pl.col("match_locality").cast(pl.Int8)
            + pl.col("match_phone").cast(pl.Int8)
            + pl.col("match_email").cast(pl.Int8)
        ).alias("campos_coincidentes")
    )

    # -------------------------------------------------------------------------
    # Paso 6: Clasificar en CONFIRMADOS y POSIBLES
    # -------------------------------------------------------------------------
    # Confirmados: campos >= umbral
    # Posibles: campos >= 1 pero < umbral (tienen algo pero no suficiente)
    # Descartados: campos == 0

    df_pares = df_pares.with_columns(
        pl.when(pl.col("campos_coincidentes") >= pl.col("umbral_campos"))
        .then(pl.lit("CONFIRMADO"))
        .when(pl.col("campos_coincidentes") >= 1)
        .then(pl.lit("POSIBLE"))
        .otherwise(pl.lit("DESCARTADO"))
        .alias("nivel_confianza")
    )

    # Filtrar solo confirmados y posibles (descartar los de 0 campos)
    df_pares = df_pares.filter(pl.col("nivel_confianza") != "DESCARTADO")

    n_confirmados = len(df_pares.filter(pl.col("nivel_confianza") == "CONFIRMADO"))
    n_posibles = len(df_pares.filter(pl.col("nivel_confianza") == "POSIBLE"))
    logger.info(f"Pares CONFIRMADOS: {n_confirmados:,}")
    logger.info(f"Pares POSIBLES (revision manual): {n_posibles:,}")

    if len(df_pares) == 0:
        _guardar_vacio(output_path)
        return

    # -------------------------------------------------------------------------
    # Paso 7: Calcular score y motivo
    # -------------------------------------------------------------------------
    df_resultado = df_pares.with_columns([
        # Score: Building=20, Locality=20, Phone=30, Email=30, Country=10
        (
            pl.col("match_building").cast(pl.Float64) * 20.0
            + pl.col("match_locality").cast(pl.Float64) * 20.0
            + pl.col("match_phone").cast(pl.Float64) * 30.0
            + pl.col("match_email").cast(pl.Float64) * 30.0
            + pl.col("match_country").cast(pl.Float64) * 10.0
        ).alias("porcentaje_similitud"),

        # Motivo match
        (
            pl.lit("NAME+DOB")
            + pl.when(pl.col("match_building")).then(pl.lit(" + BUILDING")).otherwise(pl.lit(""))
            + pl.when(pl.col("match_locality")).then(pl.lit(" + LOCALITY")).otherwise(pl.lit(""))
            + pl.when(pl.col("match_phone")).then(pl.lit(" + PHONE")).otherwise(pl.lit(""))
            + pl.when(pl.col("match_email")).then(pl.lit(" + EMAIL")).otherwise(pl.lit(""))
            + pl.when(pl.col("match_country")).then(pl.lit(" + COUNTRY")).otherwise(pl.lit(""))
        ).alias("motivo_match"),
    ])

    # Seleccionar columnas finales
    df_final = df_resultado.select([
        pl.col("grupo_id"),
        pl.col("membership_number").alias("membership_a"),
        pl.col("membership_number_b").alias("membership_b"),
        pl.col("nombre").alias("nombre_a"),
        pl.col("nombre_b"),
        pl.col("app_materno").alias("materno_a"),
        pl.col("app_materno_b").alias("materno_b"),
        pl.col("caso_materno"),
        pl.col("nivel_confianza"),
        pl.col("motivo_match"),
        pl.col("porcentaje_similitud"),
        pl.col("campos_coincidentes"),
        pl.col("status_cris").alias("status_a"),
        pl.col("status_cris_b").alias("status_b"),
    ])

    df_final.write_parquet(output_path)
    logger.info(f"Pares validados guardados en: {output_path}")


def _guardar_vacio(output_path: Path) -> None:
    """Guarda un DataFrame vacío con el schema esperado."""
    logger.info("No se encontraron pares válidos. Guardando resultado vacío.")
    pl.DataFrame(
        schema={
            "grupo_id": pl.Int64,
            "membership_a": pl.Utf8,
            "membership_b": pl.Utf8,
            "nombre_a": pl.Utf8,
            "nombre_b": pl.Utf8,
            "materno_a": pl.Utf8,
            "materno_b": pl.Utf8,
            "caso_materno": pl.Utf8,
            "motivo_match": pl.Utf8,
            "porcentaje_similitud": pl.Float64,
            "campos_coincidentes": pl.Int8,
            "status_a": pl.Utf8,
            "status_b": pl.Utf8,
        }
    ).write_parquet(output_path)
