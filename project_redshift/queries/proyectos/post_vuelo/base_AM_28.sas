options SORTSIZE=32G CPUCOUNT=4 memsize=32gb;

libname tres '/sasuser/sasdata1/003.CLEANING';
libname cuatro '/sasuser/sasdata1/004.MASTERS';
libname cdb '/sasuser/sasdata1/005.CUSTOMER360';
libname cat '/sasuser/sasdata1/007.CATALOGUES';
libname svoc '/sasuser/sasdata1/008.SVOC/ITERATION_2/01.DELTAS';
/*libname kat '/home/khernandezso';*/
libname sfc  '/sasuser/sasdata1/014.SALES_FORCE';
libname CRM_SHRD '/sasuser/data/CRM';

libname oraplm odbc DATASRC=OracleAWS SCHEMA=BIZINT_SAS  USER=bizint_sas
PASSWORD="{SAS002}ADC12712283982A944A2FB69278F48361EF42022268C7AD9" preserve_col_names=yes;

%let NoSaveTime = 1;
%include '/sasuser/sasdata1/001.SCRIPTS/FW_Main.sas';


options emailsys=smtp emailauthprotocol=login emailackwait=150
emailhost=("smtp.sendgrid.net" port=465 userid="apikey" SSL pwd="{SAS002}462AA44E154A79951A51DA3113878076455DD7443CE88FF3343B980C15375FB756A6ADB414D066FB59C1D3BA106441723B28D2DC033201DB0D9AAF41248AB82B23506383197BA1592681338C27F164A2494F9C94285A414D035F1AED074353AB");

/* Configuraci�n del correo */
filename mail email
         from=('SAS Notification MDM <sasnotificationmdmpd@aeromexico.com>')
         to=('jgonzalezr@aeromexico.com' 'vhgomez@aeromexico.com')
/*         attach=("&source_file2." ct="application/msexcel" ext="xlsx")*/
/*         attach=("&source_file1." ct="application/msexcel" ext="csv")*/
         encoding="utf-8"
         ct="text/html"
         subject="INCIO Base Pnetración AMR AM ";

/* Contenido del correo */
data _null_;
    file mail;
    put '<html><body>';
    put 'Hola,';
    put '

Espero que estés pasando un buen día. Te escribo para compartirte que se actualizó la base de Penetración AMR de AM.';
    put '

Saludos, KHS.';
    put '</body></html>';
run;


 /* CÃ¡lculo de fechas a considerar */
 DATA _NULL_;
  V1=INTNX('dtday',datetime(),-275,'same'); /*cambiar aqui a dos meses 'dtmonth',datetime(),-2*/
  V2=INTNX('day',today(),-275,'same');
  V3=INTNX('dtday',datetime(),-275,'same');

  CALL SYMPUTX('fec1',PUT(V1,datetime20.));
  CALL SYMPUTX('fec2',PUT(datetime(),datetime20.));
  CALL SYMPUTX('fec3',PUT(V2,date9.));
  CALL SYMPUTX('fec4',PUT(v3,datetime20.));

 RUN;

 %PUT &fec1.;
 %PUT &fec2.;
 %PUT &fec3.;
 %PUT &fec4.;


 %let c_tktdoc   = %sysfunc(cat(clean.,c_p_tktdocument));
 LIBNAME clean '/sasuser/sasdata1/003.CLEANING';
 LIBNAME masters '/sasuser/sasdata1/004.MASTERS';
 %let ressuspensedo  = %sysfunc(cat(masters.,ressuptktpax));
 data base_tktdoc;
  set &c_tktdoc. (keep= key  pnrcreatedate primarydocnbr basefareamt basefarecurrcode docissueaaaiatanbr oacstationnbr doctypecode
       vendorname docstatuscode docissuedate AddlExchgTktData
      rename=( docissueaaaiatanbr=docissueaaaiatanbr_  oacstationnbr=oacstationnbr_)
      where=(vendorname='AEROMEXICO' and docstatuscode<>'V' and AddlExchgTktData is  null
        and pnrcreatedate>= "&fec4."dt      ));
  format iata best11.;
  format docissueaaaiatanbr $10.;
     format oacstationnbr $10.;

   if docissueaaaiatanbr_='00000000' then docissueaaaiatanbr=''; else docissueaaaiatanbr=docissueaaaiatanbr_;
      if oacstationnbr_='00000000' then oacstationnbr=''; else oacstationnbr=oacstationnbr_;
   iata=coalesce(oacstationnbr,docissueaaaiatanbr);

  drop docissueaaaiatanbr_ oacstationnbr_ vendorname  AddlExchgTktData;
 run;


