-- ==========================================================================
-- 01 - Socios MTP: Excluir socios con suscripción MTP vigente
-- Fuente original: 01_MTP.sas
-- ==========================================================================
SELECT DISTINCT membership_number
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE cobrand_status = 'V'
    AND enhancement_code IN (
        'MKMPA',
        'MKMPB',
        'MKMPC',
        'MKMPD',
        'MKMPE',
        'MKMPF',
        'MKMPG',
        'MKMPH',
        'MKMBIS'
    );