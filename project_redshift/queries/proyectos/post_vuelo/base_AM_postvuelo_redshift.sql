-- ============================================================================
-- PENETRACIÓN AMR - POST VUELO (1 DÍA)
-- Migración de base_AM_28.sas a Redshift
-- Objetivo: Identificar clientes que volaron ayer con AM y no son socios,
--           aplicar filtros de contactabilidad, calcular puntos y generar base.
-- ============================================================================

-- PASO 1: Boletos de Aeromexico del día anterior (no anulados, no cambios)
DROP TABLE IF EXISTS #base_tktdoc;
CREATE TEMP TABLE #base_tktdoc AS
SELECT
    key,
    pnrcreatedate,
    primarydocnbr,
    basefareamt,
    basefarecurrcode,
    doctypecode,
    docstatuscode,
    docissuedate,
    CASE
        WHEN docissueaaaiatanbr = '00000000' THEN NULL
        ELSE docissueaaaiatanbr
    END AS docissueaaaiatanbr,
    CASE
        WHEN oacstationnbr = '00000000' THEN NULL
        ELSE oacstationnbr
    END AS oacstationnbr,
    COALESCE(
        NULLIF(oacstationnbr, '00000000'),
        NULLIF(docissueaaaiatanbr, '00000000')
    ) AS iata
FROM c_p_tktdocument
WHERE vendorname = 'AEROMEXICO'
  AND docstatuscode <> 'V'
  AND AddlExchgTktData IS NULL
  AND pnrcreatedate >= DATEADD(day, -1, CURRENT_DATE)::TIMESTAMP;

-- PASO 2: Conversión de tarifa a USD
DROP TABLE IF EXISTS #basepayment;
CREATE TEMP TABLE #basepayment AS
SELECT
    a.*,
    b.pnrkey,
    b.pnrpassengerseqid,
    CASE UPPER(a.basefarecurrcode)
        WHEN 'AED' THEN a.basefareamt * 0.272
        WHEN 'ARS' THEN a.basefareamt * 0.0008
        WHEN 'AUD' THEN a.basefareamt * 0.6519
        WHEN 'BRL' THEN a.basefareamt * 0.1893
        WHEN 'CAD' THEN a.basefareamt * 0.7312
        WHEN 'CHF' THEN a.basefareamt * 1.2545
        WHEN 'CLP' THEN a.basefareamt * 0.001
        WHEN 'CNY' THEN a.basefareamt * 0.1394
        WHEN 'COP' THEN a.basefareamt * 0.00026
        WHEN 'CRC' THEN a.basefareamt * 0.0019
        WHEN 'CZK' THEN a.basefareamt * 0.041
        WHEN 'DKK' THEN a.basefareamt * 0.148
        WHEN 'DOP' THEN a.basefareamt * 0.0176
        WHEN 'EGP' THEN a.basefareamt * 0.032
        WHEN 'EUR' THEN a.basefareamt * 1.1706
        WHEN 'GBP' THEN a.basefareamt * 1.3496
        WHEN 'GTQ' THEN a.basefareamt * 0.13
        WHEN 'HKD' THEN a.basefareamt * 0.1274
        WHEN 'HNL' THEN a.basefareamt * 0.04
        WHEN 'HUF' THEN a.basefareamt * 0.0034
        WHEN 'IDR' THEN a.basefareamt * 0.00007
        WHEN 'JPY' THEN a.basefareamt * 0.006783
        WHEN 'KRW' THEN a.basefareamt * 0.00068
        WHEN 'MXN' THEN a.basefareamt * 0.05356
        WHEN 'MYR' THEN a.basefareamt * 0.22
        WHEN 'NIO' THEN a.basefareamt * 0.027
        WHEN 'NOK' THEN a.basefareamt * 0.094
        WHEN 'NZD' THEN a.basefareamt * 0.5955
        WHEN 'PEN' THEN a.basefareamt * 0.28
        WHEN 'PHP' THEN a.basefareamt * 0.01753
        WHEN 'PLN' THEN a.basefareamt * 0.22
        WHEN 'RSD' THEN a.basefareamt * 0.0092
        WHEN 'SAR' THEN a.basefareamt * 0.266
        WHEN 'SEK' THEN a.basefareamt * 0.086
        WHEN 'SGD' THEN a.basefareamt * 0.7806
        WHEN 'THB' THEN a.basefareamt * 0.027
        WHEN 'TRY' THEN a.basefareamt * 0.036
        WHEN 'TWD' THEN a.basefareamt * 0.032
        WHEN 'USD' THEN a.basefareamt
        WHEN 'UYU' THEN a.basefareamt * 0.025
        WHEN 'ZAR' THEN a.basefareamt * 0.0536
        ELSE 0
    END AS basefareamt_usd,
    a.key || COALESCE(a.iata, '') AS key_iata
