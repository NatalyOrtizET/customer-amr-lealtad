-- Consulta: MULTIPLICA
-- Descripción: Estatus de enhancements con plan y segmentación
-- Fuente original: código SAS de Hugo
CREATE TEMP TABLE multiplica AS
SELECT *,
    EXTRACT(
        YEAR
        FROM cobrand_enrollment_date
    ) AS anio,
    EXTRACT(
        MONTH
        FROM cobrand_enrollment_date
    ) AS mes,
    EXTRACT(
        YEAR
        FROM last_modify_date
    ) AS anio_c,
    EXTRACT(
        MONTH
        FROM last_modify_date
    ) AS mes_c,
    CASE
        enhancement_code
        WHEN 'MKMPA' THEN 'MULTI_BASICO'
        WHEN 'MKMPB' THEN 'MULTI_PRACTICO'
        WHEN 'MKMPF' THEN 'MULTI_MAX'
        WHEN 'MKMPG' THEN 'MULTI_PREMIUM'
        WHEN 'MKMPH' THEN 'MULTI_ELITE'
        WHEN 'MKMBIS' THEN 'MULTI_2DA_CC'
    END AS plan,
    CASE
        enhancement_code
        WHEN 'MKMPA' THEN 'P1000'
        WHEN 'MKMPB' THEN 'P2000'
        WHEN 'MKMPF' THEN 'P7000'
        WHEN 'MKMPG' THEN 'P10000'
        WHEN 'MKMPH' THEN 'P25000'
    END AS differentiator,
    CASE
        WHEN enhancement_code = 'MKMPA' THEN 'E'
        WHEN enhancement_code = 'MKMPB' THEN 'D'
        WHEN enhancement_code = 'MKMPF' THEN 'C'
        WHEN enhancement_code = 'MKMPG' THEN 'B'
        WHEN enhancement_code = 'MKMPH' THEN 'A'
    END AS plan_mtp
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE enhancement_code IN (
        'MKMPA',
        'MKMPB',
        'MKMPC',
        'MKMPD',
        'MKMPE',
        'MKMPF',
        'MKMPG',
        'MKMPH',
        'MKMBIS'
    )
ORDER BY membership_number,
    created DESC;