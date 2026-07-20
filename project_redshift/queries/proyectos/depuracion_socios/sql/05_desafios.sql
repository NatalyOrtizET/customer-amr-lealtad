-- ==========================================================================
-- 05 - Desafíos: Socios con desafío vigente
-- Fuente original: 05_DESAFIOS.SAS
-- ==========================================================================
SELECT DISTINCT membership_number
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE enhancement_code = 'DESAF'
    AND cobrand_status = 'V';