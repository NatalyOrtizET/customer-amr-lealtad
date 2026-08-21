/*--------------- Comprimir ---------------------------------------------------------------------*/
options compress= char symbolgen PAGESIZE= MAX LINESIZE= MAX SORTSIZE= 32G CPUCOUNT= 4
threads MSGLEVEL= I FULLSTIMER NOERRORABEND MVARSIZE= MAX NOQUOTELENMAX ;

/*--------------- Medir tiempo de ejecuci�n -----------------------------------------------------*/
%let starttime = %sysfunc(datetime(),datetime20.);
%put NOTE: Inicia ejecuci�n 5DYS &startTime.;
%let NoSaveTime = 1;

%include '/sasuser/sasdata1/001.SCRIPTS/FW_Main.sas';

libname mst  '/sasuser/sasdata1/004.MASTERS';
libname cl   '/sasuser/sasdata1/003.CLEANING';
libname c360 '/sasuser/sasdata1/005.CUSTOMER360';
libname mc   '/sasuser/sasdata1/015.DATA_REQUEST/002.DB/003.CLIENTES_MC/05.CP_PENETRATION';
libname salida '/sasuser/data/CRM/Proyects_Repository/01_AUTOMATIZACION/ROBOT_AUTOLLENADO_RETRO_5DAYS/ROBOT_AUTOLLENADO_RETRO_5DAYS';

%let hoy = %sysfunc(today(),yymmddn8.);
%let fecha = %eval(%sysfunc(today(),yymmddn8.));
%let prefijo5 = Autollenado_5DYS_;
%let nombre5 = &prefijo5.&fecha.;

%let ruta5 = %unquote(%str(%')/sasuser/data/CRM/Proyects_Repository/01_AUTOMATIZACION/ROBOT_AUTOLLENADO_RETRO_5DAYS/ROBOT_AUTOLLENADO_RETRO_5DAYS/&nombre5..csv%str(%'));
%let email_list = 'deruiz@aeromexico.com' 'jgonzalezr@aeromexico.com';
%let email_list2 = 'deruiz@aeromexico.com' 'jgonzalezr@aeromexico.com';

/*--------------- Mensaje de inicio de proceso --------------------------------------------------*/
filename outbox email
from= &FromEmail.
to= (&email_list.)
subject= "INICIO FTN Autollenado 5DYS"
type= "text/html";

data _null_;
	file outbox;
run;

data mst_tkt;
	set mst.m_tktcoupon_daily;
	fecha = today();
	format fecha date9.;
	fecha_pasada = intnx('day',fecha,-5,'same');
	format fecha_pasada yymmdd10.;
	startdate = datepart(servicestartdate);
	format startdate yymmdd10.;
	if doctypecode = 'TKT' and docstatuscode in ('A','X') and fecha_pasada <= datepart(servicestartdate) <= fecha;
	sdate = datepart(servicestartdate);
	format startdate date9.;
	hoy_ = today();
	format hoy_ date9.;
	gw = intck('day',hoy_,sdate);
run;

/*--------------- Me quedo con los que est�n a -5 d�as (volaron hace 5 d�as) --------------------*/
data mst_tkt1;
	set mst_tkt;
	if gw = -5;
run;

/*--------------- Me traigo el uniid ------------------------------------------------------------*/
proc sql;
	create table ftn_a as
	select b.uniid,
		   a.pnrkey,
		   a.primarydocnbr,
		   a.docstatuscode,
		   a.pnrlocatorid,
		   a.servicestartcity,
		   a.serviceendcity,
		   a.frequenttravelernbr as ftn,
		   a.vendorcode,
		   a.gw,
		   min(a.startdate) as startdate format yymmdd10.
	from mst_tkt1 as a left join c360.uniid_daily  as b
	  on a.pnrkey = b.pnrkey
	group by b.uniid,
			 b.pnrkey;
quit;

/*--------------- Me traigo el ftn de la reservaci�n --------------------------------------------*/
proc sql;
	create table ftn_b as
	select a.*,
		   c.frequenttravelernbr,
		   c.vendorcode as vendorcode2
	from ftn_a as a left join cl.c_p_respassengerft as c
	  on a.pnrkey = c.pnrkey
	where a.uniid ne .
	group by a.uniid,
			 a.pnrkey,
			 a.primarydocnbr;
