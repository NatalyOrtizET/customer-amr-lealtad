"""
Fase 4: Clasificación y Exportación Segmentada.

Genera archivos por nivel de confianza:
- CONFIRMADOS: duplicados con alta confianza (accionar sin revisión)
- POSIBLES: duplicados probables (requieren revisión manual)
- DESCARTADOS: no son duplicados

Cada nivel se segmenta por status: activos vs mixtos.

INVARIANTE: anónimos + confirmados + posibles + descartados = candidatos_base totales
"""

import logging
from pathlib import Path

import polars as pl

logger = logging.getLogger(__name__)


def _obtener_socios_por_nivel(df_pares: pl.DataFrame, nivel: str) -> set[str]:
    """Extrae membership_numbers para un nivel de confianza específico."""
    df_nivel = df_pares.filter(pl.col("nivel_confianza") == nivel)
    if len(df_nivel) == 0:
        return set()
    socios_a = set(df_nivel["membership_a"].to_list())
    socios_b = set(df_nivel["membership_b"].to_list())
    return socios_a | socios_b


def _clasificar_status_grupo(df_grupo: pl.DataFrame) -> str:
    """Activos: todos ACT. Mixtos: variedad de estatus."""
    statuses = df_grupo["status_cris"].unique().to_list()
    statuses = [s for s in statuses if s is not None]
    if len(statuses) == 1 and statuses[0] == "ACT":
        return "activos"
    return "mixtos"


def _segmentar_por_status(df: pl.DataFrame) -> tuple[pl.DataFrame, pl.DataFrame]:
    """Separa un DataFrame en activos y mixtos por grupo_id."""
    if len(df) == 0:
        return pl.DataFrame(), pl.DataFrame()

    activos_list = []
    mixtos_list = []

    for grupo_df in df.partition_by("grupo_id", maintain_order=True):
        if _clasificar_status_grupo(grupo_df) == "activos":
            activos_list.append(grupo_df)
        else:
            mixtos_list.append(grupo_df)

    df_activos = pl.concat(activos_list) if activos_list else pl.DataFrame()
    df_mixtos = pl.concat(mixtos_list) if mixtos_list else pl.DataFrame()
    return df_activos, df_mixtos


def _enriquecer_con_auditoria(
    df: pl.DataFrame, df_pares: pl.DataFrame, nivel: str
) -> pl.DataFrame:
    """Agrega columnas de auditoría (id_duplicado, motivo, score) al DataFrame."""
    df_nivel = df_pares.filter(pl.col("nivel_confianza") == nivel)
    if len(df_nivel) == 0 or len(df) == 0:
        return df

    auditoria_records = []
    for row in df_nivel.iter_rows(named=True):
        auditoria_records.append({
            "membership_number": row["membership_a"],
            "grupo_id_dup": row["grupo_id"],
            "id_duplicado": row["membership_b"],
            "motivo_match": row["motivo_match"],
            "porcentaje_similitud": row["porcentaje_similitud"],
            "nivel_confianza": row["nivel_confianza"],
        })
        auditoria_records.append({
            "membership_number": row["membership_b"],
            "grupo_id_dup": row["grupo_id"],
            "id_duplicado": row["membership_a"],
            "motivo_match": row["motivo_match"],
            "porcentaje_similitud": row["porcentaje_similitud"],
            "nivel_confianza": row["nivel_confianza"],
        })

    df_auditoria = pl.DataFrame(auditoria_records)
    df_auditoria_agg = df_auditoria.group_by("membership_number").agg([
        pl.col("grupo_id_dup").first(),
        pl.col("id_duplicado").first(),
        pl.col("motivo_match").first(),
        pl.col("porcentaje_similitud").max(),
        pl.col("nivel_confianza").first(),
    ])

    return df.join(df_auditoria_agg, on="membership_number", how="left")


