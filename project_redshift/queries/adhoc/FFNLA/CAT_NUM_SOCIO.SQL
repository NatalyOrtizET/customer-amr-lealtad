SELECT
    num_uniid,
    MAX(CASE WHEN vendorcode = 'DL' THEN frequenttravelernbr END) AS DELTAS,
    MAX(CASE WHEN vendorcode = 'AM' THEN frequenttravelernbr END) AS AEROMEXICO,
    MAX(CASE WHEN vendorcode = 'LA' THEN frequenttravelernbr END) AS LATAM
FROM mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr uid
INNER JOIN stg_sabre.cdd_acspaxflight pxf
    ON uid.txt_pnrlocatorid = pxf.pnrlocatorid
    AND uid.dt_pnrcreatedate = pxf.pnrcreatedate
    AND uid.num_pnrpassengerseqid = pxf.respaxid
GROUP BY num_uniid;