proc sql;
create table basepayment as
select a.*,
    b.pnrkey,
    case
        upcase(a.basefarecurrcode)
        when 'AED' then a.basefareamt * 0.272
        when 'ARS' then a.basefareamt * 0.0008
        when 'AUD' then a.basefareamt * 0.6519
        when 'BRL' then a.basefareamt * 0.1893
        when 'CAD' then a.basefareamt * 0.7312
        when 'CHF' then a.basefareamt * 1.2545
        when 'CLP' then a.basefareamt * 0.001
        when 'CNY' then a.basefareamt * 0.1394
        when 'COP' then a.basefareamt * 0.00026
        when 'CRC' then a.basefareamt * 0.0019
        when 'CZK' then a.basefareamt * 0.041
        when 'DKK' then a.basefareamt * 0.148
        when 'DOP' then a.basefareamt * 0.0176
        when 'EGP' then a.basefareamt * 0.032
        when 'EUR' then a.basefareamt * 1.1706
        when 'GBP' then a.basefareamt * 1.3496
        when 'GTQ' then a.basefareamt * 0.13
        when 'HKD' then a.basefareamt * 0.1274
        when 'HNL' then a.basefareamt * 0.04
        when 'HUF' then a.basefareamt * 0.0034
        when 'IDR' then a.basefareamt * 0.00007
        when 'JPY' then a.basefareamt * 0.006783
        when 'KRW' then a.basefareamt * 0.00068
        when 'MXN' then a.basefareamt * 0.05356
        when 'MYR' then a.basefareamt * 0.22
        when 'NIO' then a.basefareamt * 0.027
        when 'NOK' then a.basefareamt * 0.094
        when 'NZD' then a.basefareamt * 0.5955
        when 'PEN' then a.basefareamt * 0.28
        when 'PHP' then a.basefareamt * 0.01753
        when 'PLN' then a.basefareamt * 0.22
        when 'RSD' then a.basefareamt * 0.0092
        when 'SAR' then a.basefareamt * 0.266
        when 'SEK' then a.basefareamt * 0.086
        when 'SGD' then a.basefareamt * 0.7806
        when 'THB' then a.basefareamt * 0.027
        when 'TRY' then a.basefareamt * 0.036
        when 'TWD' then a.basefareamt * 0.032
        when 'USD' then a.basefareamt
        when 'UYU' then a.basefareamt * 0.025
        when 'ZAR' then a.basefareamt * 0.0536
        else 0
    end as basefareamt_peso,
    case
        when a.iata is not null then a.iata
        else . 
    end as iata,
    catt(a.key, a.iata) as key_iata,
    b.pnrpassengerseqid
from base_tktdoc a
    left join &ressuspensedo. b on a.key = catt(
        put(datepart(b.pnrcreatedate), yymmddn8.),
        b.pnrlocatorid,
        b.primarydocnbr
    )
where pnrkey is not null
    and AddlExchgTktData is null
    and a.doctypecode in ('TKT');
quit;
proc sort data = basepayment nodupkey;
by key_iata;
run;
proc sql;
create table basepayment2 as
select sum(basefareamt_peso) as basefareamt_peso,
    pnrkey
from basepayment
group by pnrkey;
quit;
/* Todos los que volaron/reservaron */
proc sql;
create table tab1 as
select pnrkey,
    pnrlocatorid,
    paxpnrorigin,
    paxpnrdest,
    servicestartdate
from tres.c_p_acspaxflight
where pnrkey ne ""
    and OnBrdInd = "Y"
    and PaxOutbBookedClass ne "V"
    and servicestartdate BETWEEN "&fec1."dt AND "&fec2."dt;
quit;
proc sql;
create table tab2 as
select t.*,
    c.uniid
from tab1 as t
    inner join cdb.C_UNIID_PNR as c on c.pnrkey = t.pnrkey
where c.pnrcreatedate >= "&fec3."d
    /*Por que en pnrcreatedate es menos al 05 de nov del 2023*/
    and c.uniid ne .
