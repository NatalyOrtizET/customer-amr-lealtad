-- =============================================================================
-- 02_Socios_transaccionales - Transcripción de SAS a Redshift
-- Descripción: Socios inscritos, cancelados y base actual de Multiplica (MTP)
--              agrupados por año y mes (todo el historial)
-- Fuente original: 02_Socios_transaccionales.sas
-- =============================================================================

-- ============ SOCIOS INSCRITOS (primer registro por socio) ============
-- Cuenta de socios distintos que se inscribieron por primera vez en cada mes/año
SELECT
    EXTRACT(YEAR FROM activity_date)  AS anio,
    EXTRACT(MONTH FROM activity_date) AS mes,
    CASE differentiator
        WHEN 'P1000'  THEN 'E'
        WHEN 'P2000'  THEN 'D'
        WHEN 'P7000'  THEN 'C'
        WHEN 'P10000' THEN 'B'
        WHEN 'P25000' THEN 'A'
    END AS plan_mtp,
    differentiator,
    COUNT(DISTINCT membership_number) AS socios
FROM (
    SELECT
        membership_number,
        activity_date,
        differentiator,
        ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY activity_date ASC) AS rn
    FROM ldz_cust_eng.ldz_nair_activities_view_dyn
    WHERE partner_code = 'MTP'
      AND activity_number = 'MTPMES'
      AND charge = 'REGULAR CHARGES'
      AND program_ind = 'PMS'
      AND differentiator IN ('P1000','P2000','P7000','P10000','P25000')
) sub
WHERE rn = 1
GROUP BY
    EXTRACT(YEAR FROM activity_date),
    EXTRACT(MONTH FROM activity_date),
    CASE differentiator
        WHEN 'P1000'  THEN 'E'
        WHEN 'P2000'  THEN 'D'
        WHEN 'P7000'  THEN 'C'
        WHEN 'P10000' THEN 'B'
        WHEN 'P25000' THEN 'A'
    END,
    differentiator
ORDER BY anio, mes, plan_mtp DESC;


-- ============ SOCIOS CANCELADOS (último registro por socio) ============
-- Cuenta de socios distintos cuyo último cargo fue en cada mes/año
SELECT
    EXTRACT(YEAR FROM activity_date)  AS anio,
    EXTRACT(MONTH FROM activity_date) AS mes,
    CASE differentiator
        WHEN 'P1000'  THEN 'E'
        WHEN 'P2000'  THEN 'D'
        WHEN 'P7000'  THEN 'C'
        WHEN 'P10000' THEN 'B'
        WHEN 'P25000' THEN 'A'
    END AS plan_mtp,
    differentiator,
    COUNT(DISTINCT membership_number) AS socios
FROM (
    SELECT
        membership_number,
        activity_date,
        differentiator,
        ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY activity_date DESC) AS rn
    FROM ldz_cust_eng.ldz_nair_activities_view_dyn
    WHERE partner_code = 'MTP'
      AND activity_number = 'MTPMES'
      AND charge = 'REGULAR CHARGES'
      AND program_ind = 'PMS'
      AND differentiator IN ('P1000','P2000','P7000','P10000','P25000')
) sub
WHERE rn = 1
GROUP BY
    EXTRACT(YEAR FROM activity_date),
    EXTRACT(MONTH FROM activity_date),
    CASE differentiator
        WHEN 'P1000'  THEN 'E'
        WHEN 'P2000'  THEN 'D'
        WHEN 'P7000'  THEN 'C'
        WHEN 'P10000' THEN 'B'
        WHEN 'P25000' THEN 'A'
    END,
    differentiator
ORDER BY anio, mes, plan_mtp DESC;


-- ============ BASE ACTUAL (socios activos en el mes más reciente) ============
-- Socios cuyo último registro cae en el mes/año más reciente disponible
SELECT
    CASE differentiator
        WHEN 'P1000'  THEN 'E'
        WHEN 'P2000'  THEN 'D'
        WHEN 'P7000'  THEN 'C'
        WHEN 'P10000' THEN 'B'
        WHEN 'P25000' THEN 'A'
    END AS plan_mtp,
    differentiator,
    COUNT(DISTINCT membership_number) AS socios
FROM (
    SELECT
        membership_number,
        activity_date,
        differentiator,
        ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY activity_date DESC) AS rn
    FROM ldz_cust_eng.ldz_nair_activities_view_dyn
    WHERE partner_code = 'MTP'
      AND activity_number = 'MTPMES'
      AND charge = 'REGULAR CHARGES'
      AND program_ind = 'PMS'
      AND differentiator IN ('P1000','P2000','P7000','P10000','P25000')
) sub
WHERE rn = 1
  AND EXTRACT(YEAR FROM activity_date)  = EXTRACT(YEAR FROM CURRENT_DATE)
  AND EXTRACT(MONTH FROM activity_date) = EXTRACT(MONTH FROM DATEADD(MONTH, -1, CURRENT_DATE))
GROUP BY
    CASE differentiator
        WHEN 'P1000'  THEN 'E'
        WHEN 'P2000'  THEN 'D'
        WHEN 'P7000'  THEN 'C'
        WHEN 'P10000' THEN 'B'
        WHEN 'P25000' THEN 'A'
    END,
    differentiator
ORDER BY plan_mtp DESC;
