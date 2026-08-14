-- =============================================================================
-- MULTIPLICA - Script consolidado y optimizado para Redshift
-- Descripción: Perfilamiento de socios Multiplica (activos y cancelados)
-- Fuente original: código SAS de Hugo
-- =============================================================================

-- ============ 00. VISTAS BASE ============
DROP TABLE IF EXISTS air_act;
CREATE TEMP TABLE air_act AS
SELECT membership_number, activity_date, transaction_date, reward_kms, qrs_code,
       partner_code, activity_number, charge, differentiator,
       city_pair_location, flying_type, pnr, ticket_number,
       flight_market, marketing_flight_no, operating_flight_no, accrual_class
FROM ldz_cust_eng.ldz_air_activities_view_dyn
WHERE transaction_date >= '2012-01-01'
  AND activity_date   >= '2012-01-01'
  AND program_ind = 'PMS';

DROP TABLE IF EXISTS nair_act;
CREATE TEMP TABLE nair_act AS
SELECT membership_number, activity_date, reward_kms,
       partner_code, activity_number, charge, differentiator
FROM ldz_cust_eng.ldz_nair_activities_view_dyn
WHERE transaction_date >= '2012-01-01'
  AND activity_date   >= '2012-01-01'
  AND program_ind = 'PMS';

DROP TABLE IF EXISTS rewards_txs;
CREATE TEMP TABLE rewards_txs AS
SELECT membership_number, activity_date, unit_kms, qrs_code, activity_number
FROM ldz_cust_eng.ldz_rewards_transactions_view
WHERE transaction_date >= '2012-01-01'
  AND program_ind = 'PMS';


-- ============ 01. MULTIPLICA (MTP) ============
DROP TABLE IF EXISTS multiplica;
CREATE TEMP TABLE multiplica AS
SELECT *,
    EXTRACT(YEAR  FROM cobrand_enrollment_date) AS anio,
    EXTRACT(MONTH FROM cobrand_enrollment_date) AS mes,
    EXTRACT(YEAR  FROM last_modify_date)        AS anio_c,
    EXTRACT(MONTH FROM last_modify_date)        AS mes_c,
    CASE enhancement_code
        WHEN 'MKMPA' THEN 'MULTI_BASICO'
        WHEN 'MKMPB' THEN 'MULTI_PRACTICO'
        WHEN 'MKMPF' THEN 'MULTI_MAX'
        WHEN 'MKMPG' THEN 'MULTI_PREMIUM'
        WHEN 'MKMPH' THEN 'MULTI_ELITE'
        WHEN 'MKMBIS' THEN 'MULTI_2DA_CC'
    END AS plan,
    CASE enhancement_code
        WHEN 'MKMPA' THEN 'P1000'
        WHEN 'MKMPB' THEN 'P2000'
        WHEN 'MKMPF' THEN 'P7000'
        WHEN 'MKMPG' THEN 'P10000'
        WHEN 'MKMPH' THEN 'P25000'
    END AS differentiator_mtp,
    CASE enhancement_code
        WHEN 'MKMPA' THEN 'E'
        WHEN 'MKMPB' THEN 'D'
        WHEN 'MKMPF' THEN 'C'
        WHEN 'MKMPG' THEN 'B'
        WHEN 'MKMPH' THEN 'A'
    END AS plan_mtp
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE enhancement_code IN ('MKMPA','MKMPB','MKMPC','MKMPD','MKMPE','MKMPF','MKMPG','MKMPH','MKMBIS');


-- ============ 02. CARD ============
DROP TABLE IF EXISTS card;
CREATE TEMP TABLE card AS
SELECT membership_number,
    CASE
        WHEN tier_code = 'CPTPLUS' THEN 'CABALLERO AGUILA'
        WHEN tier_code = 'CPTITAN' THEN 'TITANIUM'
        WHEN tier_code IN ('CPPLAT','CPP06','CPP12') THEN 'PLATINUM'
        WHEN tier_code IN ('CPGOLD','CPG06','CPG12','CPGOLDC') THEN 'GOLD'
        WHEN tier_code = 'CPSILVER' THEN 'SILVER'
        WHEN tier_code IN ('CPCLASS','COMCLASS','CPSTAFF','SKPCLASS','UNICLASS','') THEN 'CLASSIC'
        ELSE tier_code
    END AS tier