order by c.pnrcreatedate;
quit;


 /*******************************************************************************************************************************/
 /*******************************************************************************************************************************/
 /*Filtros de contactabilidad */
 /*Compararlos en 360*/

 proc sql;
 create table uniids as
 select uniid, dateofbirth, age, r_email from cdb.customer360_daily
 where uniid in (select uniid from tab2 );
 quit;


 proc sort data=uniids (where=(r_email is not null)) out=uniids_2 nodupkey; by r_email  ; run;


 /*BOUNCES Y UNSUBS*/

 proc sql;
 create table bcn as select b_emailaddress,count(*) from sfc.c_bounces
 where b_bouncecategory='Hard bounce'
 group by b_emailaddress
 ;
 quit;

 proc sql;
 create table unsubs as select u_emailaddress,count(*) from sfc.c_unsubs
 group by u_emailaddress
 ;
 quit;

 proc sql;
 create table unbdt as select ud_email,count(*) from sfc.c_unsubsdata
 group by ud_email
 ;
 quit;

 proc sql;
 create table boun_unsubs_email as select distinct
  a.*
 ,case
   when c.b_emailaddress ne '' then 'bcn'
  when d.u_emailaddress ne '' then 'unbs'
  when e.ud_email ne '' then 'unbsdt'
 else 'nada' end as no_valido2
 from uniids_2 a
 left join bcn c
 on a.r_email=c.b_emailaddress
 left join unsubs d
 on a.r_email=d.u_emailaddress
 left join unbdt e
 on a.r_email=e.ud_email
 ;
 quit;

 /*Blacklist*/

 proc sql;
 create table base_arco as
 select a.*
 ,case
  when a.r_email=c.emailfreq then 'arco'
  when a.r_email=d.emailrec then 'arco'
  when a.r_email=e.email1 then 'arco'
  when a.r_email=f.email2 then 'arco'
  when a.age<18 then 'menor'
  when a.age>=100 then 'mayor de 100'
 else 'nada' end as no_valido_pre
 from boun_unsubs_email a
 left join cat.blklist c
 on a.r_email=c.emailfreq
 left join cat.blklist d
 on a.r_email=d.emailrec
 left join cat.blklist e
 on a.r_email=e.email1
 left join cat.blklist f
 on a.r_email=f.email2
 ;
 quit;
 /*Selecciona registros contactables*/

 proc sql;
 create table contactos_novalidos as
 select uniid  from base_arco
 where no_valido2 ne 'nada' and no_valido_pre ne 'nada';
 quit;



 /* ValidaciÃ³n de socios AM */
 proc sql;
  create table clientes_am as
  select sf.uniid, sf.firstname, sf.emailfreq, sf.languagedesc, sf.ftn1
 /* select **/
  from svoc.svoc360_daily as sf
  where ftn1 is null
 and uniid not in (select uniid from contactos_novalidos)
  ;
 quit;


/* InformaciÃ³n de los socios */
proc sql;
create table no_socios as
select *,
    INTNX("MONTH", datepart(servicestartdate), 0, 'same') as fecha_exp,   /*calcula la fecha 2 meses despues */
    intck('day', datepart(servicestartdate), today(), 'c') as dias_retraso    /**calcula la fecha desde el servicestartdate hasta la actual */
from tab2
where uniid in (
        select uniid
        from clientes_am
    )
order by uniid,
    servicestartdate desc,
    pnrlocatorid;
quit;
/* Pegado del boleto del socios */
proc sql;
create table tab1  as
select distinct n.*,
    t.primarydocnbr,
    d.docissuedate,
	t.classofservice,
    intck('day', today(), fecha_exp, 'c') as dias_faltantes
from no_socios as n
    left join CUATRO.m_tktcoupon_daily as t on t.pnrkey = n.pnrkey
	 left join base_tktdoc as d on t.primarydocnbr = d.primarydocnbr
where t.vcrcreatedate >= "&fec4."dt
    and t.frequenttravelernbr ne ""
    and couponstatus in ('OK', 'USED')
    and t.primarydocnbr ne ""
    and t.primarydocnbr like '139%'
    and t.doctypecode = 'TKT'
    and t.docstatuscode in ('A', 'X')
    and t.classofservice in ('J','C','D','I','W','Y','B','M','K','H','L','T','U','Q','E','N','R','V')
    and NOT (
        year(datepart(d.docissuedate)) >= 2026
        and t.classofservice = 'V'
    )
order by uniid,
    servicestartdate desc,
    pnrlocatorid;
quit;
proc sql;
create table tab1 as
select *
from tab1
    /* where primarydocnbr not in (select distinct ticket_number from oraplm.boletos_amr_2024)*/
where primarydocnbr not in (
        select distinct ticket_number
        from oraplm.exclusiones
        where tipo = "BOL"
    )
    and pnrlocatorid not in (
        select distinct ticket_number
        from oraplm.exclusiones
        where tipo = "PNR"
    );
;
quit;
/*proc print data=oraplm.exclusiones (obs=10);run;*/
/*proc print data=oraplm.catalogo_puntos (obs=10);run;*/
/* Pagado de datops de catÃ¡logo */
/* Pegado de nombre por IATA */
/* Pegado de cantidad de puntos*/
proc sql;
create table tab2 as
select a.*,
    round(basefareamt_peso * 8) as puntos,
    b.ciudad_origen,
    b.ciudad_destino
