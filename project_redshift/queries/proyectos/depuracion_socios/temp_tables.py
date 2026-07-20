"""
Módulo de tablas temporales para Depuración de Socios.
=====================================================

Define el pipeline como una lista ordenada de pasos.
Cada paso tiene:
  - name: nombre de la tabla temporal (#tmp_xxx)
  - sql: SELECT que genera los datos de esa tabla
  - depends_on: lista de tablas temporales que necesita (para documentación)

Las queries base se importan de queries.py para reutilización.
El ejecutor (run_depuracion.py) itera sobre PIPELINE y crea cada temp table.

Uso desde otro proyecto:
    from queries.proyectos.depuracion_socios.temp_tables import PIPELINE, build_create_temp
"""

from . import queries as q


# ============================================================
# Función utilitaria: Construye el DDL de CREATE TEMP TABLE
# ============================================================
def build_create_temp(table_name: str, select_sql: str) -> str:
    """
    Genera el SQL para crear una tabla temporal en Redshift.

    Args:
        table_name: Nombre de la tabla (sin #). Se agrega automáticamente.
        select_sql: SELECT que alimenta la tabla.

    Returns:
        SQL completo: DROP IF EXISTS + CREATE TEMP TABLE AS SELECT.
    """
    return f"DROP TABLE IF EXISTS #tmp_{table_name};\nCREATE TEMP TABLE #tmp_{table_name} AS\n{select_sql};"


# ============================================================
# PIPELINE: Lista ordenada de pasos (01-14)
# Cada entrada referencia directamente las queries de queries.py
# ============================================================

