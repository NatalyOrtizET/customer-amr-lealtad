-- =============================================================================
-- 02_Socios_transaccionales_base
-- Descripción: Base de socios con movimientos transaccionales de Multiplica (MTP)
--              Todo el historial, agrupado por año y mes
-- Fuente: ldz_cust_eng.ldz_nair_activities_view_dyn
-- =============================================================================

SELECT
    membership_number,
    EXTRACT(YEAR FROM activity_date)  AS anio,
    EXTRACT(MONTH FROM activity_date) AS mes,
    differentiator,
    CASE differentiator
        WHEN 'P1000'  THEN 'E'
        WHEN 'P2000'  THEN 'D'
        WHEN 'P7000'  THEN 'C'
        WHEN 'P10000' THEN 'B'
        WHEN 'P25000' THEN 'A'
    END AS plan_mtp,
    COUNT(*) AS total_transacciones,
    SUM(reward_kms) AS total_puntos
FROM ldz_cust_eng.ldz_nair_activities_view_dyn
WHERE partner_code = 'MTP'
  AND activity_number = 'MTPMES'
  AND charge = 'REGULAR CHARGES'
  AND program_ind = 'PMS'
  AND differentiator IN ('P1000','P2000','P7000','P10000','P25000')
GROUP BY
    membership_number,
    EXTRACT(YEAR FROM activity_date),
    EXTRACT(MONTH FROM activity_date),
    differentiator
ORDER BY membership_number, anio, mes;
