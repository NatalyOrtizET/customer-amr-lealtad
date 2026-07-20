proc sql;
  connect to odbc as rs (DATASRC="Amazon Redshift 1_4 64" USER='rs_ce_etl_usr' pwd='Kld5h9qDfO');
  create table DB_MALETAS as
  select * from connection to rs
  (
    with COUPON as (
      select 
        pnrlocatorid,
        pnrcreatedate::date,
        primarydocnbr,
        servicestartcity, 
        serviceendcity,
        servicestartdate::date,
        frequenttravelernbr, 
        vendorcode
      from ldz_cust_eng.sabre_tkt_coupon_cleaning
      where servicestartdate > CURRENT_DATE
        and servicestartdate <= DATEADD(month, 11, CURRENT_DATE)
    ),
    TICKET as (
      select 
        dt_pnrcreatedate, 
        txt_pnrlocatorid, 
        txt_primarydocnbr,
        txt_customerfullname,
        txt_pnrkey_id 
      from mdz_cust_eng.mdz_masters_ressuptktpax_tr
      where txt_doctypecode = 'TKT'
        and txt_docstatuscode in ('A', 'E')
    ),
    UNIID as (
      select 
        txt_pnrlocatorid,
        txt_pnrkey_id,
        dt_pnrcreatedate,
        num_uniid
      from mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr
    ),
    uni_tick as (
      select 
        c.pnrlocatorid,
        c.pnrcreatedate::date,
        c.primarydocnbr,
        c.servicestartcity, 
        c.serviceendcity,
        c.servicestartdate::date,
        c.frequenttravelernbr, 
        c.vendorcode,
        t.txt_customerfullname,
        t.txt_pnrkey_id,
        u.num_uniid
      from COUPON c
      inner join TICKET t 
        on c.pnrlocatorid = t.txt_pnrlocatorid
        and c.pnrcreatedate::date = t.dt_pnrcreatedate
        and c.primarydocnbr = t.txt_primarydocnbr
      inner join UNIID u 
        on t.txt_pnrkey_id = u.txt_pnrkey_id
    ),
    customer as (
      select 
        ut.*, 
        c360.txt_ftn1 
      from uni_tick ut
      inner join mdz_cust_eng.mdz_cdb_customer360_tr_full c360
        on ut.num_uniid = c360.num_uniid_id
    )
    select distinct 
      txt_ftn1 as membership_number 
    from customer
    where txt_ftn1 is not null
  );
  disconnect from rs;
quit;

proc sql;
  connect to odbc as rs (DATASRC="Amazon Redshift 1_4 64" USER='rs_ce_etl_usr' pwd='Kld5h9qDfO');
  create table DB_MALETAS_2 as
  select * from connection to rs
  (
    with COUPON as (
      select 
        pnrlocatorid,
        pnrcreatedate::date,
        primarydocnbr,
        servicestartcity, 
        serviceendcity,
        servicestartdate::date,
        frequenttravelernbr, 
        vendorcode
      from ldz_cust_eng.sabre_tkt_coupon_cleaning
      where servicestartdate > CURRENT_DATE
        and servicestartdate <= DATEADD(month, 11, CURRENT_DATE)
    ),
    TICKET as (
      select 
        dt_pnrcreatedate, 
        txt_pnrlocatorid, 
        txt_primarydocnbr,
        txt_customerfullname,
        txt_pnrkey_id 
      from mdz_cust_eng.mdz_masters_ressuptktpax_tr
      where txt_doctypecode = 'TKT'
        and txt_docstatuscode in ('A', 'E')
    ),
    UNIID as (
      select 
        txt_pnrlocatorid,
        txt_pnrkey_id,
        dt_pnrcreatedate,
        num_uniid
      from mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr
    ),
    uni_tick as (
      select 
        c.pnrlocatorid,
        c.pnrcreatedate::date,
        c.primarydocnbr,
        c.servicestartcity, 
        c.serviceendcity,
        c.servicestartdate::date,
        c.frequenttravelernbr, 
        c.vendorcode,
        t.txt_customerfullname,
        t.txt_pnrkey_id,
        u.num_uniid
      from COUPON c
      inner join TICKET t 
        on c.pnrlocatorid = t.txt_pnrlocatorid
        and c.pnrcreatedate::date = t.dt_pnrcreatedate
        and c.primarydocnbr = t.txt_primarydocnbr
      inner join UNIID u 
        on t.txt_pnrkey_id = u.txt_pnrkey_id
    ),
    customer as (
      select 
        ut.*, 
        c360.txt_ftn1 
      from uni_tick ut
      inner join mdz_cust_eng.mdz_cdb_customer360_tr_full c360
        on ut.num_uniid = c360.num_uniid_id
    )
    select distinct 
      LPAD(frequenttravelernbr::VARCHAR, 11,'0')  as membership_number 
    from customer
    where frequenttravelernbr is not null
	and vendorcode = 'AM'
  );
  disconnect from rs;
quit;

proc sql; 
create table flight_fut as
select * from DEPURACION_FLAGS
where (membership_number in ( select membership_number from DB_MALETAS)
or membership_number in ( select membership_number from DB_MALETAS_2));
quit;
