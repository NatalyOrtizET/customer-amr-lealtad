-- ==========================================================================
-- 08 - Puntos Tier: Acumulación tier por año (2023-2026) pivoteado
-- Fuente original: 08_PTS_TIER.SAS
-- ==========================================================================
SELECT membership_number,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2023 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2023,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2024 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2024,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2025 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2025,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2026 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2026
FROM (
        SELECT membership_number,
            tier_kms,
            transaction_date
        FROM ldz_cust_eng.ldz_air_activities_view_dyn
        WHERE program_ind = 'PMS'
            AND activity_date >= '2012-01-01'
        UNION ALL
        SELECT membership_number,
            tier_kms,
            transaction_date
        FROM ldz_cust_eng.ldz_nonair_activities_view_dyn
        WHERE program_ind = 'PMS'
            AND activity_date >= '2012-01-01'
    ) combined
WHERE EXTRACT(
        YEAR
        FROM transaction_date
    ) >= 2023
GROUP BY membership_number
ORDER BY membership_number;