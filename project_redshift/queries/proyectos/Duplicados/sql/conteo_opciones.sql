-- ============================================================
-- CONTEO DE OPCIONES PARA DECIDIR ESTRATEGIA DE BLOCKING
-- Ejecutar cada una por separado en Redshift
-- ============================================================

-- OPCION A (actual): primer_nombre + app_paterno + DOB
-- Resultado conocido: ~2.4M candidatos
SELECT 'OPCION_A' AS opcion,
       COUNT(*) AS total_candidatos,
       COUNT(DISTINCT id) AS total_grupos
FROM (
    WITH base AS (
        SELECT a.membership_number,
            SPLIT_PART(REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', ''), ' ', 1) AS primer_nombre,
            REGEXP_REPLACE(UPPER(SPLIT_PART(a.lastname, ' ', 1)), '[^A-ZÑ ]', '') AS app_paterno,
            CAST(a.dob AS DATE) AS dob
        FROM ldz_cust_eng.ldz_adq_names_ls a
    ),
    grupos AS (
        SELECT primer_nombre, app_paterno, dob,
               COUNT(*) AS conteo,
               ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC) AS id
        FROM base
        GROUP BY primer_nombre, app_paterno, dob
        HAVING COUNT(*) > 1
    )
    SELECT b.*, g.id, g.conteo
    FROM base b
    JOIN grupos g ON b.primer_nombre = g.primer_nombre
                  AND b.app_paterno = g.app_paterno
                  AND b.dob = g.dob
) x;


-- OPCION B: solo app_paterno + DOB (sin nombre)
SELECT 'OPCION_B' AS opcion,
       COUNT(*) AS total_candidatos,
       COUNT(DISTINCT id) AS total_grupos,
       MAX(conteo) AS grupo_mas_grande,
       AVG(conteo) AS promedio_por_grupo
FROM (
    WITH base AS (
        SELECT a.membership_number,
            REGEXP_REPLACE(UPPER(SPLIT_PART(a.lastname, ' ', 1)), '[^A-ZÑ ]', '') AS app_paterno,
            CAST(a.dob AS DATE) AS dob
        FROM ldz_cust_eng.ldz_adq_names_ls a
    ),
    grupos AS (
        SELECT app_paterno, dob,
               COUNT(*) AS conteo,
               ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC) AS id
        FROM base
        GROUP BY app_paterno, dob
        HAVING COUNT(*) > 1
    )
    SELECT b.*, g.id, g.conteo
    FROM base b
    JOIN grupos g ON b.app_paterno = g.app_paterno
                  AND b.dob = g.dob
) x;


-- OPCION D (segunda pasada): app_paterno + DOB
-- Solo socios con 2+ palabras en first_name que NO cayeron en pasada 1
-- (para estimar el volumen adicional)
SELECT 'OPCION_D_pasada2' AS opcion,
       COUNT(*) AS total_candidatos_adicionales
FROM (
    WITH base AS (
        SELECT a.membership_number,
            REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', '') AS nombre,
            SPLIT_PART(REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', ''), ' ', 1) AS primer_nombre,
            SPLIT_PART(REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', ''), ' ', 2) AS segundo_nombre,
            REGEXP_REPLACE(UPPER(SPLIT_PART(a.lastname, ' ', 1)), '[^A-ZÑ ]', '') AS app_paterno,
            CAST(a.dob AS DATE) AS dob
        FROM ldz_cust_eng.ldz_adq_names_ls a
        WHERE SPLIT_PART(REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', ''), ' ', 2) != ''
    ),
    -- Socios con 2+ palabras que podrían matchear por segundo nombre
    grupos_segundo AS (
        SELECT segundo_nombre, app_paterno, dob,
               COUNT(*) AS conteo
        FROM base
        GROUP BY segundo_nombre, app_paterno, dob
        HAVING COUNT(*) > 1
    )
    SELECT b.*
    FROM base b
    JOIN grupos_segundo g ON b.segundo_nombre = g.segundo_nombre
                          AND b.app_paterno = g.app_paterno
                          AND b.dob = g.dob
) x;
