-- ==========================================================================
-- 02 - Cobrand: Socios con cobrand AMX, SE o IND vigente
-- Fuente original: 02_COBRAND.SAS
-- ==========================================================================
SELECT DISTINCT membership_number,
    CASE
        WHEN enhancement_code IN ('AMXPLT', 'AMXGRN', 'AMXGLD') THEN 'AMX'
        WHEN enhancement_code IN ('SEIFNT', 'SEPLAT', 'SECLAS') THEN 'SE'
        WHEN enhancement_code IN (
            'SFIASC',
            'SFIASA',
            'SFIELE',
            'SFIELA',
            'SFIHRZ',
            'SFIHRA',
            'SFIDBT'
        ) THEN 'IND'
        ELSE ''
    END AS con_cobran
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE cobrand_status = 'V'
    AND enhancement_code IN (
        'SEIFNT',
        'SEPLAT',
        'SECLAS',
        'AMXPLT',
        'AMXGRN',
        'AMXGLD',
        'SFIASC',
        'SFIASA',
        'SFIELE',
        'SFIELA',
        'SFIHRZ',
        'SFIHRA',
        'SFIDBT'
    );