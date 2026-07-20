/* ==========================================================================
   05 - Desafíos: Socios con desafío vigente
   ========================================================================== */

PROC SQL;
    CREATE TABLE DESAF AS
    SELECT DISTINCT MEMBERSHIP_NUMBER
    FROM CRM_SHRD.DM_STATUS_ENHANCEMENTS
    WHERE ENHANCEMENT_CODE = 'DESAF'
      AND COBRAND_STATUS = 'V';
QUIT;
