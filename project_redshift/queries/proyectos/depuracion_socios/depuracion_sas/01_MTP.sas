/* ==========================================================================
   01 - Socios MTP: Excluir socios con suscripción MTP vigente
   ========================================================================== */

PROC SQL;
    CREATE TABLE MTP AS
    SELECT DISTINCT MEMBERSHIP_NUMBER
    FROM CRM_SHRD.DM_STATUS_ENHANCEMENTS
    WHERE COBRAND_STATUS = 'V'
      AND ENHANCEMENT_CODE IN ('MKMPA','MKMPB','MKMPC','MKMPD','MKMPE',
                               'MKMPF','MKMPG','MKMPH','MKMBIS');
QUIT;
