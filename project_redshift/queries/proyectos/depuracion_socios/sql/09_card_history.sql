-- ==========================================================================
-- 09 - Card History: Obtención del tier actual por socio (último registro)
-- Fuente original: 09_CARD_HISTORY.SAS
-- ==========================================================================
SELECT sub.*,
    CASE
        WHEN sub.tier_code = 'CPTPLUS' THEN 'CABALLERO AGUILA'
        WHEN sub.tier_code = 'CPTITAN' THEN 'TITANIUM'
        WHEN sub.tier_code IN ('CPPLAT', 'CPP06', 'CPP12') THEN 'PLATINUM'
        WHEN sub.tier_code IN ('CPGOLD', 'CPG06', 'CPG12', 'CPGOLDC') THEN 'GOLD'
        WHEN sub.tier_code = 'CPSILVER' THEN 'SILVER'
        WHEN sub.tier_code IN (
            'CPCLASS',
            'COMCLASS',
            'CPSTAFF',
            'SKPCLASS',
            'UNICLASS',
            ''
        ) THEN 'CLASSIC'
        ELSE sub.tier_code
    END AS tier
FROM (
        SELECT *,
            ROW_NUMBER() OVER (
                PARTITION BY membership_number
                ORDER BY seq_no DESC
            ) AS rn
        FROM ldz_cust_eng.ldz_dm_card_history
    ) sub
WHERE sub.rn = 1;