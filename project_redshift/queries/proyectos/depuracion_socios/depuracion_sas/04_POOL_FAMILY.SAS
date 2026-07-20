/* ==========================================================================
   04 - Family Pool: Socios que pertenecen a un pool familiar
   ========================================================================== */

PROC SQL;
    CONNECT TO ORACLE (USER=cprep_sas
                       PASSWORD="{sas002}365FD7501F744DD00A9D6C8C00689F09174922110C0B635527085AE2"
                       PATH=CPREP);
    CREATE TABLE FAMILY_POOL AS
    SELECT * FROM CONNECTION TO ORACLE (
        SELECT DISTINCT ACTIVE_CARD_NO
        FROM CPREP_OWNR.PROGRAMME_MEMBERSHIPS
        WHERE FAM_FAMILY_ID IS NOT NULL
    );
    DISCONNECT FROM ORACLE;
QUIT;
