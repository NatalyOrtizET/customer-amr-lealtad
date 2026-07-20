/* ==========================================================================
   03 - Representantes Legales: Excluir socios corporativos activos
   ========================================================================== */

PROC SQL;
    CREATE TABLE LEGAL AS
    SELECT DISTINCT MEM_NUMBER_INDIVIDUAL AS MEMBERSHIP_NUMBER,
	PERSON_ID_INDIVIDUAL,
	ORG_ID
    FROM CRM_SHRD.DM_GOLDEN_RECORD_CORP
    WHERE MEM_NUMBER_INDIVIDUAL NE ''
      AND ESTATUS_CRIS = 'ACT'
      AND IND_TEST7 = 0
      AND IND_TEST = 0;
QUIT;
