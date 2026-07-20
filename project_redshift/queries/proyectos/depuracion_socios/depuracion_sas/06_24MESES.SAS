/* ==========================================================================
   06 - Socios 24 meses: Excluir socios inscritos en últimos 24 meses
   ========================================================================== */

PROC SQL;
    CREATE TABLE SOCIOS_24M AS
    SELECT MEMBERSHIP_NUMBER,
           JOIN_DATE
    FROM CRM_SHRD.DM_GOLDEN_RECORD
    WHERE JOIN_DATE >= INTNX('MONTH', TODAY(), -24, 'B')
    ORDER BY JOIN_DATE;
QUIT;