from tab1 as a
    left join cat.catalogo_puntos3 as b on (
        a.paxpnrorigin = b.origen
        and a.paxpnrdest = b.destino
    )
    inner join basepayment2 as c 
on (a.pnrkey = c.pnrkey)
where dias_retraso > 0
    and basefareamt_peso > 0;
quit;
proc sql;
create table tab1 as
select *
from tab2
where ciudad_origen ne ""
order by uniid,
    servicestartdate asc,
    pnrlocatorid;
quit;
/* DivisiÃ³n de la base por vuelo */
data tab2;
set tab1;
count + 1;
by uniid;
if first.uniid then count = 1;
run;
/* InformaciÃ³n general / Conteo de segmentos / MÃ­nimo de dÃ­as faltantes / suma de puntos */
proc sql;
create table generales as
select uniid,
    count(uniid) as segmentos,
    max(dias_retraso) as min_faltantes,
    sum(puntos) as puntos_minimos
from tab2
group by uniid;
quit;
/* DivisÃ³n por vuelos */
proc sql;
create table vuelo1 as
select *
from tab2
where count = 1;
quit;
proc sql;
create table vuelo2 as
select *
from tab2
where count = 2;
quit;
proc sql;
create table vuelo3 as
select *
from tab2
where count = 3;
quit;
proc sql;
create table vuelo4 as
select *
from tab2
where count = 4;
quit;
proc sql;
create table vuelo5 as
select *
from tab2
where count = 5;
quit;
/* ConformaciÃ³n de la base */
/*Cliente Ãºnicos */
proc sql;
create table unicos as
select distinct uniid
from tab2;
quit;
proc sql;
create table tab1 as
select u.uniid,
    g.segmentos,
    g.min_Faltantes,
    g.puntos_minimos
from unicos as u
    left join generales as g on (u.uniid = g.uniid);
quit;
proc sql;
create table tab3 as
select t.*,
    a.paxpnrorigin as iata_origen_1, a.paxpnrdest as iata_destino_1, a.pnrlocatorid as pnr_1, a.primarydocnbr as ticket_1, datepart(a.servicestartdate) as fecha_1 format DDMMYY10., a.ciudad_origen as origen_1, a.ciudad_destino as destino_1,
	b.paxpnrorigin as iata_origen_2, b.paxpnrdest as iata_destino_2, b.pnrlocatorid as pnr_2, b.primarydocnbr as ticket_2, datepart(b.servicestartdate) as fecha_2 format DDMMYY10., b.ciudad_origen as origen_2, b.ciudad_destino as destino_2,
	c.paxpnrorigin as iata_origen_3, c.paxpnrdest as iata_destino_3, c.pnrlocatorid as pnr_3, c.primarydocnbr as ticket_3, datepart(c.servicestartdate) as fecha_3 format DDMMYY10., c.ciudad_origen as origen_3, c.ciudad_destino as destino_3,
	d.paxpnrorigin as iata_origen_4, d.paxpnrdest as iata_destino_4, d.pnrlocatorid as pnr_4, d.primarydocnbr as ticket_4, datepart(d.servicestartdate) as fecha_4 format DDMMYY10., d.ciudad_origen as origen_4, d.ciudad_destino as destino_4,
	e.paxpnrorigin as iata_origen_5, e.paxpnrdest as iata_destino_5, e.pnrlocatorid as pnr_5, e.primarydocnbr as ticket_5, datepart(e.servicestartdate) as fecha_5 format DDMMYY10., e.ciudad_origen as origen_5, e.ciudad_destino as destino_5
from tab1 as t
    left join generales as g on (t.uniid = g.uniid)
    left join vuelo1 as a on (t.uniid = a.uniid)
    left join vuelo2 as b on (t.uniid = b.uniid)
    left join vuelo3 as c on (t.uniid = c.uniid)
    left join vuelo4 as d on (t.uniid = d.uniid)
    left join vuelo5 as e on (t.uniid = e.uniid);
quit;
data tab3;
set tab3;
length urgencia $15.;
if 275 - min_Faltantes >= 181 then urgencia = "Relajado 2";
else if 275 - min_Faltantes <= 180
and 275 - min_Faltantes >= 91 then urgencia = "Relajado 1";
else if 275 - min_Faltantes <= 90
and 275 - min_Faltantes >= 31 then urgencia = "En Tiempo";
else if 275 - min_Faltantes <= 30
and 275 - min_Faltantes >= 0 then urgencia = "Urgente";
min_faltantes = 275 - min_faltantes;
/* if min_Faltantes >= 127 then urgencia="Relajado 1";
 else if min_Faltantes <= 126 and min_Faltantes >=86 then urgencia="Relajado 2";
 else if min_Faltantes <=85 and  min_Faltantes >=46 then urgencia="En tiempo";
 else if min_Faltantes <=45 and  min_Faltantes >=2 then urgencia="Urgente";
 else if min_Faltantes =1 then urgencia="SMS";*/
