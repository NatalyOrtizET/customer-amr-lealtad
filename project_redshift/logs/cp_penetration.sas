libname mst  '/sasuser/sasdata1/004.MASTERS';
libname cl   '/sasuser/sasdata1/003.CLEANING';
libname c360 '/sasuser/sasdata1/005.CUSTOMER360';
libname mc   '/sasuser/sasdata1/015.DATA_REQUEST/002.DB/003.CLIENTES_MC/05.CP_PENETRATION';

%let NoSaveTime = 1;
%include '/sasuser/sasdata1/001.SCRIPTS/FW_Main.sas';

%let hoy=%sysfunc(today(),yymmddn8.);
%let baseClientes_D=%sysfunc(cats(mc.,AMRewards_,&hoy.));

data mst_tkt;
set mst.m_tktcoupon_daily;
fecha=today();format fecha date9.;
fecha2=intnx('month',fecha,3,'same');format fecha2 yymmdd10.;
startdate=datepart(servicestartdate); format startdate yymmdd10.;
if doctypecode='TKT' and docstatuscode in ('A','X') and fecha<datepart(servicestartdate)<=fecha2;
sdate=datepart(servicestartdate); format startdate date9.;
hoy_=today(); format hoy_ date9.;
gw=intck('day',hoy_,sdate);f
run;

proc sql;
create table ftn_a as select 
  a.uniid
 ,a.pnrkey
 ,b.pnrlocatorid
 ,b.servicestartcity
 ,b.serviceendcity
 ,b.gw
 ,c.frequenttravelernbr
 ,min(b.startdate) as mindate format yymmdd10.
  from c360.uniid_daily a
 left join mst_tkt b
 on a.pnrkey=b.pnrkey
 left join cl.c_p_respassengerft c
 on a.pnrkey=c.pnrkey
 
 where b.startdate ne . 
group by 
  a.uniid
 ,a.pnrkey
 ,b.pnrlocatorid
 ,b.servicestartcity
 ,b.serviceendcity
 ,b.gw
 ,c.frequenttravelernbr
  ;
 quit;


proc sort data=ftn_a; by uniid mindate; run;

proc sort data=ftn_a out=ftn_b nodupkeys; by uniid ; run;


proc sql ;
create table contact_ftn as select

 a.uniid
,a.pnrlocatorid as pnr
,a.servicestartcity
,a.serviceendcity
,a.gw
,a.mindate
,a.frequenttravelernbr
,b.*
,case 
 
 when a.frequenttravelernbr ne '' then 'FTN'
 when b.ftn1='' and a.frequenttravelernbr = '' and b.topamx='' and b.topstd='' then 'NoSoc'
 when b.ftn1 ne '' and a.frequenttravelernbr = '' and b.topamx='' and b.topstd='' then 'FTNnoRes'
 when frequenttravelernbr = '' and b.topamx ne '' or b.topstd ne '' then 'COBnoRes'
 else 'OTRO' end as base

,case
 when length(trim(left(firstname)))>1
    and r_email NE ''
	and r_email_source in ('cp','dir')
    and optin2='TRUE'
    and customercategory not in ('SoloReserva')
    and dateofbirth NE . and minor = 0 
    and exclusion not in ('BLA', 'NAME')
    and exc_country=0
    and length(trim(left(lastname)))>1
	then 1 else 0 end as contactable

from ftn_b a
left join c360.customer360_daily b
on a.uniid=b.uniid

;
quit;

data baseClientes_D;
set contact_ftn;
if contactable=1 and base not in('FTN') and email ne '';
run;

proc freq data=baseClientes_D; table base; run;

data baseClientes_D_;
	set baseClientes_D;
	format customercategory2 $15.;
	format customercategory2_orig $15.;
	format CobrandedType $9.;
	AMEXCobranded 		= ifc(AMEXCobranded = '','NA',AMEXCobranded);
	SantanderCobranded 	= ifc(SantanderCobranded = '','NA',SantanderCobranded);
	FrequentFlyerTier	= ifc(FrequentFlyerTier = '','NA',FrequentFlyerTier);
	rfmcategory			= ifc(rfmcategory = '','NA',rfmcategory);
	CobrandedType 		= ifc(AMEXCobranded='NA' and SantanderCobranded='NA' and FrequentFlyerTier='NA','NCB',
							ifc(AMEXCobranded='NA' and SantanderCobranded='NA' and FrequentFlyerTier NE 'NA','PRE',
								ifc(AMEXCobranded='GREEN' and SantanderCobranded in ('CLASICA','NA'),'AME',
									ifc(AMEXCobranded='GOLD' and SantanderCobranded in ('CLASICA','NA','PLATINUM'),'AME',
										ifc(AMEXCobranded='PLATINUM' and SantanderCobranded in ('CLASICA','NA','PLATINUM','INFINITE'),'AME',
											ifc(AMEXCobranded='GREEN' and SantanderCobranded in ('PLATINUM','INFINITE'),'SAN',
												ifc(AMEXCobranded='GOLD' and SantanderCobranded in ('INFINITE'),'SAN',
													ifc(SantanderCobranded NE 'NA' and AMEXCobranded='NA','SAN','Revisar'))))))));
	optin				= ifc(optin='','TRUE',optin);
	
	hoy_=today(); format hoy_ date9.;
	if datelastflight ne . and datelastflight < intnx('day',hoy_,-1275,'same') then customercategory2='InactiveM42';
		else customercategory2=customercategory;
	
	if datelastflight ne . and datelastflight < intnx('day',hoy_,-1095,'same') then customercategory2_orig='InactiveM36';
		else customercategory2_orig=customercategory_orig;	
	
     FligthDate=mindate;format FligthDate ddmmyy10.;


run;

data clientes_envio_D;
	retain uniid Email FirstName LastName GenderCode age Country Nationality gw base  
           pnr servicestartcity	serviceendcity middlename secondlastname 
           dateofbirth languagedesc tier1 topamx topstd rfmcategory; 
	set baseClientes_D_ ;
keep uniid Email FirstName LastName GenderCode age Country Nationality gw base  
           pnr servicestartcity	serviceendcity middlename secondlastname 
           dateofbirth languagedesc tier1 topamx topstd rfmcategory;
run;

proc sql;
create table clientes_envio_D as 
select Email, FirstName, LastName, GenderCode, age, Country, Nationality, gw, base,  
           pnr, servicestartcity,	serviceendcity, middlename, secondlastname, 
           dateofbirth, languagedesc, tier1, topamx, topstd, rfmcategory, uniid
from clientes_envio_D;
quit; 

title 'base';
proc freq data=contact_ftn; table base*contactable; run;


%let ruta	=	%unquote(%str(%')/sasuser/sasdata1/015.DATA_REQUEST/002.DB/003.CLIENTES_MC/05.CP_PENETRATION/AMRewards_&hoy..csv%str(%'));

proc export data=clientes_envio_D
	outfile=&ruta.
	dbms=dlm
	replace;
	delimiter=',';
run;

%put &ruta.;

/* Env�o a Golden Window (BUGOLDENW) - TODO: Remover cuando migraci�n a BUPROMO est� completa */
%SFTPUpload(BUGOLDENW,&ruta.,/Import/ClubPremier_SNNumero);
/* Env�o simult�neo a Promociones (BUPROMO) */
%SFTPUpload(BUPROMO,&ruta.,/Import/GW/clubpremier_snnumero);
