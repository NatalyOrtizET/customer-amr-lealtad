/* ==========================================================================
   08 - Puntos Tier: Acumulación tier por año (2023-2025)
   ========================================================================== */
DATA ACC;
SET AIR_ACT NAIR_ACT;
RUN;


PROC SQL;
    CREATE TABLE ACC_TIER1 AS
    SELECT MEMBERSHIP_NUMBER,
           YEAR(TRANSACTION_DATE) AS ANIO,
           SUM(TIER_KMS) AS PTS_CAL
    FROM ACC
    WHERE YEAR(TRANSACTION_DATE) >= 2023
    GROUP BY MEMBERSHIP_NUMBER, CALCULATED ANIO
    ORDER BY MEMBERSHIP_NUMBER, CALCULATED ANIO;
QUIT;

PROC TRANSPOSE DATA=ACC_TIER1
               OUT=TIER_ANIO (DROP=_NAME_
                              RENAME=('2023'n=TIER_2023
                                      '2024'n=TIER_2024
                                      '2025'n=TIER_2025	
									  '2026'n=TIER_2026));
    BY MEMBERSHIP_NUMBER;
    ID ANIO;
    VAR PTS_CAL;
RUN;
