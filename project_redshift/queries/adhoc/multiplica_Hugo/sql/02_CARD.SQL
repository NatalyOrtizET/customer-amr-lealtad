-- Consulta: CARD
-- Descripción: Historial de tarjetas con tier asignado (primer registro por socio)
-- Fuente original: código SAS de Hugo
SELECT *,
    CASE
        WHEN tier_code = 'CPTPLUS' THEN 'CABALLERO AGUILA'
        WHEN tier_code = 'CPTITAN' THEN 'TITANIUM'
        WHEN tier_code IN ('CPPLAT', 'CPP06', 'CPP12') THEN 'PLATINUM'
        WHEN tier_code IN ('CPGOLD', 'CPG06', 'CPG12', 'CPGOLDC') THEN 'GOLD'
        WHEN tier_code = 'CPSILVER' THEN 'SILVER'
        WHEN tier_code IN (
            'CPCLASS',
            'COMCLASS',
            'CPSTAFF',
            'SKPCLASS',
            'UNICLASS',
            ''
        ) THEN 'CLASSIC'
        ELSE tier_code
    END AS tier
FROM (
        SELECT *,
            ROW_NUMBER() OVER (
                PARTITION BY membership_number
                ORDER BY seq_no DESC
            ) AS rn
        FROM ldz_cust_eng.ldz_dm_card_history
    ) sub
WHERE rn = 1;