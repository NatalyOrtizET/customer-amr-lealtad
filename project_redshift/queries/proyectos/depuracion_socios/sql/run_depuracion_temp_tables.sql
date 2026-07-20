-- ==========================================================================
-- DEPURACIÓN DE SOCIOS - Pipeline con Tablas Temporales
-- Ejecuta secuencialmente creando tablas temporales para optimizar
-- el procesamiento de 3M+ registros.
--
-- Orden de ejecución:
--   STEP 01: tmp_mtp
--   STEP 02: tmp_cobrand
--   STEP 03: tmp_rep_legal
--   STEP 04: tmp_pool_family
--   STEP 05: tmp_desafios
--   STEP 06: tmp_24meses
--   STEP 07: tmp_cts_test_prod
--   STEP 08: tmp_pts_tier
--   STEP 09: tmp_card_history
--   STEP 10: tmp_socios_filtro
--   STEP 11: tmp_ultima_acc
--   STEP 12: tmp_ultima_rwd
--   STEP 13: tmp_tier_3anios
--   STEP 14: tmp_futuros_vuelos
--   STEP 15: tmp_socios_banderas (incluye flag_vuelo_fut = 14_union_bandera_ff)
--   STEP 16: resultado final (histograma)
-- ==========================================================================
-- ===== STEP 01: MTP =====
DROP TABLE IF EXISTS #tmp_mtp;
CREATE TEMP TABLE #tmp_mtp AS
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
-- ===== STEP 02: COBRAND =====
DROP TABLE IF EXISTS #tmp_cobrand;
CREATE TEMP TABLE #tmp_cobrand AS
SELECT DISTINCT membership_number
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE cobrand_status = 'V'
    AND enhancement_code IN (
        'SEIFNT',
        'SEPLAT',
        'SECLAS',
        'AMXPLT',
        'AMXGRN',
        'AMXGLD',
        'SFIASC',
        'SFIASA',
        'SFIELE',
        'SFIELA',
        'SFIHRZ',
        'SFIHRA',
        'SFIDBT'
    );
-- ===== STEP 03: REP LEGAL =====
DROP TABLE IF EXISTS #tmp_rep_legal;
CREATE TEMP TABLE #tmp_rep_legal AS
SELECT DISTINCT mem_number_individual AS membership_number
FROM ldz_cust_eng.ldz_dm_golden_record_corp
WHERE mem_number_individual IS NOT NULL
    AND mem_number_individual <> ''
    AND estatus_cris = 'ACT'
    AND ind_test7 = 0
    AND ind_test = 0;
-- ===== STEP 04: POOL FAMILY =====
DROP TABLE IF EXISTS #tmp_pool_family;
CREATE TEMP TABLE #tmp_pool_family AS
SELECT DISTINCT active_card_no AS membership_number
FROM ldz_cust_eng.ldz_programme_memberships
WHERE fam_family_id IS NOT NULL;
-- ===== STEP 05: DESAFIOS =====
DROP TABLE IF EXISTS #tmp_desafios;
CREATE TEMP TABLE #tmp_desafios AS
SELECT DISTINCT membership_number
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE enhancement_code = 'DESAF'
    AND cobrand_status = 'V';
