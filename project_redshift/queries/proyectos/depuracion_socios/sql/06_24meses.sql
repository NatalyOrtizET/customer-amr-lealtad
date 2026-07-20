-- ==========================================================================
-- 06 - Socios 24 meses: Excluir socios inscritos en últimos 24 meses
-- Fuente original: 06_24MESES.SAS
-- ==========================================================================
SELECT membership_number,
    join_date
FROM ldz_cust_eng.ldz_dm_golden_record
WHERE join_date >= DATEADD(month, -24, CURRENT_DATE)
ORDER BY join_date;