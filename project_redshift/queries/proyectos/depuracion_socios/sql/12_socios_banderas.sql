-- ==========================================================================
-- 12 - Socios Banderas: Generación de banderas de clasificación
-- Fuente original: 12_SOCIOS_BANDERAS.SAS
-- Nota: Query autocontenido con todas las subqueries inline.
-- ==========================================================================
SELECT t1.membership_number,
    t1.join_date_ AS join_date,
    t1.statement_balance,
    gr.balance,
    gr.status_cris,
    gr.email,
    a.fecha_ultima_acc,
    r.fecha_ultima_rwd,
    CASE
        WHEN a.fecha_ultima_acc IS NOT NULL
        AND r.fecha_ultima_rwd IS NOT NULL THEN GREATEST(a.fecha_ultima_acc, r.fecha_ultima_rwd)
        ELSE NULL
    END AS fecha_ultima_actividad,
    CASE
        WHEN a.fecha_ultima_acc IS NOT NULL
        AND r.fecha_ultima_rwd IS NOT NULL THEN DATEDIFF(
            day,
            GREATEST(a.fecha_ultima_acc, r.fecha_ultima_rwd),
            CURRENT_DATE
        )
        ELSE NULL
    END AS dias_inactividad,
    COALESCE(t3.tier_kms_3a, 0) AS tier_kms_3a,
    -- BANDERA 1: Dormido
    CASE
        WHEN gr.balance = 0
        AND a.fecha_ultima_acc IS NULL
        AND r.fecha_ultima_rwd IS NULL THEN 1
        WHEN gr.balance <> 0
        OR a.fecha_ultima_acc IS NOT NULL
        OR r.fecha_ultima_rwd IS NOT NULL THEN 0
        ELSE NULL
    END AS flag_dormido,
    -- FLAG COMUNICABLE
    CASE
        WHEN gr.ind_activo_cris = 1
        AND gr.ind_socio_prueba = 0
        AND gr.ind_staff = 0
        AND gr.ind_unsuscribe = 0
        AND gr.ind_arco = 0
        AND gr.ind_email_valido = 1
        AND gr.ind_no_comunicacion = 0 THEN 1
        ELSE 0
    END AS flag_comun,
    -- BANDERA 2: Sin tier últimos 3 años
    CASE
        WHEN t3.membership_number IS NOT NULL THEN 0
        ELSE 1
    END AS flag_sin_tier,
    -- BANDERA 3: Solo acumulación
    CASE
        WHEN gr.balance = 1
        AND a.fecha_ultima_acc IS NOT NULL
        AND r.fecha_ultima_rwd IS NULL THEN 1
        ELSE 0
    END AS flag_solo_acum,
    -- BANDERA 4: Actividad últimos 12 meses
    CASE
        WHEN (
            a.fecha_ultima_acc >= DATEADD(month, -12, CURRENT_DATE)
            OR r.fecha_ultima_rwd >= DATEADD(month, -12, CURRENT_DATE)
        ) THEN 1
        ELSE 0
    END AS flag_sin_filtros,
    -- BANDERA 5: Excluido 24m
    CASE
        WHEN e24.membership_number IS NOT NULL THEN 1
        ELSE 0
    END AS flag_excluido_24m,
    -- BANDERA 6: Balance bajo (<3000)
    CASE
        WHEN gr.balance >= 3000 THEN 0
        ELSE 1
    END AS flag_balance_bajo
FROM ldz_cust_eng.ldz_adq_names_ls t1
    LEFT JOIN ldz_cust_eng.ldz_dm_golden_record gr ON t1.membership_number = gr.membership_number
    LEFT JOIN (
        SELECT membership_number,
            MAX(activity_date) AS fecha_ultima_acc
        FROM (
                SELECT membership_number,
                    activity_date
                FROM ldz_cust_eng.ldz_air_activities_view_dyn
                WHERE reward_kms > 0
                    AND program_ind = 'PMS'
                UNION ALL
                SELECT membership_number,
                    activity_date
                FROM ldz_cust_eng.ldz_nonair_activities_view_dyn
                WHERE reward_kms > 0
                    AND program_ind = 'PMS'
            ) acc
        GROUP BY membership_number
    ) a ON t1.membership_number = a.membership_number
    LEFT JOIN (
        SELECT membership_number,
            MAX(transaction_date) AS fecha_ultima_rwd
        FROM ldz_cust_eng.ldz_rewards_txs_view_dyn
        WHERE unit_kms < 0
            AND program_ind = 'PMS'
        GROUP BY membership_number
    ) r ON t1.membership_number = r.membership_number
    LEFT JOIN (
        SELECT membership_number,
            SUM(tier_kms) AS tier_kms_3a
        FROM (
                SELECT membership_number,
                    tier_kms
                FROM ldz_cust_eng.ldz_air_activities_view_dyn
                WHERE tier_kms > 0
                    AND transaction_date >= DATEADD(year, -3, CURRENT_DATE)
                    AND program_ind = 'PMS'
                UNION ALL
                SELECT membership_number,
                    tier_kms
                FROM ldz_cust_eng.ldz_nonair_activities_view_dyn
                WHERE tier_kms > 0
                    AND transaction_date >= DATEADD(year, -3, CURRENT_DATE)
                    AND program_ind = 'PMS'
            ) t
        GROUP BY membership_number
    ) t3 ON t1.membership_number = t3.membership_number
    LEFT JOIN (
        SELECT membership_number
        FROM ldz_cust_eng.ldz_dm_golden_record
        WHERE join_date >= DATEADD(month, -24, CURRENT_DATE)
    ) e24 ON t1.membership_number = e24.membership_number
ORDER BY t1.membership_number;