/*--------------------------------------------------------------------------*/
/* Paso 3: Puntos tier en los últimos 3 años (AIR_ACT + NAIR_ACT)          */
/*--------------------------------------------------------------------------*/

	PROC SQL;
	   CREATE TABLE WORK.TIER_3ANIOS AS
	   SELECT MEMBERSHIP_NUMBER,
	          SUM(TIER_KMS) AS TIER_KMS_3A
	   FROM (
	      SELECT MEMBERSHIP_NUMBER, TIER_KMS, TRANSACTION_DATE FROM WORK.AIR_ACT
	      WHERE TIER_KMS > 0
	        AND TRANSACTION_DATE >= INTNX('YEAR', TODAY(), -3, 'S')
	      UNION ALL
	      SELECT MEMBERSHIP_NUMBER, TIER_KMS, TRANSACTION_DATE FROM WORK.NAIR_ACT
	      WHERE TIER_KMS > 0
	        AND TRANSACTION_DATE >= INTNX('YEAR', TODAY(), -3, 'S')
	   )
	   GROUP BY MEMBERSHIP_NUMBER;
	QUIT;

	/*--------------------------------------------------------------------------*/
	/* Paso 4: Cruce con Golden Record y generación de banderas                 */
	/*--------------------------------------------------------------------------*/

	PROC SQL;
	   CREATE TABLE DEPURACION_FLAGS AS
	   SELECT 
	      DA.MEMBERSHIP_NUMBER,
		  DA.JOIN_DATE,
		  DA.STATEMENT_BALANCE,
		  DA.FLAG,			
	      GR.BALANCE,
		  GR.STATUS_CRIS,
		  GR.EMAIL,

		  DA.FECHA_ULTIMA_ACC,
	      DA.FECHA_ULTIMA_RWD,
		  DA.FECHA_ULTIMA_ACTIVIDAD,
		  DA.DIAS_INACTIVIDAD,
	      COALESCE(T3.TIER_KMS_3A, 0) AS TIER_KMS_3A,
		  
	      /*--- BANDERA 1: Dormido -------------------------------------------*/
	      /* 1 si balance = 0 y sin fecha de acum ni redención                */
	      /* 0 si balance <> 0 y <> 1, y tiene fecha de acum y redención      */
	      CASE 
	         WHEN GR.BALANCE = 0 
	              AND DA.FECHA_ULTIMA_ACC IS NULL 
	              AND DA.FECHA_ULTIMA_RWD IS NULL 
	         THEN 1
	         WHEN GR.BALANCE <> 0 
	              or DA.FECHA_ULTIMA_ACC IS NOT NULL 
	              or DA.FECHA_ULTIMA_RWD IS NOT NULL 
	         THEN 0
	         ELSE .
	      END AS FLAG_DORMIDO,

		  CASE 
		  	WHEN GR.IND_ACTIVO_CRIS = 1 
				AND IND_SOCIO_PRUEBA = 0 
				AND IND_STAFF = 0 
				AND IND_UNSUSCRIBE = 0 
				AND IND_ARCO= 0 
				AND IND_EMAIL_VALIDO = 1 
				AND IND_NO_COMUNICACION = 0
			THEN 1
			ELSE 0
		  END AS FLAG_COMUN,

	      /*--- BANDERA 2: Sin tier últimos 3 años ----------------------------*/
	      /* 1 si no tuvo puntos tier en últimos 3 años                       */
	      /* 0 si sí tuvo puntos tier                                         */
	      CASE 
	          WHEN T3.MEMBERSHIP_NUMBER IS NOT NULL THEN 0
        ELSE 1
	      END AS FLAG_SIN_TIER,

	      /*--- BANDERA 3: Solo acumulación -----------------------------------*/
	      /* 1 si balance = 1, tiene fecha de acum y NO tiene de redención    */
	      /* 0 de lo contrario                                                */
	      CASE 
	         WHEN GR.BALANCE = 1 
	              AND DA.FECHA_ULTIMA_ACC IS NOT NULL 
	              AND DA.FECHA_ULTIMA_RWD IS NULL 
	         THEN 1
	         ELSE 0
	      END AS FLAG_SOLO_ACUM,

		  /*--- BANDERA 4: Que han acumulado y redimido durante el ultimo 12 meses */
		  /* 1 si el socio hizo acumulación o redención en los últimos 12m    */
	      /* Estas son cuentas activas que no caen en los filtros anteriores  */

			CASE 
	         WHEN (DA.FECHA_ULTIMA_ACC >= INTNX('MONTH', TODAY(), -12, 'S')
	               OR DA.FECHA_ULTIMA_RWD >= INTNX('MONTH', TODAY(), -12, 'S'))
	         THEN 1
	         ELSE 0
	      END AS FLAG_SIN_FILTROS,

	      /*--- BANDERA 5: Excluidos 24m sin actividad 12m --------------------*/
	      /* Socios que se unieron en últimos 24m (excluidos de depuración)    */
	      /* 1 = NO hicieron acum ni redención en últimos 12m                 */
	      /* 0 = SÍ hicieron acum o redención en últimos 12m                  */
	      CASE 
	         WHEN E24.MEMBERSHIP_NUMBER IS NOT NULL THEN 1	            
	         ELSE 0
	      END AS FLAG_EXCLUIDO_24M,

		  
	      /*--- BANDERA 6: Balance bajo (<3000 puntos) ------------------------*/
	      /* 1 = balance < 3000 puntos                                        */
	      /* 0 = balance >= 3000 puntos                                       */
	      CASE 
	         WHEN GR.BALANCE >= 3000 THEN 0
	         ELSE 1
	      END AS FLAG_BALANCE_BAJO

		  /*-----Bandera 7: Socios con vuelos fut -------------*/
	/*	  CASE 
		  WHEN FF.MEMBERSHIP_NUMBER IS NOT NULL THEN 1
		  ELSE 0
		  END AS FLAG_VUELO_FUT*/

	   FROM ACC_RDN DA
	LEFT JOIN CRM_SHRD.DM_GOLDEN_RECORD GR
	ON DA.MEMBERSHIP_NUMBER = GR.MEMBERSHIP_NUMBER
	   LEFT JOIN WORK.TIER_3ANIOS T3
	      ON DA.MEMBERSHIP_NUMBER = T3.MEMBERSHIP_NUMBER
		LEFT JOIN WORK.SOCIOS_24M E24
	      ON DA.MEMBERSHIP_NUMBER = E24.MEMBERSHIP_NUMBER
		  /*LEFT JOIN flight_fut FF
		  ON DA.MEMBERSHIP_NUMBER = FF.MEMBERSHIP_NUMBER*/
	   ORDER BY GR.MEMBERSHIP_NUMBER;
	QUIT;