-- ==========================================================================
-- 03 - Representantes Legales: Excluir socios corporativos activos
-- Fuente original: 03_REP_LEGAL.SAS
-- ==========================================================================
SELECT DISTINCT mem_number_individual AS membership_number,
    person_id_individual,
    org_id
FROM ldz_cust_eng.ldz_dm_golden_record_corp
WHERE mem_number_individual IS NOT NULL
    AND mem_number_individual <> ''
    AND estatus_cris = 'ACT'
    AND ind_test7 = 0
    AND ind_test = 0;