-- PASADA 2: Blocking por segundo_nombre + app_paterno + DOB
-- Captura casos como "Juan Antonio Castro" vs "Antonio Castro"
-- Incluye socios con 1 palabra que coincida con el segundo nombre de otros

WITH todos_socios AS (
    SELECT a.membership_number,
        a.first_name,
        a.lastname,
        a.initials,
        a.email,
        UPPER(a.building) AS building,
        a.locality,
        a.home_country_code,
        a.statement_balance AS balance,
        CAST(a.join_date_ AS DATE) AS join_date,
        a.media_code,
        CAST(a.dob AS DATE) AS dob,
        a.status AS status_cris,
        REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', '') AS nombre,
        SPLIT_PART(REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', ''), ' ', 1) AS primer_nombre,
        SPLIT_PART(REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', ''), ' ', 2) AS segundo_nombre,
        REGEXP_REPLACE(UPPER(SPLIT_PART(a.lastname, ' ', 1)), '[^A-ZÑ ]', '') AS app_paterno,
        CASE 
            WHEN COALESCE(TRIM(a.initials), '') != ''
            THEN REGEXP_REPLACE(UPPER(a.initials), '[^A-ZÑ ]', '')
            WHEN SPLIT_PART(UPPER(a.lastname), ' ', 2) != ''
            THEN REGEXP_REPLACE(UPPER(SPLIT_PART(a.lastname, ' ', 2)), '[^A-ZÑ ]', '')
            ELSE ''
        END AS app_materno
    FROM ldz_cust_eng.ldz_adq_names_ls a
),
-- Paso 1: Encontrar segundo_nombres que coinciden con primer_nombres de otros socios
-- (mismo paterno + DOB)
grupos_cruzados AS (
    SELECT 
        s2.segundo_nombre AS nombre_comun,
        s2.app_paterno,
        s2.dob,
        COUNT(DISTINCT s2.membership_number) + COUNT(DISTINCT s1.membership_number) AS conteo_total,
        ROW_NUMBER() OVER (ORDER BY COUNT(DISTINCT s2.membership_number) DESC) AS id
    FROM todos_socios s2
    -- Socios con segundo nombre
    INNER JOIN todos_socios s1 
        ON s1.primer_nombre = s2.segundo_nombre
        AND s1.app_paterno = s2.app_paterno
        AND s1.dob = s2.dob
        AND s1.membership_number != s2.membership_number
        -- s1 es el socio que solo tiene 1 palabra o su primer_nombre = segundo_nombre del otro
    WHERE s2.segundo_nombre != ''
    GROUP BY s2.segundo_nombre, s2.app_paterno, s2.dob
),
-- Paso 2: Traer todos los socios involucrados (los de 2 palabras Y los de 1 palabra)
candidatos AS (
    -- Socios con segundo nombre que matchea
    SELECT t.*, g.id AS grupo_id, g.conteo_total AS conteo
    FROM todos_socios t
    INNER JOIN grupos_cruzados g 
        ON t.segundo_nombre = g.nombre_comun
        AND t.app_paterno = g.app_paterno
        AND t.dob = g.dob
    
    UNION ALL
    
    -- Socios cuyo primer_nombre coincide con el segundo_nombre del grupo
    SELECT t.*, g.id AS grupo_id, g.conteo_total AS conteo
    FROM todos_socios t
    INNER JOIN grupos_cruzados g 
        ON t.primer_nombre = g.nombre_comun
        AND t.app_paterno = g.app_paterno
        AND t.dob = g.dob
    WHERE t.segundo_nombre = '' OR t.segundo_nombre != g.nombre_comun
),
-- Eliminar duplicados de membership que puedan aparecer en ambos UNIONs
candidatos_unicos AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY membership_number, grupo_id ORDER BY membership_number) AS rn
    FROM candidatos
)
SELECT
    c.membership_number,
    c.first_name,
    c.lastname,
    c.initials,
    c.email,
    c.building,
    c.locality,
    c.home_country_code,
    c.balance,
    c.join_date,
    c.media_code,
    c.dob,
    c.status_cris,
    c.nombre,
    c.primer_nombre,
    c.app_paterno,
    c.app_materno,
    gr.home_number,
    gr.mobile_number,
    c.conteo,
    c.grupo_id
FROM candidatos_unicos c
LEFT JOIN ldz_cust_eng.ldz_dm_golden_record gr ON c.membership_number = gr.membership_number
WHERE c.rn = 1
ORDER BY c.grupo_id, c.membership_number
;
