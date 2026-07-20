-- ==========================================================================
-- 11 - Acumulaciones y Redenciones: Última actividad + días inactividad
-- Fuente original: 11_ACC_RWD.SAS
-- Nota: Este query es autocontenido, inline las subqueries de acum/rwd.
-- ==========================================================================
SELECT t1.membership_number,
    t1.join_date_ AS join_date,
    t1.statement_balance,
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
    END AS dias_inactividad
FROM ldz_cust_eng.ldz_adq_names_ls t1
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
ORDER BY t1.membership_number;