FROM (
    SELECT membership_number, tier_code,
           ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY seq_no DESC) AS rn
    FROM ldz_cust_eng.ldz_dm_card_history
) sub
WHERE rn = 1;


-- ============ 03. COBRAND ============
DROP TABLE IF EXISTS cobrand;
CREATE TEMP TABLE cobrand AS
SELECT
    membership_number,
    LISTAGG(enhancement_code, ', ') WITHIN GROUP (ORDER BY enhancement_code) AS cobrand,
    COUNT(*) AS num_tarjetas_cobrand
FROM (
    SELECT DISTINCT membership_number, enhancement_code
    FROM ldz_cust_eng.ldz_dm_status_enhancements
    WHERE cobrand_status = 'V'
      AND enhancement_code IN ('SEIFNT','SEPLAT','SECLAS',
                               'AMXPLT','AMXGRN','AMXGLD',
                               'SFIASC','SFIASA','SFIELE','SFIELA',
                               'SFIHRZ','SFIHRA','SFIDBT')
)
GROUP BY membership_number;


-- ============ 04. ACUMULACIONES (ACC) ============
DROP TABLE IF EXISTS acc;
CREATE TEMP TABLE acc AS
SELECT
    membership_number,
    MAX(activity_date) AS fecha_ultima_acc,
    MAX(CASE WHEN partner_code <> 'MTP' THEN activity_date END) AS fecha_ultima_acc_no_mtp,
    SUM(CASE WHEN reward_kms > 0 THEN reward_kms ELSE 0 END) AS pts_acc,
    SUM(CASE WHEN reward_kms > 0 THEN 1 ELSE 0 END) AS txs_acc,
    SUM(CASE WHEN reward_kms > 0 AND partner_code <> 'MTP' THEN 1 ELSE 0 END) AS txs_acc_no_mtp,
    SUM(CASE WHEN reward_kms > 0 AND qrs_code = '' AND fuente = 'AIR' THEN reward_kms ELSE 0 END) AS acc_aereo,
    SUM(CASE WHEN reward_kms > 0 AND qrs_code = '' AND fuente = 'AIR' THEN 1 ELSE 0 END) AS txs_aereo,
    SUM(CASE WHEN partner_code = 'MTP' THEN reward_kms ELSE 0 END) AS acc_mtp,
    SUM(CASE WHEN activity_number IN ('0042','0060','009H','00B5','0UPP') THEN reward_kms ELSE 0 END) AS pts_anc,
    MAX(CASE WHEN reward_kms > 0 AND qrs_code = '' AND fuente = 'AIR' THEN activity_date END) AS fecha_ultima_aereo
FROM (
    SELECT membership_number, activity_date, reward_kms, qrs_code,
           partner_code, activity_number, 'AIR' AS fuente
    FROM air_act
    UNION ALL
    SELECT membership_number, activity_date, reward_kms, ''::VARCHAR AS qrs_code,
           partner_code, activity_number, 'NAIR' AS fuente
    FROM nair_act
)
GROUP BY membership_number;


-- ============ 05. REDENCIONES (RDD) ============
DROP TABLE IF EXISTS rdd;
CREATE TEMP TABLE rdd AS
SELECT
    membership_number,
    MAX(activity_date) AS fecha_ultima_rdd,
    SUM(CASE WHEN unit_kms < 0 AND qrs_code = '' THEN unit_kms ELSE 0 END) AS pts_rdd,
    SUM(CASE WHEN unit_kms < 0 AND qrs_code = '' THEN 1 ELSE 0 END) AS txs_rdd,
    SUM(CASE WHEN qrs_code = '' AND activity_number LIKE 'Z%Z%' THEN unit_kms ELSE 0 END) AS rwd_aereo,
    SUM(CASE WHEN qrs_code = '' AND activity_number LIKE 'Z%Z%' THEN 1 ELSE 0 END) AS txs_aereo_rdd
FROM rewards_txs
GROUP BY membership_number;


