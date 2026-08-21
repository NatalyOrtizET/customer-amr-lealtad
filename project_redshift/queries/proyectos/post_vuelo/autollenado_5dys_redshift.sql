-- ============================================================================
-- AUTOLLENADO FTN 5 DÍAS - POST VUELO
-- Migración de autollenado_5dys.sas a Redshift
-- Objetivo: Identificar socios AMR que volaron hace 1 día y NO ingresaron
--           su FTN en la reserva, para acreditarles puntos automáticamente.
-- ============================================================================

-- PASO 1: Boletos con vuelo de AYER (doctypecode=TKT, status A o X)
DROP TABLE IF EXISTS #mst_tkt;
CREATE TEMP TABLE #mst_tkt AS
SELECT
    pnrkey,
    primarydocnbr,
    docstatuscode,
    pnrlocatorid,
    servicestartcity,
    serviceendcity,
    frequenttravelernbr AS ftn,
    vendorcode,
    CAST(servicestartdate AS DATE) AS startdate,
    DATEDIFF(day, CURRENT_DATE, CAST(servicestartdate AS DATE)) AS gw
FROM m_tktcoupon_daily
WHERE doctypecode = 'TKT'
  AND docstatuscode IN ('A', 'X')
  AND CAST(servicestartdate AS DATE) = DATEADD(day, -1, CURRENT_DATE);

-- PASO 2: Cruce con UNIID
DROP TABLE IF EXISTS #ftn_a;
CREATE TEMP TABLE #ftn_a AS
SELECT
    b.uniid,
    a.pnrkey,
    a.primarydocnbr,
    a.docstatuscode,
    a.pnrlocatorid,
    a.servicestartcity,
    a.serviceendcity,
    a.ftn,
    a.vendorcode,
    a.gw,
    MIN(a.startdate) AS startdate
FROM #mst_tkt a
LEFT JOIN uniid_daily b ON a.pnrkey = b.pnrkey
GROUP BY
    b.uniid, a.pnrkey, a.primarydocnbr, a.docstatuscode,
    a.pnrlocatorid, a.servicestartcity, a.serviceendcity,
    a.ftn, a.vendorcode, a.gw;

-- PASO 3: Traer FTN de la reservación
DROP TABLE IF EXISTS #ftn_b;
CREATE TEMP TABLE #ftn_b AS
SELECT
    a.*,
    c.frequenttravelernbr,
    c.vendorcode AS vendorcode2
FROM #ftn_a a
LEFT JOIN c_p_respassengerft c ON a.pnrkey = c.pnrkey
WHERE a.uniid IS NOT NULL;

-- PASO 4: Deduplicar por uniid + primarydocnbr
DROP TABLE IF EXISTS #ftn_c;
CREATE TEMP TABLE #ftn_c AS
SELECT DISTINCT ON (uniid, primarydocnbr)
    *
FROM #ftn_b
ORDER BY uniid, primarydocnbr;