run;
proc sql;
create table tab4 as
select a.*,
    b.firstname,
    b.emailfreq,
    b.languagedesc
from tab3 as a
    left join clientes_am as b on a.uniid = b.uniid;
quit;
/* Va para sftp */
proc sql;
create table final as
select compress(upcase(emailfreq), ' ') as email,
    firstname,
    languagedesc,
    urgencia,
    min_Faltantes as min_day_diff,
    round(puntos_minimos) as points_Acc,
    segmentos,
    pnr_1, ticket_1, fecha_1, origen_1, destino_1, iata_origen_1, iata_destino_1,
	pnr_2, ticket_2, fecha_2, origen_2, destino_2, iata_origen_2, iata_destino_2,
	pnr_3, ticket_3, fecha_3, origen_3, destino_3, iata_origen_3, iata_destino_3,
	pnr_4, ticket_4, fecha_4, origen_4, destino_4, iata_origen_4, iata_destino_4,
	pnr_5, ticket_5, fecha_5, origen_5, destino_5, iata_origen_5, iata_destino_5,
    segmentos - 1 AS segmentos_1
from tab4
where emailfreq ne ""
    /*and urgencia ne "Menor"*/
    and urgencia not in ('Menor', 'SMS')
    and emailfreq not like "%@aeromexico.com"
    and emailfreq not like "%@AEROMEXICO.COM";
quit;
data pntrcnAMR_AM;
set final;
format fecha_1 fecha_2 fecha_3 fecha_4 fecha_5 ddmmyys10.;
run;
/*330,030*/
DATA a (KEEP = MEMBERSHIP_NUMBER EMAIL);
SET CRM_SHRD.DM_MEMBER_ENROLLMENT;
EMAIL = UPCASE(EMAIL);
RUN;
proc sql;
create table pntrcnAMR_AM as
select *
from pntrcnAMR_AM
where upcase(EMAIL) not in (
        Select EMAIL
        from a
    );
quit;
/*69572 de 76040*/

%let fecha_hoy          =       %sysfunc(today(), yymmddn8.);

proc export data= pntrcnAMR_AM /*"/sasuser/015.DATA_REQUEST/002.DB/013.BASES_C/Penetracion_AM/pntrcnAMR_AM_&fecha_hoy..csv"*//*"/home/khernandezso/pntrcnAMR_AM_&fecha_hoy..csv"*/
      outfile="/sasuser/sasdata1/015.DATA_REQUEST/002.DB/013.BASES_C/Penetracion_AM/PntrcnAMR_AM_&fecha_hoy..csv"
      dbms=csv
      replace;
  run;

%let dep = %unquote(%str(%')/sasuser/sasdata1/015.DATA_REQUEST/002.DB/013.BASES_C/Penetracion_AM/PntrcnAMR_AM_&fecha_hoy..csv%str(%'));
%SFTPput(MKTCLOUD,&dep.,/Import/AMR_Penetration);

options emailsys=smtp emailauthprotocol=login emailackwait=150
emailhost=("smtp.sendgrid.net" port=465 userid="apikey" SSL pwd="{SAS002}462AA44E154A79951A51DA3113878076455DD7443CE88FF3343B980C15375FB756A6ADB414D066FB59C1D3BA106441723B28D2DC033201DB0D9AAF41248AB82B23506383197BA1592681338C27F164A2494F9C94285A414D035F1AED074353AB");

/* Configuraci�n del correo */
filename mail email
         from=('SAS Notification MDM <sasnotificationmdmpd@aeromexico.com>')
         to=('jgonzalezr@aeromexico.com' 'vhgomez@aeromexico.com')
/*         attach=("&source_file2." ct="application/msexcel" ext="xlsx")*/
/*         attach=("&source_file1." ct="application/msexcel" ext="csv")*/
         encoding="utf-8"
         ct="text/html"
         subject="FIN Base Pnetración AMR AM ";

/* Contenido del correo */
data _null_;
    file mail;
    put '<html><body>';
    put 'Hola,';
    put '<br><br>Espero que estés pasando un buen día. Te escribo para compartirte que se actualizó la base de Penetración AMR de AM.';
    put '<br><br>Saludos, KHS.';
    put '</body></html>';
run;