-- ============ 06. SEGMENTOS Y TOP 5 RUTAS ============
DROP TABLE IF EXISTS rutas_rank;
CREATE TEMP TABLE rutas_rank AS
SELECT
    membership_number,
    city_pair_location,
    COUNT(*) AS veces,
    ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY COUNT(*) DESC) AS rank
FROM air_act
WHERE qrs_code = '' AND reward_kms > 0
GROUP BY membership_number, city_pair_location;

DROP TABLE IF EXISTS vuelos_resumen;
CREATE TEMP TABLE vuelos_resumen AS
SELECT
    aa.membership_number,
    COUNT(*) AS total_segmentos,
    SUM(CASE WHEN aa.flying_type = 'DOMESTIC' THEN 1 ELSE 0 END) AS seg_nacional,
    SUM(CASE WHEN aa.flying_type <> 'DOMESTIC' THEN 1 ELSE 0 END) AS seg_internacional,
    SUM(CASE WHEN aa.flying_type = 'DOMESTIC' THEN aa.reward_kms ELSE 0 END) AS pts_nacional,
    SUM(CASE WHEN aa.flying_type <> 'DOMESTIC' THEN aa.reward_kms ELSE 0 END) AS pts_internacional,
    rc.top5_rutas
FROM air_act aa
LEFT JOIN (
    SELECT membership_number,
           LISTAGG(TRIM(city_pair_location), ' | ') WITHIN GROUP (ORDER BY rank) AS top5_rutas
    FROM rutas_rank
    WHERE rank <= 5
    GROUP BY membership_number
) rc ON aa.membership_number = rc.membership_number
WHERE aa.qrs_code = '' AND aa.reward_kms > 0
GROUP BY aa.membership_number, rc.top5_rutas;


-- ============ 07. FECHAS MULTIPLICA ============
DROP TABLE IF EXISTS mtp_fechas;
CREATE TEMP TABLE mtp_fechas AS
SELECT
    membership_number,
    fecha_inscripcion_multiplica,
    fecha_ultima_modificacion,
    tiene_v,
    COALESCE(diff_v, diff_c) AS differentiator,
    CASE WHEN tiene_v = 'V' THEN NULL ELSE ultima_modify END AS fecha_cancelacion,
    CASE
        WHEN tiene_v = 'V' THEN DATEDIFF(MONTH, fecha_inscripcion_multiplica, CURRENT_DATE)
        ELSE DATEDIFF(MONTH, fecha_inscripcion_multiplica, ultima_modify)
    END AS meses_multiplica
FROM (
    SELECT
        a.membership_number,
        MIN(a.cobrand_enrollment_date) AS fecha_inscripcion_multiplica,
        MAX(a.cobrand_enrollment_date) AS fecha_ultima_modificacion,
        MAX(CASE WHEN a.cobrand_status = 'V' THEN 'V' ELSE 'C' END) AS tiene_v,
        MAX(a.last_modify_date) AS ultima_modify,
        MAX(CASE WHEN a.cobrand_status = 'V' THEN a.differentiator_mtp END) AS diff_v_raw,
        MAX(CASE WHEN a.cobrand_status = 'C' THEN a.differentiator_mtp END) AS diff_c_raw
    FROM multiplica a
    GROUP BY a.membership_number
) base
LEFT JOIN (
    SELECT membership_number, differentiator_mtp AS diff_v
    FROM (
        SELECT membership_number, differentiator_mtp,
               ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY cobrand_enrollment_date DESC) AS rn
        FROM multiplica WHERE cobrand_status = 'V'
    ) WHERE rn = 1
) v ON base.membership_number = v.membership_number
LEFT JOIN (
    SELECT membership_number, differentiator_mtp AS diff_c
    FROM (
        SELECT membership_number, differentiator_mtp,
               ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY cobrand_enrollment_date DESC) AS rn
        FROM multiplica WHERE cobrand_status = 'C'
    ) WHERE rn = 1
) c ON base.membership_number = c.membership_number;