PIPELINE = [
    # --- Exclusiones base (01-07) ---
    {
        "step": 1,
        "name": "mtp",
        "description": "Socios con suscripción MTP vigente",
        "sql": q.mtp,
        "depends_on": [],
    },
    {
        "step": 2,
        "name": "cobrand",
        "description": "Socios con cobrand AMX/SE/IND vigente",
        "sql": q.cobrand,
        "depends_on": [],
    },
    {
        "step": 3,
        "name": "rep_legal",
        "description": "Representantes legales corporativos activos",
        "sql": q.rep_legal,
        "depends_on": [],
    },
    {
        "step": 4,
        "name": "pool_family",
        "description": "Socios en pool familiar",
        "sql": q.pool_family,
        "depends_on": [],
    },
    {
        "step": 5,
        "name": "desafios",
        "description": "Socios con desafío vigente",
        "sql": q.desafios,
        "depends_on": [],
    },
    {
        "step": 6,
        "name": "24meses",
        "description": "Socios inscritos en últimos 24 meses",
        "sql": q.socios_24m,
        "depends_on": [],
    },
    {
        "step": 7,
        "name": "cts_test_prod",
        "description": "Cuentas test productivas (hardcoded)",
        "sql": q.cts_test_prod,
        "depends_on": [],
    },

    # --- Dimensiones de socios (08-09) ---
    {
        "step": 8,
        "name": "pts_tier",
        "description": "Puntos tier por año (2023-2026)",
        "sql": q.pts_tier,
        "depends_on": [],
    },
    {
        "step": 9,
        "name": "card_history",
        "description": "Tier actual por socio (último registro)",
        "sql": q.card_history,
        "depends_on": [],
    },

    # --- Socios filtro (10): depende de 01-09 ---
    {
        "step": 10,
        "name": "socios_filtro",
        "description": "Socios Classic excluyendo MTP, cobrand, rep legal, etc.",
        "sql": """
SELECT 
    t1.membership_number,
    t1.dob::DATE AS dob,
    EXTRACT(YEAR FROM t1.dob) AS year_dob,
    t1.first_name,
    t1.lastname,
    t1.initials,
    t1.gender,
    t1.country_code,
    t1.email,
    t1.join_date_ AS join_date,
    t1.media_code,
    t1.statement_balance,
    t1.tier_code,
    c.tier,
    ta.tier_2023,
    ta.tier_2024,
    ta.tier_2025,
    ta.tier_2026
FROM ldz_cust_eng.ldz_adq_names_ls t1
LEFT JOIN #tmp_pts_tier ta ON t1.membership_number = ta.membership_number
LEFT JOIN #tmp_card_history c ON t1.membership_number = c.membership_number
WHERE t1.membership_number NOT IN (SELECT membership_number FROM #tmp_mtp)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #tmp_cobrand)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #tmp_rep_legal)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #tmp_pool_family)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #tmp_cts_test_prod)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #tmp_desafios)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #tmp_24meses)
  AND c.tier = 'CLASSIC'
""".strip(),
        "depends_on": [
            "mtp", "cobrand", "rep_legal", "pool_family",
            "cts_test_prod", "desafios", "24meses", "pts_tier", "card_history",
        ],
    },

    # --- Actividad (11-12) ---
    {
        "step": 11,
        "name": "ultima_acc",
        "description": "Última fecha de acumulación por socio",
        "sql": q.ultima_acc,
        "depends_on": [],
    },
    {
        "step": 12,
        "name": "ultima_rwd",
        "description": "Última fecha de redención por socio",
        "sql": q.ultima_rwd,
        "depends_on": [],
    },

    # --- Tier 3 años (auxiliar para banderas) ---
    {
        "step": 13,
        "name": "tier_3anios",
        "description": "Acumulación tier últimos 3 años",
        "sql": q.tier_3anios,
        "depends_on": [],
    },

    # --- Futuros vuelos (13) ---
    {
        "step": 14,
        "name": "futuros_vuelos",
        "description": "Socios con vuelo futuro (próximos 11 meses)",
        "sql": q.futuros_vuelos,
        "depends_on": [],
    },

    # --- 14: Union bandera FF (resultado final con todas las banderas) ---
    {
        "step": 15,
        "name": "depuracion_final",
        "description": "Socios con todas las banderas + vuelo futuro",
        "sql": """
SELECT 
    t1.membership_number,
    t1.join_date_ AS join_date,
    t1.statement_balance,
    CASE WHEN sf.membership_number IS NOT NULL THEN 'Cuentas_filtro'
         ELSE 'Cuentas_sin_filtro'
    END AS flag,
    gr.balance,
    gr.status_cris,
    gr.email,
    acc.fecha_ultima_acc,
    rwd.fecha_ultima_rwd,
    CASE 
        WHEN acc.fecha_ultima_acc IS NOT NULL AND rwd.fecha_ultima_rwd IS NOT NULL 
            THEN GREATEST(acc.fecha_ultima_acc, rwd.fecha_ultima_rwd)
        ELSE NULL
    END AS fecha_ultima_actividad,
    CASE 
        WHEN acc.fecha_ultima_acc IS NOT NULL AND rwd.fecha_ultima_rwd IS NOT NULL 
            THEN DATEDIFF(day, GREATEST(acc.fecha_ultima_acc, rwd.fecha_ultima_rwd), CURRENT_DATE)
        ELSE NULL
    END AS dias_inactividad,
    COALESCE(t3.tier_kms_3a, 0) AS tier_kms_3a,
    -- BANDERA 1: Dormido
    CASE 
        WHEN gr.balance = 0 AND acc.fecha_ultima_acc IS NULL AND rwd.fecha_ultima_rwd IS NULL THEN 1
        WHEN gr.balance <> 0 OR acc.fecha_ultima_acc IS NOT NULL OR rwd.fecha_ultima_rwd IS NOT NULL THEN 0
        ELSE NULL
    END AS flag_dormido,
    -- FLAG COMUNICABLE
    CASE 
        WHEN gr.ind_activo_cris = 1 AND gr.ind_socio_prueba = 0 AND gr.ind_staff = 0
             AND gr.ind_unsuscribe = 0 AND gr.ind_arco = 0 
             AND gr.ind_email_valido = 1 AND gr.ind_no_comunicacion = 0
        THEN 1 ELSE 0
    END AS flag_comun,
    -- BANDERA 2: Sin tier últimos 3 años
    CASE WHEN t3.membership_number IS NOT NULL THEN 0 ELSE 1 END AS flag_sin_tier,
    -- BANDERA 3: Solo acumulación
    CASE 
        WHEN gr.balance = 1 AND acc.fecha_ultima_acc IS NOT NULL AND rwd.fecha_ultima_rwd IS NULL THEN 1
        ELSE 0
    END AS flag_solo_acum,
    -- BANDERA 4: Actividad últimos 12 meses
    CASE 
        WHEN (acc.fecha_ultima_acc >= DATEADD(month, -12, CURRENT_DATE)
              OR rwd.fecha_ultima_rwd >= DATEADD(month, -12, CURRENT_DATE))
        THEN 1 ELSE 0
    END AS flag_sin_filtros,
    -- BANDERA 5: Excluido 24m
    CASE WHEN e24.membership_number IS NOT NULL THEN 1 ELSE 0 END AS flag_excluido_24m,
    -- BANDERA 6: Balance bajo (<3000)
    CASE WHEN gr.balance >= 3000 THEN 0 ELSE 1 END AS flag_balance_bajo,
    -- BANDERA 7: Vuelo futuro
    CASE WHEN ff.membership_number IS NOT NULL THEN 1 ELSE 0 END AS flag_vuelo_fut
FROM ldz_cust_eng.ldz_adq_names_ls t1
LEFT JOIN #tmp_socios_filtro sf ON t1.membership_number = sf.membership_number
LEFT JOIN ldz_cust_eng.ldz_dm_golden_record gr ON t1.membership_number = gr.membership_number
LEFT JOIN #tmp_ultima_acc acc ON t1.membership_number = acc.membership_number
LEFT JOIN #tmp_ultima_rwd rwd ON t1.membership_number = rwd.membership_number
LEFT JOIN #tmp_tier_3anios t3 ON t1.membership_number = t3.membership_number
LEFT JOIN #tmp_24meses e24 ON t1.membership_number = e24.membership_number
LEFT JOIN #tmp_futuros_vuelos ff ON t1.membership_number = ff.membership_number
""".strip(),
        "depends_on": [
            "socios_filtro", "ultima_acc", "ultima_rwd",
            "tier_3anios", "24meses", "futuros_vuelos",
        ],
    },
]