def clasificar_y_exportar(
    pares_path: Path,
    candidatos_path: Path,
    output_dir: Path,
) -> None:
    """
    Clasifica resultados en 3 niveles de confianza y exporta CSVs.

    Archivos generados:
        - socios_duplicados_confirmados_activos.csv
        - socios_duplicados_confirmados_mixtos.csv
        - socios_duplicados_posibles_activos.csv
        - socios_duplicados_posibles_mixtos.csv
        - socios_descartados_activos.csv
        - socios_descartados_mixtos.csv
    """
    df_pares = pl.read_parquet(pares_path)
    df_candidatos = pl.read_parquet(candidatos_path)

    logger.info(f"Pares totales (confirmados + posibles): {len(df_pares):,}")
    logger.info(f"Candidatos (post-filtro anónimos): {len(df_candidatos):,}")

    # Separar memberships por nivel
    socios_confirmados = _obtener_socios_por_nivel(df_pares, "CONFIRMADO")
    socios_posibles = _obtener_socios_por_nivel(df_pares, "POSIBLE")
    # Quitar de posibles los que ya están en confirmados
    socios_posibles = socios_posibles - socios_confirmados

    todos_dup = socios_confirmados | socios_posibles

    logger.info(f"Socios CONFIRMADOS: {len(socios_confirmados):,}")
    logger.info(f"Socios POSIBLES: {len(socios_posibles):,}")

    # Separar DataFrames
    df_confirmados = df_candidatos.filter(
        pl.col("membership_number").is_in(list(socios_confirmados))
    )
    df_posibles = df_candidatos.filter(
        pl.col("membership_number").is_in(list(socios_posibles))
    )
    df_descartados = df_candidatos.filter(
        ~pl.col("membership_number").is_in(list(todos_dup))
    )

    logger.info(f"Registros confirmados: {len(df_confirmados):,}")
    logger.info(f"Registros posibles: {len(df_posibles):,}")
    logger.info(f"Registros descartados: {len(df_descartados):,}")

    # Validar conteo
    total = len(df_confirmados) + len(df_posibles) + len(df_descartados)
    assert total == len(df_candidatos), (
        f"ERROR DE CONTEO: {total} != {len(df_candidatos)}"
    )

    # Enriquecer con auditoría
    df_confirmados = _enriquecer_con_auditoria(df_confirmados, df_pares, "CONFIRMADO")
    df_posibles = _enriquecer_con_auditoria(df_posibles, df_pares, "POSIBLE")

    # Segmentar por status
    df_conf_act, df_conf_mix = _segmentar_por_status(df_confirmados)
    df_pos_act, df_pos_mix = _segmentar_por_status(df_posibles)
    df_desc_act, df_desc_mix = _segmentar_por_status(df_descartados)

    # ---------------------------------------------------------------------------
    # Exportar
    # ---------------------------------------------------------------------------
    output_dir.mkdir(parents=True, exist_ok=True)

    archivos = {
        "socios_duplicados_confirmados_activos.csv": df_conf_act,
        "socios_duplicados_confirmados_mixtos.csv": df_conf_mix,
        "socios_duplicados_posibles_activos.csv": df_pos_act,
        "socios_duplicados_posibles_mixtos.csv": df_pos_mix,
        "socios_descartados_activos.csv": df_desc_act,
        "socios_descartados_mixtos.csv": df_desc_mix,
    }

    total_exportados = 0
    for nombre, df in archivos.items():
        path = output_dir / nombre
        if len(df) > 0:
            df.write_csv(path)
            logger.info(f"  ✓ {nombre}: {len(df):,} registros")
            total_exportados += len(df)
        else:
            logger.info(f"  ○ {nombre}: 0 registros (no generado)")

    # Leer conteo de anónimos
    anonimos_path = output_dir / "socios_anonimos.csv"
    n_anonimos = 0
    if anonimos_path.exists():
        df_anon = pl.read_csv(anonimos_path, infer_schema_length=0)
        n_anonimos = len(df_anon)

    # Resumen final
    logger.info("")
    logger.info("=" * 60)
    logger.info("RESUMEN DE EXPORTACIÓN:")
    logger.info(f"  Socios anónimos:                 {n_anonimos:,}")
    logger.info(f"  Duplicados CONFIRMADOS activos:  {len(df_conf_act):,}")
    logger.info(f"  Duplicados CONFIRMADOS mixtos:   {len(df_conf_mix):,}")
    logger.info(f"  Duplicados POSIBLES activos:     {len(df_pos_act):,}")
    logger.info(f"  Duplicados POSIBLES mixtos:      {len(df_pos_mix):,}")
    logger.info(f"  Descartados activos:             {len(df_desc_act):,}")
    logger.info(f"  Descartados mixtos:              {len(df_desc_mix):,}")
    logger.info(f"  ─────────────────────────────────────")
    logger.info(f"  TOTAL (sin anónimos):            {total_exportados:,}")
    logger.info(f"  TOTAL (con anónimos):            {total_exportados + n_anonimos:,}")
    logger.info("=" * 60)
