--with mini_acs as (
/*25,127,041*/
/*  select distinct pnrlocatorid,
 pnrcreatedate,
 servicestartdate,
 paxpnrorigin,
 paxpnrdest,
 --right(upid, 3) as seq_id,
 respaxid as seq_id,
 flownclassofservice,
 nbrofbags,
 vendorcode, frequenttravelernbr
 from stg_sabre.cdd_acspaxflight ca
 where servicestartdate >= '2023-01-01'
 and servicestartdate < '2026-01-01'
 and onbrdind = 'Y'
 ),
 c_uniid as ( */
/*23,377,000*/
/*Obtencion de el uniid_id y el pnrkey*/
/* select b.num_uniid,
 a.*,
 b.txt_pnrkey_id
 from mini_acs as a
 inner join mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr as b on a.pnrlocatorid = b.txt_pnrlocatorid
 and a.pnrcreatedate = b.dt_pnrcreatedate
 and a.seq_id = num_pnrpassengerseqid
 ),
 customer as ( */
/* 6,959,863*/
/*obtencion de los socios Rewards*/
/* select a.*,
 txt_ftn1
 from c_uniid as a
 inner join mdz_cust_eng.mdz_cdb_customer360_tr_full as b on a.num_uniid = b.num_uniid_id
 where txt_ftn1 is not null
 ),
 masters_ress as ( */
/*6,905,052*/
/*Obtencion de los tickets*/
/*   select distinct a.*,
 b.txt_primarydocnbr,
 b.dt_docissuedate
 from customer as a
 inner join mdz_cust_eng.mdz_masters_ressuptktpax_tr as b on a.txt_pnrkey_id = b.txt_pnrkey_id
 and b.txt_doctypecode = 'TKT'
 and b.txt_docstatuscode in ('A', 'E')
 ),
 TDI as (
 select pnr,
 LPAD(CAST(cia AS VARCHAR), 3, '0') || CAST(formaserie AS VARCHAR) as ticket,
 datesale,
 cpn,
 valcpn,
 valcpn_rvn,
 currency,
 cdepart,
 carriva,
 fecuse,
 typeuse
 from stg_praxis.bi_int_rec30
 WHERE RCIN = 33
 AND TYPEUSE = 'I'
 AND FECUSE >= '2023-01-01'
 ),
 datos as(
 select num_uniid,
 pnrlocatorid,
 servicestartdate,
 paxpnrorigin,
 paxpnrdest,
 seq_id,
 txt_pnrkey_id,
 txt_ftn1,
 txt_primarydocnbr
 from masters_ress
 )
 select d.num_uniid,
 d.pnrlocatorid,
 d.servicestartdate,
 d.paxpnrorigin,
 d.paxpnrdest,
 d.seq_id,
 d.txt_pnrkey_id,
 d.txt_ftn1,
 d.txt_primarydocnbr,
 t.valcpn_rvn
 from datos d
 left join TDI t on t.ticket = d.txt_primarydocnbr*/

select distinct u.num_uniid,b.txt_pnrkey_id,
    b.txt_pnrlocatorid, b.dt_pnrcreatedate,
    a.servicestartdate as f_vuelo,
    a.paxpnrorigin as origen, a.paxpnrdest as destino,
    a.vendorcode, a.frequenttravelernbr as num_socio,
    b.txt_primarydocnbr as ticket,
    --b.txt_customerfullname
    e.editcode,
    r.valcpn_rvn
from mdz_cust_eng.mdz_masters_ressuptktpax_tr b
    inner join mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr u on b.txt_pnrkey_id = u.txt_pnrkey_id
    and b.dt_pnrcreatedate = u.dt_pnrcreatedate
    and b.txt_doctypecode = 'TKT'
    and b.txt_docstatuscode in ('A', 'E')
    inner join stg_sabre.cdd_acspaxflight a on a.pnrlocatorid = b.txt_pnrlocatorid
    and a.pnrcreatedate = b.dt_pnrcreatedate
    and a.onbrdind = 'Y'
    left join stg_sabre.cdd_acspaxhistory e on a.pnrlocatorid = e.pnrlocatorid
    AND a.servicestartdate = e.schdservicestartdate
    AND a.paxpnrorigin = e.airlineorigairport
    AND a.paxpnrdest = e.airlinedestairport
    AND a.respaxid = e.paxid
    and e.editcode IN (
        'EL',
        'ELP',
        'DLS',
        'DLG',
        'DLP',
        'DLD',
        'LBS',
        'LBL',
        'LPT',
        'LPT',
        'LGP',
        'LGD'
    )
    inner join stg_praxis.bi_int_rec30 r on LPAD(cast(r.cia as VARCHAR), 3, '0') || cast(r.formaserie as VARCHAR) = txt_primarydocnbr
    and r.rcin = 33
    and r.typeuse = 'I'
    and fecuse >= '2023-01-01'
where a.servicestartdate >= '2023-01-01'
    and a.servicestartdate < '2026-01-01'