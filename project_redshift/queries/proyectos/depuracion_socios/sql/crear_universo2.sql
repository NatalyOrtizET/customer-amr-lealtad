/* ==========================================================================
   CREAR TABLA TEMPORAL #depuracion_universo2
   Fuente: CSV socios_duplicados_act.csv
   
   Descripción: Carga los socios duplicados activos identificados previamente.
                La inserción de datos se realiza desde Python via COPY FROM STDIN
                (ver script: cargar_universo2.py).
   ========================================================================== */

DROP TABLE IF EXISTS #depuracion_universo2;
CREATE TEMP TABLE #depuracion_universo2 (
    grupo_id                INTEGER,
    membership_number       VARCHAR(20),
    id_duplicado            INTEGER,
    motivo                  VARCHAR(500),
    porcentaje_similitud    INTEGER,
    nombre                  VARCHAR(200),
    app_paterno             VARCHAR(200),
    app_materno             VARCHAR(200),
    dob                     DATE,
    email                   VARCHAR(300),
    building                VARCHAR(500),
    locality                VARCHAR(500),
    mobile_number           VARCHAR(50),
    home_number             VARCHAR(50),
    balance                 DECIMAL(18,2),
    join_date               DATE,
    status_cris             VARCHAR(10),
    grupo_duplicado_id      INTEGER
);