-- ===== STEP 06: 24 MESES =====
DROP TABLE IF EXISTS #tmp_24meses;
CREATE TEMP TABLE #tmp_24meses AS
SELECT membership_number
FROM ldz_cust_eng.ldz_dm_golden_record
WHERE join_date >= DATEADD(month, -24, CURRENT_DATE);
-- ===== STEP 07: CUENTAS TEST PRODUCTIVAS =====
DROP TABLE IF EXISTS #tmp_cts_test_prod;
CREATE TEMP TABLE #tmp_cts_test_prod AS
SELECT membership_number
FROM (
        VALUES ('99400001600'),
            ('99000001000'),
            ('99000002800'),
            ('99000005100'),
            ('99000004400'),
            ('99000003600'),
            ('97001154000'),
            ('99400028900'),
            ('97001151600'),
            ('97001155700'),
            ('97001158100'),
            ('97001157300'),
            ('97001156500'),
            ('99300024900'),
            ('98999997400'),
            ('98999993300'),
            ('98999994100'),
            ('98999995800'),
            ('98999998200'),
            ('98999999000'),
            ('99000017600'),
            ('99400019800'),
            ('99400015600'),
            ('99400016400'),
            ('99400021400'),
            ('99400022200'),
            ('99400023000'),
            ('99400024800'),
            ('99400026300'),
            ('99000006900'),
            ('99000007700'),
            ('99000008500'),
            ('99000009300'),
            ('99000016800'),
            ('99000012700'),
            ('99000013500'),
            ('99000014300'),
            ('99000015000'),
            ('99000011900'),
            ('99400011500'),
            ('99400012300'),
            ('81577464100'),
            ('99400027100'),
            ('99400014900'),
            ('99000018400'),
            ('99000019200'),
            ('99400054500'),
            ('99400056000'),
            ('99400061000'),
            ('99400063600'),
            ('99400064400'),
            ('99000060600'),
            ('99400070100'),
            ('99000480600'),
            ('99000500100'),
            ('99000902900'),
            ('97000149100'),
            ('99400060200'),
            ('99400068500'),
            ('99400069300'),
            ('99400071900'),
            ('99400057800'),
            ('99400072700'),
            ('99000490500'),
            ('99000050700'),
            ('97000148300'),
            ('99400051100'),
            ('99000520900'),
            ('99000040800'),
            ('99400052900'),
            ('99000460800'),
            ('99000510000'),
            ('99000010100'),
            ('99000090300'),
            ('99000100000'),
            ('99000030900'),
            ('99400062800'),
            ('99400066900'),
            ('99400073500'),
            ('99000450900'),
            ('99000020000'),
            ('99000080400'),
            ('99000901100'),
            ('99400058600'),
            ('97001152400'),
            ('97001153200'),
            ('97001145900'),
            ('97001146700'),
            ('97001159900'),
            ('98999992500'),
            ('99000447500'),
            ('99300011600'),
            ('99400017200'),
            ('99400018000'),
            ('99400020600'),
            ('99400025500'),
            ('99400044600'),
            ('99400050300'),
            ('99400053700'),
            ('99400059400'),
            ('99400065100'),
            ('99300020700'),
            ('99300013200'),
            ('99300022300'),
            ('99300023100'),
            ('99400067700'),
            ('99300012400'),
            ('99300015700'),
            ('99300014000'),
            ('99300016500'),
            ('99300017300'),
            ('99300018100'),
            ('99300021500'),
            ('99300019900'),
            ('80784033500'),
            ('80536002100'),
            ('80681725000'),
            ('81100824200'),
            ('97000138400'),
            ('97000139200'),
            ('97000145900'),
            ('97000146700'),
            ('34547657600'),
            ('24400026100'),
            ('24400030300'),
            ('97000140000')
    ) AS t(membership_number);
-- ===== STEP 08: PTS TIER =====
DROP TABLE IF EXISTS #tmp_pts_tier;
CREATE TEMP TABLE #tmp_pts_tier AS
SELECT membership_number,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2023 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2023,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2024 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2024,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2025 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2025,
    SUM(
        CASE
            WHEN EXTRACT(
                YEAR
                FROM transaction_date
            ) = 2026 THEN tier_kms
            ELSE 0
        END
    ) AS tier_2026
FROM (
        SELECT membership_number,
            tier_kms,
            transaction_date
        FROM ldz_cust_eng.ldz_air_activities_view_dyn
        WHERE program_ind = 'PMS'
            AND activity_date >= '2012-01-01'
        UNION ALL
        SELECT membership_number,
            tier_kms,
            transaction_date
        FROM ldz_cust_eng.ldz_nonair_activities_view_dyn
        WHERE program_ind = 'PMS'
            AND activity_date >= '2012-01-01'
    ) combined
WHERE EXTRACT(
        YEAR
        FROM transaction_date
    ) >= 2023
