/* ==========================================================================
   11 - Flag Filtros: Marcar socios filtro vs sin filtro + lifecycle
   ========================================================================== */

/* --- Paso 1: Crear flag de pertenencia a depuración --- */
PROC SQL;
    CREATE TABLE DATA_FLAG AS
    SELECT a.*,	 b.JOIN_DATE,
           CASE
               WHEN b.MEMBERSHIP_NUMBER IS NOT NULL THEN 'Cuentas_filtro'
               ELSE 'Cuentas_sin_filtro'
           END AS FLAG
    FROM CRM_SHRD.ADQ_NAMES_LS a
    LEFT JOIN SOCIOS_FILTRO b
        ON a.MEMBERSHIP_NUMBER = b.MEMBERSHIP_NUMBER;
QUIT;
/*==========================================================================*/
/* Paso 1: Última fecha de acumulacion por socio con filtros antes mencionados*/
/*==========================================================================*/
PROC SQL;
   CREATE TABLE WORK.ULTIMA_ACC AS
   SELECT MEMBERSHIP_NUMBER,
          MAX(activity_date) AS FECHA_ULTIMA_ACC FORMAT=DATE9.
   FROM (
      SELECT MEMBERSHIP_NUMBER, activity_date FROM WORK.AIR_ACT where REWARD_KMS > 0
      UNION ALL
      SELECT MEMBERSHIP_NUMBER, activity_date FROM WORK.NAIR_ACT where REWARD_KMS > 0
   )
   GROUP BY MEMBERSHIP_NUMBER;
QUIT;

/*==========================================================================*/
/* Paso 2: Última fecha de redención por socio                              */
/*==========================================================================*/

PROC SQL;
   CREATE TABLE WORK.ULTIMA_RWD AS
   SELECT MEMBERSHIP_NUMBER,
          MAX(TRANSACTION_DATE) AS FECHA_ULTIMA_RWD FORMAT=DATE9.
   FROM WORK.REWARDS_TXS
  WHERE UNIT_KMS < 0
   GROUP BY MEMBERSHIP_NUMBER;
QUIT;


PROC SQL;
CREATE TABLE ACC_RDN AS
SELECT  g.*,
          /* ---- Variables auxiliares de actividad ---- */
	  a.FECHA_ULTIMA_ACC,
      r.FECHA_ULTIMA_RWD,
	  
      /* Fecha de última actividad = la más reciente entre acumulación y redención */
      
	  CASE 
         WHEN a.FECHA_ULTIMA_ACC IS NOT NULL AND r.FECHA_ULTIMA_RWD IS NOT NULL 
              THEN MAX(a.FECHA_ULTIMA_ACC, r.FECHA_ULTIMA_RWD)
        /* WHEN a.FECHA_ULTIMA_ACC IS NOT NULL THEN a.FECHA_ULTIMA_ACC
         WHEN r.FECHA_ULTIMA_RWD IS NOT NULL THEN r.FECHA_ULTIMA_RWD*/
         ELSE .
      END AS FECHA_ULTIMA_ACTIVIDAD FORMAT=DATE9.,

      /* Días de inactividad desde hoy */
   
	  CASE 
         WHEN CALCULATED FECHA_ULTIMA_ACTIVIDAD IS NOT NULL 
              THEN TODAY() - CALCULATED FECHA_ULTIMA_ACTIVIDAD
         ELSE .
      END AS DIAS_INACTIVIDAD

   FROM data_flag g
	  LEFT JOIN WORK.ULTIMA_ACC a
      ON g.MEMBERSHIP_NUMBER = a.MEMBERSHIP_NUMBER
   LEFT JOIN WORK.ULTIMA_RWD r
      ON g.MEMBERSHIP_NUMBER = r.MEMBERSHIP_NUMBER
   ORDER BY g.MEMBERSHIP_NUMBER;
QUIT;