-- PASO 5: Cruce con Customer360 - Clasificación de socios
DROP TABLE IF EXISTS #contact_ftn;
CREATE TEMP TABLE #contact_ftn AS
SELECT
    a.uniid,
    a.pnrlocatorid AS pnr,
    a.primarydocnbr AS tkt,
    a.docstatuscode,
    a.startdate,
    a.ftn,
    a.frequenttravelernbr,
    a.vendorcode2,
    b.firstname,
    b.middlename,
    b.lastname,
    b.secondlastname,
    b.r_email AS email,
    b.ftn1,
    b.ftn2,
    b.ftn3,
    b.topamx,
    b.topstd,
    CASE
        WHEN a.ftn IS NOT NULL AND a.ftn <> '' THEN 'FTN'
        WHEN a.frequenttravelernbr IS NOT NULL AND a.frequenttravelernbr <> '' THEN 'FTN'
        WHEN (b.ftn1 IS NULL OR b.ftn1 = '')
             AND (a.frequenttravelernbr IS NULL OR a.frequenttravelernbr = '')
             AND (b.topamx IS NULL OR b.topamx = '')
             AND (b.topstd IS NULL OR b.topstd = '')
            THEN 'NoSoc'
        WHEN b.ftn1 IS NOT NULL AND b.ftn1 <> ''
             AND (a.frequenttravelernbr IS NULL OR a.frequenttravelernbr = '')
             AND (b.topamx IS NULL OR b.topamx = '')
             AND (b.topstd IS NULL OR b.topstd = '')
            THEN 'FTNnoRes'
        WHEN (a.frequenttravelernbr IS NULL OR a.frequenttravelernbr = '')
             AND (b.topamx IS NOT NULL AND b.topamx <> ''
                  OR b.topstd IS NOT NULL AND b.topstd <> '')
            THEN 'COBnoRes'
        ELSE 'OTRO'
    END AS base,
    CASE
        WHEN LENGTH(TRIM(b.firstname)) > 1
             AND b.r_email IS NOT NULL AND b.r_email <> ''
             AND b.r_email_source IN ('cp', 'dir')
             AND b.optin2 = 'TRUE'
             AND b.customercategory NOT IN ('SoloReserva')
             AND b.dateofbirth IS NOT NULL
             AND b.minor = 0
             AND b.exclusion NOT IN ('BLA', 'NAME')
             AND b.exc_country = 0
             AND LENGTH(TRIM(b.lastname)) > 1
            THEN 1
        ELSE 0
    END AS contactable
FROM #ftn_c a
LEFT JOIN customer360_daily b ON a.uniid = b.uniid;

-- PASO 6: Filtrar solo socios que NO ingresaron FTN en reserva
DROP TABLE IF EXISTS #contact_ftn_nores;
CREATE TEMP TABLE #contact_ftn_nores AS
SELECT *
FROM #contact_ftn
WHERE base IN ('FTNnoRes', 'COBnoRes');

-- PASO 7: Excluir socios con ftn2 (programa alterno) y exclusiones manuales
DROP TABLE IF EXISTS #contact_ftnOK;
CREATE TEMP TABLE #contact_ftnOK AS
SELECT
    pnr,
    tkt,
    docstatuscode,
    ftn1 AS ftn,
    firstname,
    middlename,
    lastname,
    secondlastname,
    email
FROM #contact_ftn_nores
WHERE (ftn2 IS NULL OR ftn2 = '')
  AND ftn1 <> '00804742179';  -- Exclusión manual de socio específico

-- PASO 8: Deduplicar resultado final
DROP TABLE IF EXISTS #contact_final;
CREATE TEMP TABLE #contact_final AS
SELECT DISTINCT
    pnr,
    tkt,
    docstatuscode,
    ftn,
    firstname,
    middlename,
    lastname,
    secondlastname,
    email
FROM #contact_ftnOK;

-- ============================================================================
-- RESULTADO FINAL: #contact_final
-- Socios que volaron ayer y no ingresaron su FTN en la reserva.
-- Listo para enviar al robot de autollenado FFP.
-- ============================================================================
SELECT COUNT(*) AS total_registros FROM #contact_final;
SELECT * FROM #contact_final LIMIT 100;

-- ============================================================================
-- VALIDACIONES (equivalente a las cifras del SAS)
-- ============================================================================

-- Total de tickets del día
SELECT
    COUNT(*) AS total_tkt,
    COUNT(DISTINCT primarydocnbr) AS u_tkt
FROM #mst_tkt;

-- Por docstatuscode
SELECT docstatuscode, COUNT(*) AS total
FROM #mst_tkt
GROUP BY docstatuscode;

-- Identificados con uniid
SELECT COUNT(*) AS identificados
FROM #contact_ftn;

-- Por clasificación (base)
SELECT base, COUNT(*) AS total
FROM #contact_ftn
GROUP BY base;

-- Con ftn2 (programa alterno)
SELECT COUNT(*) AS con_ftn2
FROM #contact_ftn_nores
WHERE ftn2 IS NOT NULL AND ftn2 <> '';

-- Total no-res (FTNnoRes + COBnoRes)
SELECT COUNT(*) AS total_nores
FROM #contact_ftn_nores;

-- Total final (entregable)
SELECT COUNT(*) AS total_final
FROM #contact_final;