quit;

/*--------------- Se ordenan los datos en el tabla ftn_b ----------------------------------------*/
proc sort data= ftn_b;
	by uniid pnrkey primarydocnbr pnrlocatorid servicestartcity serviceendcity ftn vendorcode gw startdate frequenttravelernbr vendorcode2;
run;

/*--------------- Se crea la tabla ftn_b con los datos anteriores -------------------------------*/
proc sort data= ftn_b out= ftn_c nodupkeys;
	by uniid primarydocnbr;
run;

/*--------------- Me traigo info de c360 --------------------------------------------------------*/
proc sql;
	create table contact_ftn as
	select a.uniid,
		   a.pnrlocatorid as pnr,
		   a.primarydocnbr as tkt,
		   a.docstatuscode,
		   a.startdate,
		   a.ftn,
		   a.frequenttravelernbr,
		   a.vendorcode2,
		   b.firstname,
		   b.middlename,
		   b.lastname,
		   b.secondlastname,
		   b.r_email as email,
		   b.ftn1,
		   b.ftn2,
		   b.ftn3,
		   b.topamx,
		   b.topstd,
	case
	when a.ftn ne '' then 'FTN'
	when a.frequenttravelernbr ne '' then 'FTN'
	when b.ftn1='' and a.frequenttravelernbr = '' and b.topamx='' and b.topstd='' then 'NoSoc'
	when b.ftn1 ne '' and a.frequenttravelernbr = '' and b.topamx='' and b.topstd='' then 'FTNnoRes'
	when frequenttravelernbr = '' and b.topamx ne '' or b.topstd ne '' then 'COBnoRes'
	else 'OTRO' end as base,
	case
	when length(trim(left(firstname))) > 1
	and r_email NE ''
	and r_email_source in ('cp','dir')
	and optin2 = 'TRUE'
	and customercategory not in ('SoloReserva')
	and dateofbirth NE . and minor = 0
	and exclusion not in ('BLA', 'NAME')
	and exc_country = 0
	and length(trim(left(lastname))) > 1
	then 1 else 0 end as contactable
	from ftn_c as a left join c360.customer360_daily as b
	on a.uniid = b.uniid;
quit;

data contact_ftn1;
	set contact_ftn;
	if base in ("FTNnoRes","COBnoRes");
run;

proc sql noprint;
	create table contact_ftnOK as
	select pnr,
		   tkt,
		   docstatuscode,
		   ftn1 as ftn,
		   firstname,
		   middlename,
		   lastname,
		   secondlastname,
		   email
	from contact_ftn1
	where ftn2 is null
	group by pnr,
			 tkt;
quit;

/*----- EXCLUSIONES PORQUE LOS SOCIOS NO QUIEREN QUE SE LES ACUMULE EN AUTOMATICO. NOS VAN A DAR EL MEMBERSHIP_NUMBER O FTN -----*/
/* 00804742179 - COCARO/OSVALDO */
data contact_ftnOK;
	set contact_ftnOK;
	if ftn ne "00804742179";
run;

PROC SORT DATA= CONTACT_FTNOK OUT= CONTACT_FTNOK_FINAL NODUPKEY;
	BY pnr tkt docstatuscode ftn firstname middlename lastname secondlastname email;
RUN;

proc export data= CONTACT_FTNOK_FINAL
	outfile= &ruta5.
	dbms= dlm
	replace;
	delimiter= '|';
run;

%SFTPUpload(ROBOT,&ruta5.,/ftp/autoffp/files_ffp/AUTOLLENADO_FTN_5DYS);

/*--------------- Determinamos el archivo a validar; --------------------------------------------*/
%let increm5 = "/ftp/autoffp/files_ffp/&nombre5..csv";

/*--------------- Leemos el nombre del archivo para verificar que existe en la ruta determinada; */
filename validaf5 pipe %sysfunc(quote(ssh autoffp@172.18.204.39 dir &increm5.));

