-- ==========================================================================
-- 10 - Socios Filtro: Cruce principal excluyendo socios de alto valor
-- Fuente original: 10_SOCIOS_FILTRO.SAS
-- Depende de: 01_mtp, 02_cobrand, 03_rep_legal, 04_pool_family,
--             05_desafios, 06_24meses, 07_impo_cts_prod, 08_pts_tier, 09_card_history
-- ==========================================================================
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
    CASE
        WHEN t1.tier_code = 'CPTPLUS' THEN 'CABALLERO AGUILA'
        WHEN t1.tier_code = 'CPTITAN' THEN 'TITANIUM'
        WHEN t1.tier_code IN ('CPPLAT', 'CPP06', 'CPP12') THEN 'PLATINUM'
        WHEN t1.tier_code IN ('CPGOLD', 'CPG06', 'CPG12', 'CPGOLDC') THEN 'GOLD'
        WHEN t1.tier_code = 'CPSILVER' THEN 'SILVER'
        WHEN t1.tier_code IN (
            'CPCLASS',
            'COMCLASS',
            'CPSTAFF',
            'SKPCLASS',
            'UNICLASS',
            ''
        ) THEN 'CLASSIC'
        ELSE t1.tier_code
    END AS tier
FROM ldz_cust_eng.ldz_adq_names_ls t1
WHERE t1.membership_number NOT IN (
        SELECT membership_number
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
            )
    )
    AND t1.membership_number NOT IN (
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
            )
    )
    AND t1.membership_number NOT IN (
        SELECT DISTINCT mem_number_individual
        FROM ldz_cust_eng.ldz_dm_golden_record_corp
        WHERE mem_number_individual IS NOT NULL
            AND mem_number_individual <> ''
            AND estatus_cris = 'ACT'
            AND ind_test7 = 0
            AND ind_test = 0
    )
    AND t1.membership_number NOT IN (
        SELECT DISTINCT active_card_no
        FROM ldz_cust_eng.ldz_programme_memberships
        WHERE fam_family_id IS NOT NULL
    )
    AND t1.membership_number NOT IN (
        SELECT membership_number
        FROM ldz_cust_eng.ldz_dm_status_enhancements
        WHERE enhancement_code = 'DESAF'
            AND cobrand_status = 'V'
    )
    AND t1.membership_number NOT IN (
        SELECT membership_number
        FROM ldz_cust_eng.ldz_dm_golden_record
        WHERE join_date >= DATEADD(month, -24, CURRENT_DATE)
    )
    AND t1.tier_code IN (
        'CPCLASS',
        'COMCLASS',
        'CPSTAFF',
        'SKPCLASS',
        'UNICLASS',
        ''
    )
ORDER BY t1.membership_number,
    t1.join_date_;