FROM #base_tktdoc a
LEFT JOIN ressuptktpax b
    ON a.key = TO_CHAR(CAST(b.pnrcreatedate AS DATE), 'YYYYMMDD')
               || b.pnrlocatorid
               || b.primarydocnbr
WHERE b.pnrkey IS NOT NULL
  AND a.doctypecode = 'TKT';

-- Deduplicar por key_iata
DROP TABLE IF EXISTS #basepayment_dedup;
CREATE TEMP TABLE #basepayment_dedup AS
SELECT DISTINCT ON (key_iata) *
FROM #basepayment
ORDER BY key_iata;

-- Suma de tarifa por pnrkey
DROP TABLE IF EXISTS #basepayment_sum;
CREATE TEMP TABLE #basepayment_sum AS
SELECT
    pnrkey,
    SUM(basefareamt_usd) AS basefareamt_usd
FROM #basepayment_dedup
GROUP BY pnrkey;

-- PASO 3: Pasajeros que volaron AYER (post-vuelo 1 día)
DROP TABLE IF EXISTS #vuelos_ayer;
CREATE TEMP TABLE #vuelos_ayer AS
SELECT
    pnrkey,
    pnrlocatorid,
    paxpnrorigin,
    paxpnrdest,
    servicestartdate
FROM c_p_acspaxflight
WHERE pnrkey IS NOT NULL
  AND pnrkey <> ''
  AND OnBrdInd = 'Y'
  AND PaxOutbBookedClass <> 'V'
  AND CAST(servicestartdate AS DATE) = DATEADD(day, -1, CURRENT_DATE);

-- PASO 4: Cruce con UNIID
DROP TABLE IF EXISTS #vuelos_uniid;
CREATE TEMP TABLE #vuelos_uniid AS
SELECT
    t.pnrkey,
    t.pnrlocatorid,
    t.paxpnrorigin,
    t.paxpnrdest,
    t.servicestartdate,
    c.uniid
FROM #vuelos_ayer t
INNER JOIN C_UNIID_PNR c ON c.pnrkey = t.pnrkey
WHERE c.uniid IS NOT NULL;

-- PASO 5: Filtros de contactabilidad
-- 5a. Obtener emails de los uniids
DROP TABLE IF EXISTS #uniids_email;
CREATE TEMP TABLE #uniids_email AS
SELECT DISTINCT ON (r_email)
    uniid,
    dateofbirth,
    age,
    r_email