/*--------------- Insertamos en la tabla valida el nombre resultado del comando dir; ------------*/
data valida5;
    infile validaf5 lrecl= 200 truncover;
    input file_name $200.;
run;

/*--------------- Filtrar la fila 28 y eliminar las dem�s filas de la tabla valida por en aviso del SFTP; */
data valida5;
    set valida5 (obs= 28 firstobs= 28);
run;

/*--------------- Insertamos en la variable nombreVal5_1 el resultado del comando dir; ------------*/
data valida1_5;
    set valida5 end= end;
    count + 1;
    call symputx('nombreVal5_' || put(count, 4. - l), cats(file_name));
    if end then call symputx('max5', count);
run;

%PUT El valor de la variable nombreVal5_1: &nombreVal5_1.;

/*--------------- Verifica si nombreVal5_1 contiene "No such file" --------------------------------*/
%if %sysfunc(find(&nombreVal5_1., No such file))= 0 %then %do;
	filename outbox email from= &FromEmail.
		to= (&email_list2.)
		subject= "FTN Autollenado 5DYS: Se insert� correctamente el archivo en el SFTP"
		type= "text/html";
	data _null_;
		file outbox;
	run;
%end;
%else %do;
	filename outbox email from= &FromEmail.
		to= (&email_list2.)
		subject= "FTN Autollenado 5DYS: NO se insert� el archivo en el SFTP"
		type= "text/html";
	data _null_;
	    put "El archivo existe.";
		file outbox;
	run;
%end;

data _null_;
  systask command "gzip &ruta5." taskname=t5 nowait;
   waitfor _all_ t5;
run;

/*--------------- Validaciones 5DYS -------------------------------------------------------------*/
/*--------------- Fecha de ejecuci�n ------------------------------------------------------------*/
data fechaactual;
	Fecha = today();
	format Fecha ddmmyy10.;
	put Fecha;
run;

proc sql;
	create table vuelantotales as
	select count(*) format comma18. as Totaltkt,
		   count(distinct primarydocnbr) format comma18. as u_tkt
	from mst_tkt1;
quit;

proc sql;
	create table docstatuscode as
	select docstatuscode,count(*) format comma18. as Total
	from  mst_tkt1
	group by docstatuscode;
quit;

proc transpose data= docstatuscode out= docstatuscode1 (drop= _NAME_);
	id docstatuscode;
	by;
	var Total;
run;

proc sql;
	create table ftn as
	select count(*) format comma18. as indentificados
	from contact_ftn;
quit;

proc sql;
	create table base as
	select base,
		   count(*) format comma18. as Total
	from contact_ftn
	group by base;
quit;

proc transpose data= base out= base1 (drop= _NAME_);
	id base;
	by;
	var Total;
run;

proc sql;
	create table ftn2 as
	select count(*) format comma18. as ftn2
	from contact_ftn1
	where ftn2 is not null;
quit;

proc sql;
	create table totalok as
	select count(*) format comma18. as nores
	from contact_ftn1;
quit;

proc sql;
	create table baseok as
	select count(*) format comma18. as totaldef
	from contact_ftnOK;
quit;

/*-----------------------------------------------------------------------------------------------*/
data Cifras;
	merge fechaactual vuelantotales docstatuscode1 ftn
	base1
	ftn2 totalok baseok;
run;

proc sql;
	insert into salida.val_cifras_5dys
	select *
	from Cifras;
quit;

proc sort data= salida.val_cifras_5dys;
	by descending Fecha;
run;

/*--------------- Termino de Proceso ------------------------------------------------------------*/
filename outbox email from= &FromEmail.
	to= (&email_list.)
	subject= "DONE FTN Autollenado 5DYS"
	type= "text/html";
data _null_;
	file outbox;
run;

*--------------- Medir tiempo de ejecuci�n ------------------------------------------------------;
%let endTime= %sysfunc(datetime(),DATETIME16.);
data _null_;
	duracion = intck('minutes',"&startTime."dt,"&endTime."dt);
	call symputx('TiempoEjecucion',duracion);
run;

%put NOTE: Finaliza ejecuci�n 5DYS &endTime.;
%put NOTE: Tiempo de ejecuci�n 5DYS &TiempoEjecucion. minutos;
