-- ==========================================================================
-- 04 - Family Pool: Socios que pertenecen a un pool familiar
-- Fuente original: 04_POOL_FAMILY.SAS
-- Nota: En SAS se conectaba a Oracle (CPREP). Ajustar esquema si difiere en Redshift.
-- ==========================================================================
SELECT DISTINCT active_card_no
FROM ldz_cust_eng.ldz_programme_memberships
WHERE fam_family_id IS NOT NULL;