GROUP BY membership_number;
-- ===== STEP 09: CARD HISTORY =====
DROP TABLE IF EXISTS #tmp_card_history;
CREATE TEMP TABLE #tmp_card_history AS
SELECT membership_number,
    tier_code,
    CASE
        WHEN tier_code = 'CPTPLUS' THEN 'CABALLERO AGUILA'
        WHEN tier_code = 'CPTITAN' THEN 'TITANIUM'
        WHEN tier_code IN ('CPPLAT', 'CPP06', 'CPP12') THEN 'PLATINUM'
        WHEN tier_code IN ('CPGOLD', 'CPG06', 'CPG12', 'CPGOLDC') THEN 'GOLD'
        WHEN tier_code = 'CPSILVER' THEN 'SILVER'
        WHEN tier_code IN (
            'CPCLASS',
            'COMCLASS',
            'CPSTAFF',
            'SKPCLASS',
            'UNICLASS',
            ''
        ) THEN 'CLASSIC'
        ELSE tier_code
    END AS tier
FROM (
        SELECT *,
            ROW_NUMBER() OVER (
                PARTITION BY membership_number
                ORDER BY seq_no DESC
            ) AS rn
        FROM ldz_cust_eng.ldz_dm_card_history
    ) sub
WHERE sub.rn = 1;
-- ===== STEP 10: SOCIOS FILTRO =====
DROP TABLE IF EXISTS #tmp_socios_filtro;
CREATE TEMP TABLE #tmp_socios_filtro AS
SELECT t1.membership_number,
    t1.dob::DATE AS dob,
    EXTRACT(
        YEAR
        FROM t1.dob
    ) AS year_dob,
    t1.first_name,
    t1.lastname,
    t1.initials,
    t1.gender,
    t1.country_code,
    t1.email,
    t1.join_date_ AS join_date,
    t1.media_code,
    t1.statement_balance,
    t1.tier_code,
    c.tier,
    ta.tier_2023,
    ta.tier_2024,
    ta.tier_2025,
    ta.tier_2026
FROM ldz_cust_eng.ldz_adq_names_ls t1
    LEFT JOIN #tmp_pts_tier ta ON t1.membership_number = ta.membership_number
    LEFT JOIN #tmp_card_history c ON t1.membership_number = c.membership_number
