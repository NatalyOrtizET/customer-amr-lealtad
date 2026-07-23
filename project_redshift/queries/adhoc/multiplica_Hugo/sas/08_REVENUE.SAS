
PROC SQL; CREATE TABLE VUELOS1 AS 
	SELECT MEMBERSHIP_NUMBER, CITY_PAIR_LOCATION, SUBSTR(CITY_PAIR_LOCATION, 1, 3) AS ORIGEN_VUELO, 
		SUBSTR(CITY_PAIR_LOCATION, 4, 3) AS DESTINO_VUELO,
		ACTIVITY_DATE,CASE WHEN FLYING_TYPE = 'DOMESTIC' THEN 'NACIONAL' ELSE 'INTERNACIONAL' END AS TIPO_VUELO,
		PNR, STRIP(TICKET_NUMBER) AS TICKET_NUMBER, SUBSTR(STRIP(TICKET_NUMBER), 1, 3) AS cia, 
		SUBSTR(STRIP(TICKET_NUMBER), 4, 10) AS formaserie, ACCRUAL_CLASS,
		FLIGHT_MARKET,MARKETING_FLIGHT_NO, OPERATING_FLIGHT_NO, REWARD_KMS
	FROM AIR_ACT
	WHERE QRS_CODE = '' AND TICKET_NUMBER NOT IN ("","0000000000000","0")
		AND REWARD_KMS > 0;
QUIT;
/*7,967,276*/

DATA VUELOS() ;
SET VUELOS1; MKT_NO = INPUT(MARKETING_FLIGHT_NO, BEST32.); FLT_NO = INPUT(OPERATING_FLIGHT_NO, BEST32.); cons = _N_ ; RUN;
libname mst  '/sasuser/sasdata1/004.MASTERS';
/*64*/

/* ------------------------------------------------------------------------------------------------------*/
/* OBTENER EL PAGO EN RESERVAS */
%let query_redshift = 
    select cia, formaserie, mktg_flt_no, oper_flt_no, fecuse, cdepart, carriva, rfi_subcode, valcpn_rvn
    from stg_praxis.bi_int_rec30
	where tdoc = 'FLT'
      and typeuse = 'T' ;


data _null_;
    length temp $1000;
    temp = symget("query_redshift");
    temp = translate(temp, "'", '"');
    call symputx('query', temp);
run;

%put &query;


proc sql;
    connect to odbc as rs (DATASRC="Amazon Redshift 1_4 64" 
						   USER='rs_ce_etl_usr'  
						   pwd='Kld5h9qDfO');

    create table ext_vuelos_amr as
    select *
    from connection to rs
        (&query) as a
    right join work.vuelos as b		
        on a.cia = b.cia and a.formaserie = b.formaserie and (a.oper_flt_no = b.FLT_NO or a.mktg_flt_no = b.MKT_NO )
			and cdepart = ORIGEN_VUELO and carriva =DESTINO_VUELO
			/*and ACCRUAL_CLASS
			and fecuse = ACTIVITY_DATE 
			and FLIGHT_MARKET*/
			/*tambien en lugar de fechas y org-des podriamos agregar el MARKETING_FLIGHT_NO = mktg_flt_no*/
	;
    disconnect from rs;
quit;

/* Pago por segmento */

proc sql;
create table reservas0 as
select distinct membership_number, city_pair_location, ticket_number, valcpn_rvn, activity_date
from ext_vuelos_amr;
quit;

proc sql;
create table reservas1 as 
select membership_number, ticket_number, city_pair_location, sum(valcpn_rvn) /*format=comma17.2*/ as pago_tramo
from ext_vuelos_amr  		/*deberiamos tomarlo de reserva0 ????*/
group by membership_number, ticket_number, city_pair_location
order by membership_number;
quit;

proc sql;
create table revenue as 
select membership_number, sum(valcpn_rvn) as Gasto_Revenue_ACC_aereo
from ext_vuelos_amr
group by membership_number
order by membership_number;
quit;

proc sql;
create table reservas as
select membership_number, avg(pago_tramo) as avg_pago_segmentos
from reservas1				/*deberiamos tomarlo de reserva0 ????*/
group by membership_number;
quit;

proc sql;
create table reservas_total_pago as
select  membership_number, sum(pago_tramo) as total_pagado
from reservas1				/*deberiamos tomarlo de reserva1 ????*/
group by membership_number;
quit;