-- ============ 08. REVENUE ============
DROP TABLE IF EXISTS vuelos_rev;
CREATE TEMP TABLE vuelos_rev AS
SELECT
    membership_number,
    SUBSTRING(city_pair_location, 1, 3) AS origen_vuelo,
    SUBSTRING(city_pair_location, 4, 3) AS destino_vuelo,
    TRIM(ticket_number) AS ticket_number,
    SUBSTRING(TRIM(ticket_number), 1, 3) AS cia,
    SUBSTRING(TRIM(ticket_number), 4, 10) AS formaserie,
    CASE WHEN REGEXP_COUNT(marketing_flight_no, '^[0-9]+$') > 0
         THEN CAST(marketing_flight_no AS INTEGER) END AS mkt_no,
    CASE WHEN REGEXP_COUNT(operating_flight_no, '^[0-9]+$') > 0
         THEN CAST(operating_flight_no AS INTEGER) END AS flt_no,
    city_pair_location,
    activity_date,
    reward_kms
FROM air_act
WHERE qrs_code = ''
  AND TRIM(ticket_number) NOT IN ('', '0000000000000', '0')
  AND reward_kms > 0;

DROP TABLE IF EXISTS revenue;
CREATE TEMP TABLE revenue AS
SELECT
    b.membership_number,
    SUM(a.valcpn_rvn) AS gasto_revenue_acc_aereo
FROM stg_praxis.bi_int_rec30 a
INNER JOIN vuelos_rev b
    ON a.cia = b.cia
    AND a.formaserie = b.formaserie
    AND (a.oper_flt_no = b.flt_no OR a.mktg_flt_no = b.mkt_no)
    AND a.cdepart = b.origen_vuelo
    AND a.carriva = b.destino_vuelo
WHERE a.tdoc = 'FLT'
  AND a.typeuse = 'T'
GROUP BY b.membership_number;


-- ============ 08b. VUELOS DURANTE MULTIPLICA ============
DROP TABLE IF EXISTS vuelos_mtp;
CREATE TEMP TABLE vuelos_mtp AS
SELECT
    mf.membership_number,
    -- Vuelos ACC (air_act) durante periodo MTP
    COUNT(aa.membership_number) AS vuelos_mtp,
    MAX(aa.activity_date) AS fecha_ultimo_vuelo_mtp,
    SUM(COALESCE(aa.reward_kms, 0)) AS acc_vuelos_mtp
FROM mtp_fechas mf
LEFT JOIN air_act aa
    ON mf.membership_number = aa.membership_number
    AND aa.qrs_code = ''
    AND aa.reward_kms > 0
    AND aa.activity_date >= mf.fecha_inscripcion_multiplica
    AND aa.activity_date <= CASE
        WHEN mf.tiene_v = 'V' THEN CURRENT_DATE
        ELSE mf.fecha_cancelacion
    END
GROUP BY mf.membership_number;

-- Vuelos RDD (rewards_txs) durante periodo MTP
DROP TABLE IF EXISTS vuelos_rdd_mtp;
CREATE TEMP TABLE vuelos_rdd_mtp AS
SELECT
    mf.membership_number,
    SUM(CASE WHEN rt.qrs_code IS NULL AND rt.activity_number LIKE 'Z%Z%' THEN rt.unit_kms ELSE 0 END) AS rdd_vuelos_mtp,
    COUNT(CASE WHEN rt.qrs_code IS NULL AND rt.activity_number LIKE 'Z%Z%' THEN 1 END) AS txs_rdd_vuelos_mtp,
    MAX(CASE WHEN rt.qrs_code IS NULL AND rt.activity_number LIKE 'Z%Z%' THEN rt.activity_date END) AS fecha_ultima_rdd_mtp
FROM mtp_fechas mf
LEFT JOIN rewards_txs rt
    ON mf.membership_number = rt.membership_number
    AND rt.activity_date >= mf.fecha_inscripcion_multiplica
    AND rt.activity_date <= CASE
        WHEN mf.tiene_v = 'V' THEN CURRENT_DATE
        ELSE mf.fecha_cancelacion
    END
GROUP BY mf.membership_number;