FROM customer360_daily
WHERE uniid IN (SELECT uniid FROM #vuelos_uniid)
  AND r_email IS NOT NULL
  AND r_email <> '';

-- 5b. Hard bounces
DROP TABLE IF EXISTS #bounces;
CREATE TEMP TABLE #bounces AS
SELECT DISTINCT b_emailaddress
FROM c_bounces
WHERE b_bouncecategory = 'Hard bounce';

-- 5c. Unsubscribes
DROP TABLE IF EXISTS #unsubs;
CREATE TEMP TABLE #unsubs AS
SELECT DISTINCT u_emailaddress FROM c_unsubs;

DROP TABLE IF EXISTS #unsubsdata;
CREATE TEMP TABLE #unsubsdata AS
SELECT DISTINCT ud_email FROM c_unsubsdata;

-- 5d. Marcar emails no válidos (bounce/unsub)
DROP TABLE IF EXISTS #email_validacion;
CREATE TEMP TABLE #email_validacion AS
SELECT
    a.*,
    CASE
        WHEN b.b_emailaddress IS NOT NULL THEN 'bcn'
        WHEN u.u_emailaddress IS NOT NULL THEN 'unsub'
        WHEN ud.ud_email IS NOT NULL THEN 'unsubdata'
        ELSE 'ok'
    END AS email_status
FROM #uniids_email a
LEFT JOIN #bounces b ON a.r_email = b.b_emailaddress
LEFT JOIN #unsubs u ON a.r_email = u.u_emailaddress
LEFT JOIN #unsubsdata ud ON a.r_email = ud.ud_email;

-- 5e. Blacklist ARCO + filtro edad
DROP TABLE IF EXISTS #contactabilidad;
CREATE TEMP TABLE #contactabilidad AS
SELECT
    a.*,
    CASE
        WHEN bl1.emailfreq IS NOT NULL THEN 'arco'
        WHEN bl2.emailrec IS NOT NULL THEN 'arco'
        WHEN bl3.email1 IS NOT NULL THEN 'arco'
        WHEN bl4.email2 IS NOT NULL THEN 'arco'
        WHEN a.age < 18 THEN 'menor'
        WHEN a.age >= 100 THEN 'mayor_100'
        ELSE 'ok'
    END AS arco_status
FROM #email_validacion a
LEFT JOIN blklist bl1 ON a.r_email = bl1.emailfreq
LEFT JOIN blklist bl2 ON a.r_email = bl2.emailrec
LEFT JOIN blklist bl3 ON a.r_email = bl3.email1
LEFT JOIN blklist bl4 ON a.r_email = bl4.email2;

-- 5f. UNIIDs no contactables
DROP TABLE IF EXISTS #no_contactables;
CREATE TEMP TABLE #no_contactables AS
SELECT uniid
FROM #contactabilidad
WHERE email_status <> 'ok' OR arco_status <> 'ok';

-- PASO 6: Filtrar solo NO SOCIOS (ftn1 es null)
DROP TABLE IF EXISTS #clientes_am;
CREATE TEMP TABLE #clientes_am AS
SELECT
    uniid,
    firstname,
    emailfreq,
    languagedesc,
    ftn1
FROM svoc360_daily
WHERE ftn1 IS NULL
  AND uniid NOT IN (SELECT uniid FROM #no_contactables);

-- PASO 7: Cruce vuelos + no socios
DROP TABLE IF EXISTS #no_socios;
CREATE TEMP TABLE #no_socios AS
SELECT
    v.*,
    DATEDIFF(day, CAST(v.servicestartdate AS DATE), CURRENT_DATE) AS dias_retraso
FROM #vuelos_uniid v
WHERE v.uniid IN (SELECT uniid FROM #clientes_am)
ORDER BY v.uniid, v.servicestartdate DESC, v.pnrlocatorid;

-- PASO 8: Pegado de boleto + filtros de clase y documento
DROP TABLE IF EXISTS #con_boleto;
CREATE TEMP TABLE #con_boleto AS
SELECT DISTINCT
    n.uniid,
    n.pnrkey,
    n.pnrlocatorid,
    n.paxpnrorigin,
    n.paxpnrdest,
    n.servicestartdate,
    n.dias_retraso,
    t.primarydocnbr,
    t.classofservice,
    d.docissuedate
FROM #no_socios n
LEFT JOIN m_tktcoupon_daily t ON t.pnrkey = n.pnrkey
LEFT JOIN #base_tktdoc d ON t.primarydocnbr = d.primarydocnbr
WHERE t.vcrcreatedate >= DATEADD(day, -1, CURRENT_DATE)::TIMESTAMP
  AND t.frequenttravelernbr IS NOT NULL
  AND t.frequenttravelernbr <> ''
  AND t.primarydocnbr IS NOT NULL
  AND t.primarydocnbr <> ''
  AND t.primarydocnbr LIKE '139%'
  AND t.doctypecode = 'TKT'
  AND t.docstatuscode IN ('A', 'X')
  AND t.classofservice IN ('J','C','D','I','W','Y','B','M','K','H','L','T','U','Q','E','N','R','V')
  AND NOT (EXTRACT(YEAR FROM CAST(d.docissuedate AS DATE)) >= 2026 AND t.classofservice = 'V');

-- PASO 9: Exclusiones (boletos y PNRs excluidos)
DROP TABLE IF EXISTS #con_boleto_filtrado;
CREATE TEMP TABLE #con_boleto_filtrado AS
SELECT *
FROM #con_boleto
WHERE primarydocnbr NOT IN (
    SELECT DISTINCT ticket_number FROM exclusiones WHERE tipo = 'BOL'
)
AND pnrlocatorid NOT IN (
    SELECT DISTINCT ticket_number FROM exclusiones WHERE tipo = 'PNR'
);

-- PASO 10: Cálculo de puntos + ciudades origen/destino
DROP TABLE IF EXISTS #con_puntos;
CREATE TEMP TABLE #con_puntos AS
SELECT
    a.*,
    ROUND(c.basefareamt_usd * 8) AS puntos,
    b.ciudad_origen,
    b.ciudad_destino
FROM #con_boleto_filtrado a
LEFT JOIN catalogo_puntos3 b
    ON a.paxpnrorigin = b.origen AND a.paxpnrdest = b.destino
INNER JOIN #basepayment_sum c
    ON a.pnrkey = c.pnrkey
WHERE c.basefareamt_usd > 0;

-- Filtrar registros con ciudad origen válida
DROP TABLE IF EXISTS #con_puntos_ok;
CREATE TEMP TABLE #con_puntos_ok AS
SELECT *
FROM #con_puntos
WHERE ciudad_origen IS NOT NULL AND ciudad_origen <> ''
ORDER BY uniid, servicestartdate ASC, pnrlocatorid;

-- PASO 11: Numerar vuelos por cliente (para pivotear)
DROP TABLE IF EXISTS #vuelos_numerados;
CREATE TEMP TABLE #vuelos_numerados AS
SELECT *,
    ROW_NUMBER() OVER (PARTITION BY uniid ORDER BY servicestartdate ASC, pnrlocatorid) AS num_vuelo
FROM #con_puntos_ok;

-- PASO 12: Generales por cliente
DROP TABLE IF EXISTS #generales;
CREATE TEMP TABLE #generales AS
SELECT
    uniid,
    COUNT(*) AS segmentos,
    MAX(dias_retraso) AS max_dias_retraso,
    SUM(puntos) AS puntos_totales
FROM #vuelos_numerados
GROUP BY uniid;

-- PASO 13: Pivotear vuelos (hasta 5 por cliente)
DROP TABLE IF EXISTS #pivote;
CREATE TEMP TABLE #pivote AS
SELECT
    g.uniid,
    g.segmentos,
    g.max_dias_retraso,
    g.puntos_totales,
    -- Vuelo 1
    v1.paxpnrorigin AS iata_origen_1, v1.paxpnrdest AS iata_destino_1,
    v1.pnrlocatorid AS pnr_1, v1.primarydocnbr AS ticket_1,
    CAST(v1.servicestartdate AS DATE) AS fecha_1,
    v1.ciudad_origen AS origen_1, v1.ciudad_destino AS destino_1,
    -- Vuelo 2
    v2.paxpnrorigin AS iata_origen_2, v2.paxpnrdest AS iata_destino_2,
    v2.pnrlocatorid AS pnr_2, v2.primarydocnbr AS ticket_2,
    CAST(v2.servicestartdate AS DATE) AS fecha_2,
    v2.ciudad_origen AS origen_2, v2.ciudad_destino AS destino_2,
    -- Vuelo 3
    v3.paxpnrorigin AS iata_origen_3, v3.paxpnrdest AS iata_destino_3,
    v3.pnrlocatorid AS pnr_3, v3.primarydocnbr AS ticket_3,
    CAST(v3.servicestartdate AS DATE) AS fecha_3,
    v3.ciudad_origen AS origen_3, v3.ciudad_destino AS destino_3,
    -- Vuelo 4
    v4.paxpnrorigin AS iata_origen_4, v4.paxpnrdest AS iata_destino_4,
    v4.pnrlocatorid AS pnr_4, v4.primarydocnbr AS ticket_4,
    CAST(v4.servicestartdate AS DATE) AS fecha_4,
    v4.ciudad_origen AS origen_4, v4.ciudad_destino AS destino_4,
    -- Vuelo 5
    v5.paxpnrorigin AS iata_origen_5, v5.paxpnrdest AS iata_destino_5,
    v5.pnrlocatorid AS pnr_5, v5.primarydocnbr AS ticket_5,
    CAST(v5.servicestartdate AS DATE) AS fecha_5,
    v5.ciudad_origen AS origen_5, v5.ciudad_destino AS destino_5
FROM #generales g
LEFT JOIN #vuelos_numerados v1 ON g.uniid = v1.uniid AND v1.num_vuelo = 1
LEFT JOIN #vuelos_numerados v2 ON g.uniid = v2.uniid AND v2.num_vuelo = 2
LEFT JOIN #vuelos_numerados v3 ON g.uniid = v3.uniid AND v3.num_vuelo = 3
LEFT JOIN #vuelos_numerados v4 ON g.uniid = v4.uniid AND v4.num_vuelo = 4
LEFT JOIN #vuelos_numerados v5 ON g.uniid = v5.uniid AND v5.num_vuelo = 5;

-- PASO 14: Pegar datos del cliente (nombre, email, idioma)
DROP TABLE IF EXISTS #con_datos_cliente;
CREATE TEMP TABLE #con_datos_cliente AS
SELECT
    p.*,
    c.firstname,
    c.emailfreq,
    c.languagedesc
FROM #pivote p
LEFT JOIN #clientes_am c ON p.uniid = c.uniid;

-- PASO 15: Base final - Excluir socios ya inscritos en CRM y emails AM
DROP TABLE IF EXISTS #final_penetracion;
CREATE TEMP TABLE #final_penetracion AS
SELECT
    UPPER(REPLACE(emailfreq, ' ', '')) AS email,
    firstname,
    languagedesc,
    max_dias_retraso AS min_day_diff,
    ROUND(puntos_totales) AS points_acc,
    segmentos,
    pnr_1, ticket_1, fecha_1, origen_1, destino_1, iata_origen_1, iata_destino_1,
    pnr_2, ticket_2, fecha_2, origen_2, destino_2, iata_origen_2, iata_destino_2,
    pnr_3, ticket_3, fecha_3, origen_3, destino_3, iata_origen_3, iata_destino_3,
    pnr_4, ticket_4, fecha_4, origen_4, destino_4, iata_origen_4, iata_destino_4,
    pnr_5, ticket_5, fecha_5, origen_5, destino_5, iata_origen_5, iata_destino_5,
    segmentos - 1 AS segmentos_1
FROM #con_datos_cliente
WHERE emailfreq IS NOT NULL
  AND emailfreq <> ''
  AND UPPER(emailfreq) NOT LIKE '%@AEROMEXICO.COM'
  AND UPPER(emailfreq) NOT IN (
      SELECT UPPER(email)
      FROM DM_MEMBER_ENROLLMENT
      WHERE email IS NOT NULL
  );

-- ============================================================================
-- RESULTADO FINAL: #final_penetracion
-- ============================================================================
-- Para validar:
SELECT COUNT(*) AS total_registros FROM #final_penetracion;
SELECT * FROM #final_penetracion LIMIT 100;
