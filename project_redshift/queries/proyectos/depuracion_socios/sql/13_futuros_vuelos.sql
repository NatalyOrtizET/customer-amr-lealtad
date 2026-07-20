-- ==========================================================================
-- 13 - Futuros Vuelos: Socios con vuelo futuro en próximos 11 meses
-- Fuente original: 13_FUTUROS_VUELOS.SAS
-- ==========================================================================
WITH coupon AS (
    SELECT pnrlocatorid,
        pnrcreatedate::DATE AS pnrcreatedate,
        primarydocnbr,
        servicestartcity,
        serviceendcity,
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
        txt_customerfullname,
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
        c.servicestartcity,
        c.serviceendcity,
        c.servicestartdate,
        c.frequenttravelernbr,
        c.vendorcode,
        t.txt_customerfullname,
        t.txt_pnrkey_id,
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