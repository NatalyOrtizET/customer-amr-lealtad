select count(*)
from ldz_cust_eng.ldz_dm_golden_record
where balance > 0
    and age > 18;