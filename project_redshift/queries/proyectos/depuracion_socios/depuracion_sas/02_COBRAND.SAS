/* ==========================================================================
   02 - Cobrand: Socios con cobrand AMX o SE vigente
   ========================================================================== */

PROC SQL;
    CREATE TABLE COBRAND AS
    SELECT DISTINCT MEMBERSHIP_NUMBER,
           CASE
               WHEN ENHANCEMENT_CODE IN ('AMXPLT','AMXGRN','AMXGLD') THEN 'AMX'
               WHEN ENHANCEMENT_CODE IN ('SEIFNT','SEPLAT','SECLAS') THEN 'SE'
			   WHEN ENHANCEMENT_CODE IN ('SFIASC','SFIASA','SFIELE','SFIELA','SFIHRZ','SFIHRA','SFIDBT') THEN 'IND'
               ELSE ''
           END AS CON_COBRAN
    FROM CRM_SHRD.DM_STATUS_ENHANCEMENTS
    WHERE COBRAND_STATUS = 'V'
      AND ENHANCEMENT_CODE IN ('SEIFNT','SEPLAT','SECLAS',
                               'AMXPLT','AMXGRN','AMXGLD'
							   'SFIASC','SFIASA','SFIELE','SFIELA','SFIHRZ','SFIHRA','SFIDBT');
QUIT;