WHERE t1.membership_number NOT IN (
        SELECT membership_number
        FROM #tmp_mtp)
            AND t1.membership_number NOT IN (
                SELECT membership_number
                FROM #tmp_cobrand)
                    AND t1.membership_number NOT IN (
                        SELECT membership_number
                        FROM #tmp_rep_legal)
                            AND t1.membership_number NOT IN (
                                SELECT membership_number
                                FROM #tmp_pool_family)
                                    AND t1.membership_number NOT IN (
                                        SELECT membership_number
                                        FROM #tmp_cts_test_prod)
                                            AND t1.membership_number NOT IN (
                                                SELECT membership_number
                                                FROM #tmp_desafios)
                                                    AND t1.membership_number NOT IN (
                                                        SELECT membership_number
                                                        FROM #tmp_24meses)
                                                            AND c.tier = 'CLASSIC'
                                                        ORDER BY t1.membership_number,
                                                            t1.join_date_;
-- ===== STEP 11: ULTIMA ACUMULACION =====
DROP TABLE IF EXISTS #tmp_ultima_acc;
CREATE TEMP TABLE #tmp_ultima_acc AS
SELECT membership_number,
    MAX(activity_date) AS fecha_ultima_acc
FROM (
        SELECT membership_number,
            activity_date
        FROM ldz_cust_eng.ldz_air_activities_view_dyn
        WHERE reward_kms > 0
            AND program_ind = 'PMS'
        UNION ALL
        SELECT membership_number,
            activity_date
        FROM ldz_cust_eng.ldz_nonair_activities_view_dyn
        WHERE reward_kms > 0
            AND program_ind = 'PMS'
    ) acc
GROUP BY membership_number;
-- ===== STEP 12: ULTIMA REDENCION =====
DROP TABLE IF EXISTS #tmp_ultima_rwd;
CREATE TEMP TABLE #tmp_ultima_rwd AS
SELECT membership_number,
    MAX(transaction_date) AS fecha_ultima_rwd
FROM ldz_cust_eng.ldz_rewards_txs_view_dyn
WHERE unit_kms < 0
    AND program_ind = 'PMS'
GROUP BY membership_number;
-- ===== STEP 13: TIER 3 AÑOS =====
DROP TABLE IF EXISTS #tmp_tier_3anios;
CREATE TEMP TABLE #tmp_tier_3anios AS
SELECT membership_number,
    SUM(tier_kms) AS tier_kms_3a
FROM (
        SELECT membership_number,
            tier_kms
        FROM ldz_cust_eng.ldz_air_activities_view_dyn
        WHERE tier_kms > 0
            AND transaction_date >= DATEADD(year, -3, CURRENT_DATE)
            AND program_ind = 'PMS'
        UNION ALL
        SELECT membership_number,
            tier_kms
        FROM ldz_cust_eng.ldz_nonair_activities_view_dyn
        WHERE tier_kms > 0
            AND transaction_date >= DATEADD(year, -3, CURRENT_DATE)
            AND program_ind = 'PMS'
    ) t
GROUP BY membership_number;
-- ===== STEP 14: FUTUROS VUELOS =====
DROP TABLE IF EXISTS #tmp_futuros_vuelos;
CREATE TEMP TABLE #tmp_futuros_vuelos AS
WITH coupon AS (
    SELECT pnrlocatorid,
        pnrcreatedate::DATE AS pnrcreatedate,
        primarydocnbr,
        servicestartdate::DATE AS servicestartdate,
        frequenttravelernbr,
        vendorcode
    FROM ldz_cust_eng.sabre_tkt_coupon_cleaning
    WHERE servicestartdate > CURRENT_DATE
        AND servicestartdate <= DATEADD(month, 11, CURRENT_DATE)
),
ticket AS (
    SELECT dt_pnrcreatedate,
        txt_pnrlocatorid,
        txt_primarydocnbr,
        txt_pnrkey_id
    FROM mdz_cust_eng.mdz_masters_ressuptktpax_tr
    WHERE txt_doctypecode = 'TKT'
        AND txt_docstatuscode IN ('A', 'E')
),
uniid AS (
    SELECT txt_pnrlocatorid,
        txt_pnrkey_id,
        dt_pnrcreatedate,
        num_uniid
    FROM mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr
),
uni_tick AS (
    SELECT c.pnrlocatorid,
        c.pnrcreatedate,
        c.primarydocnbr,
        c.servicestartdate,
        c.frequenttravelernbr,
        c.vendorcode,
        u.num_uniid
    FROM coupon c
        INNER JOIN ticket t ON c.pnrlocatorid = t.txt_pnrlocatorid
        AND c.pnrcreatedate = t.dt_pnrcreatedate
        AND c.primarydocnbr = t.txt_primarydocnbr
        INNER JOIN uniid u ON t.txt_pnrkey_id = u.txt_pnrkey_id
),
socios_ftn AS (
    SELECT DISTINCT c360.txt_ftn1 AS membership_number
    FROM uni_tick ut
        INNER JOIN mdz_cust_eng.mdz_cdb_customer360_tr_full c360 ON ut.num_uniid = c360.num_uniid_id
    WHERE c360.txt_ftn1 IS NOT NULL
),
socios_ftn2 AS (
    SELECT DISTINCT LPAD(frequenttravelernbr::VARCHAR, 11, '0') AS membership_number
    FROM uni_tick
    WHERE frequenttravelernbr IS NOT NULL
        AND vendorcode = 'AM'
)
SELECT DISTINCT membership_number
FROM (
        SELECT membership_number
        FROM socios_ftn
        UNION
        SELECT membership_number
        FROM socios_ftn2
    ) all_flights;
-- ===== STEP 15: SOCIOS BANDERAS + VUELOS FUTUROS (union_bandera_ff) =====
DROP TABLE IF EXISTS #tmp_depuracion_final;
CREATE TEMP TABLE #tmp_depuracion_final AS
SELECT t1.membership_number,
    t1.join_date_ AS join_date,
    t1.statement_balance,
    CASE
        WHEN sf.membership_number IS NOT NULL THEN 'Cuentas_filtro'
        ELSE 'Cuentas_sin_filtro'
    END AS flag,
    gr.balance,
    gr.status_cris,
    gr.email,
    acc.fecha_ultima_acc,
    rwd.fecha_ultima_rwd,
    CASE
        WHEN acc.fecha_ultima_acc IS NOT NULL
        AND rwd.fecha_ultima_rwd IS NOT NULL THEN GREATEST(acc.fecha_ultima_acc, rwd.fecha_ultima_rwd)
        ELSE NULL
    END AS fecha_ultima_actividad,
    CASE
        WHEN acc.fecha_ultima_acc IS NOT NULL
        AND rwd.fecha_ultima_rwd IS NOT NULL THEN DATEDIFF(
            day,
            GREATEST(acc.fecha_ultima_acc, rwd.fecha_ultima_rwd),
            CURRENT_DATE
        )
        ELSE NULL
    END AS dias_inactividad,
    COALESCE(t3.tier_kms_3a, 0) AS tier_kms_3a,
    -- BANDERA 1: Dormido
    CASE
        WHEN gr.balance = 0
        AND acc.fecha_ultima_acc IS NULL
        AND rwd.fecha_ultima_rwd IS NULL THEN 1
        WHEN gr.balance <> 0
        OR acc.fecha_ultima_acc IS NOT NULL
        OR rwd.fecha_ultima_rwd IS NOT NULL THEN 0
        ELSE NULL
    END AS flag_dormido,
    -- FLAG COMUNICABLE
    CASE
        WHEN gr.ind_activo_cris = 1
        AND gr.ind_socio_prueba = 0
        AND gr.ind_staff = 0
        AND gr.ind_unsuscribe = 0
        AND gr.ind_arco = 0
        AND gr.ind_email_valido = 1
        AND gr.ind_no_comunicacion = 0 THEN 1
        ELSE 0
    END AS flag_comun,
    -- BANDERA 2: Sin tier últimos 3 años
    CASE
        WHEN t3.membership_number IS NOT NULL THEN 0
        ELSE 1
    END AS flag_sin_tier,
    -- BANDERA 3: Solo acumulación
    CASE
        WHEN gr.balance = 1
        AND acc.fecha_ultima_acc IS NOT NULL
        AND rwd.fecha_ultima_rwd IS NULL THEN 1
        ELSE 0
    END AS flag_solo_acum,
    -- BANDERA 4: Actividad últimos 12 meses
    CASE
        WHEN (
            acc.fecha_ultima_acc >= DATEADD(month, -12, CURRENT_DATE)
            OR rwd.fecha_ultima_rwd >= DATEADD(month, -12, CURRENT_DATE)
        ) THEN 1
        ELSE 0
    END AS flag_sin_filtros,
    -- BANDERA 5: Excluido 24m
    CASE
        WHEN e24.membership_number IS NOT NULL THEN 1
        ELSE 0
    END AS flag_excluido_24m,
    -- BANDERA 6: Balance bajo (<3000)
    CASE
        WHEN gr.balance >= 3000 THEN 0
        ELSE 1
    END AS flag_balance_bajo,
    -- BANDERA 7: Vuelo futuro (union con 13_futuros_vuelos)
    CASE
        WHEN ff.membership_number IS NOT NULL THEN 1
        ELSE 0
    END AS flag_vuelo_fut
FROM ldz_cust_eng.ldz_adq_names_ls t1
    LEFT JOIN #tmp_socios_filtro sf ON t1.membership_number = sf.membership_number
    LEFT JOIN ldz_cust_eng.ldz_dm_golden_record gr ON t1.membership_number = gr.membership_number
    LEFT JOIN #tmp_ultima_acc acc ON t1.membership_number = acc.membership_number
    LEFT JOIN #tmp_ultima_rwd rwd ON t1.membership_number = rwd.membership_number
    LEFT JOIN #tmp_tier_3anios t3 ON t1.membership_number = t3.membership_number
    LEFT JOIN #tmp_24meses e24 ON t1.membership_number = e24.membership_number
    LEFT JOIN #tmp_futuros_vuelos ff ON t1.membership_number = ff.membership_number
ORDER BY t1.membership_number;