-- ============ 09. BASE CONSOLIDADA ============
DROP TABLE IF EXISTS tabla1;
CREATE TEMP TABLE tabla1 AS
SELECT
    mt.membership_number,
    gol.join_date,
    mt.tiene_v,
    mt.differentiator,
    mt.fecha_inscripcion_multiplica,
    mt.fecha_ultima_modificacion,
    mt.fecha_cancelacion,
    mt.meses_multiplica,
    c.tier,
    co.num_tarjetas_cobrand,
    co.cobrand,
    gol.age,
    CASE
        WHEN gol.age IS NULL THEN 'Sin clasificar'
        WHEN gol.age <= 20 THEN '0-20'
        WHEN gol.age <= 25 THEN '21-25'
        WHEN gol.age <= 30 THEN '26-30'
        WHEN gol.age <= 35 THEN '31-35'
        WHEN gol.age <= 40 THEN '36-40'
        WHEN gol.age <= 45 THEN '41-45'
        WHEN gol.age <= 50 THEN '46-50'
        WHEN gol.age <= 55 THEN '51-55'
        WHEN gol.age <= 60 THEN '56-60'
        WHEN gol.age > 60 THEN '60+'
        ELSE 'Sin clasificar'
    END AS txt_seg_rangos_edad,
    gol.gender,
    gol.state_name,
    gol.balance,
    re.gasto_revenue_acc_aereo,
    a.acc_mtp,
    a.pts_acc,
    a.acc_aereo,
    a.pts_anc,
    a.fecha_ultima_acc_no_mtp,
    a.txs_acc_no_mtp,
    a.fecha_ultima_aereo,
    r.txs_rdd,
    r.pts_rdd,
    r.rwd_aereo,
    a.txs_aereo,
    seg.total_segmentos,
    seg.seg_nacional,
    seg.seg_internacional,
    seg.pts_nacional,
    seg.pts_internacional,
    seg.top5_rutas,
    vm.vuelos_mtp,
    vm.fecha_ultimo_vuelo_mtp,
    vm.acc_vuelos_mtp,
    vrm.rdd_vuelos_mtp,
    vrm.txs_rdd_vuelos_mtp,
    vrm.fecha_ultima_rdd_mtp
FROM ldz_cust_eng.ldz_dm_golden_record gol
INNER JOIN mtp_fechas mt
    ON gol.membership_number = mt.membership_number
    AND gol.status_cris = 'ACT'
LEFT JOIN card c
    ON mt.membership_number = c.membership_number
LEFT JOIN cobrand co
    ON mt.membership_number = co.membership_number
LEFT JOIN revenue re
    ON mt.membership_number = re.membership_number
LEFT JOIN acc a
    ON mt.membership_number = a.membership_number
LEFT JOIN rdd r
    ON mt.membership_number = r.membership_number
LEFT JOIN vuelos_resumen seg
    ON mt.membership_number = seg.membership_number
LEFT JOIN vuelos_mtp vm
    ON mt.membership_number = vm.membership_number
LEFT JOIN vuelos_rdd_mtp vrm
    ON mt.membership_number = vrm.membership_number;


-- ============ 10. PERFIL SOCIO ACTIVO ============
SELECT
    UPPER(TRIM(adq.first_name) || ' ' || TRIM(adq.lastname) || ' ' || TRIM(adq.initials)) AS nombre_completo,
    UPPER(adq.email) AS correo,
    adq.person_id,
    b.differentiator,
    b.fecha_inscripcion_multiplica AS fec_ins_mtp,
    b.fecha_ultima_aereo,
    b.tier
FROM ldz_cust_eng.ldz_adq_names_ls adq
INNER JOIN tabla1 b
    ON adq.membership_number = b.membership_number
WHERE b.tiene_v = 'V';


-- ============ 10b. PERFIL SOCIO CANCELADO (últimos 6 meses) ============
SELECT
    UPPER(TRIM(adq.first_name) || ' ' || TRIM(adq.lastname) || ' ' || TRIM(adq.initials)) AS nombre_completo,
    UPPER(adq.email) AS correo,
    adq.person_id,
    b.differentiator,
    b.fecha_inscripcion_multiplica AS fec_ins_mtp,
    b.fecha_ultima_aereo,
    b.tier
FROM ldz_cust_eng.ldz_adq_names_ls adq
INNER JOIN tabla1 b
    ON adq.membership_number = b.membership_number
WHERE b.tiene_v <> 'V'
  AND b.fecha_cancelacion >= ADD_MONTHS(CURRENT_DATE, -6);
