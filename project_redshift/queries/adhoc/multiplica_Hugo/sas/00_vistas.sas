/* ========== VISTAS CORTAS ========== */

libname VISTAS '/sasuser/data/CRM/Proyects_Repository/01_AUTOMATIZACION/VISTAS_HISTORICAS';

/* --------- Parámetros generales --------- */
%let FECHA = 01JAN2012;

/* --------- Comenta / descomenta según el caso de uso --------- */

/* Caso 2: Individual PMS */
%let PROGRAM = 'PMS';

/* Caso 3: Corporativo CMS */

/* --------- Macros para filtros de fechas --------- */
%let _FECHAS_  = (TRANSACTION_DATE >= "&FECHA."d);
%let _FECHAS2_ = (TRANSACTION_DATE >= "&FECHA."d AND ACTIVITY_DATE >= "&FECHA."d);

/* --------- Creación de datasets filtrados --------- */
data AIR_ACT;
    set VISTAS.AIR_ACT (where=(&_FECHAS2_ and PROGRAM_IND in (&PROGRAM)));
run;

data NAIR_ACT;
    set VISTAS.NAIR_ACT (where=(&_FECHAS2_ and PROGRAM_IND in (&PROGRAM)));
run;

data REWARDS_TXS;
    set VISTAS.REWARDS_TXS (where=(&_FECHAS_ and PROGRAM_IND in (&PROGRAM)));
run;

data PARTNERS;
    set VISTAS.PARTNERS;
run;
