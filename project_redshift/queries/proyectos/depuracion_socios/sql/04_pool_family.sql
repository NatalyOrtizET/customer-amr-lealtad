-- ==========================================================================
-- 04 - Family Pool: Socios que pertenecen a un pool familiar
-- Fuente original: 04_POOL_FAMILY.SAS
-- Nota: En SAS se conectaba a Oracle (CPREP). Ajustar esquema si difiere en Redshift.
-- ==========================================================================
select membership_number
from ldz_cust_eng.ldz_dm_golden_record
where membership_number in (
        select membership_number
        from ldz_cust_eng.ldz_dm_family_relationships
    )
    or membership_number in (
        select related_membership_number
        from ldz_cust_eng.ldz_dm_family_relationships
    );