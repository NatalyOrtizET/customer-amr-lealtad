WITH adq_names_las3 AS (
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
        -- Nombre completo normalizado
        REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', '') AS nombre,
        -- Primer nombre (primera palabra)
        SPLIT_PART(
            REGEXP_REPLACE(UPPER(a.first_name), '[^A-ZÑ ]', ''),
            ' ',
            1
        ) AS primer_nombre,
        -- Apellidos normalizados
        -- app_paterno: primera palabra de lastname
        REGEXP_REPLACE(
            UPPER(SPLIT_PART(a.lastname, ' ', 1)),
            '[^A-ZÑ ]', ''
        ) AS app_paterno,
        -- app_materno: si initials tiene valor, usar initials
        -- si initials es null pero lastname tiene 2+ palabras, tomar la segunda palabra
        CASE 
            WHEN COALESCE(TRIM(a.initials), '') != ''
            THEN REGEXP_REPLACE(UPPER(a.initials), '[^A-ZÑ ]', '')
            WHEN SPLIT_PART(UPPER(a.lastname), ' ', 2) != ''
            THEN REGEXP_REPLACE(UPPER(SPLIT_PART(a.lastname, ' ', 2)), '[^A-ZÑ ]', '')
            ELSE ''
        END AS app_materno
    FROM ldz_cust_eng.ldz_adq_names_ls a
),t as (SELECT primer_nombre,
                app_paterno,
                --app_materno,
                dob,
                COUNT(membership_number) AS conteo
            FROM adq_names_las3
            GROUP BY primer_nombre,
                app_paterno,
                --app_materno,
                dob
            HAVING COUNT(membership_number) > 1),
conteo AS (
    SELECT primer_nombre,
        app_paterno,
        --app_materno,
        dob,
        conteo,
        ROW_NUMBER() OVER (
            ORDER BY conteo DESC,
                primer_nombre,
                app_paterno,
                dob
        ) AS id
    FROM t
),
duplicados AS (
    SELECT a.*,
        b.conteo,
        b.id,
        gr.home_number,
        gr.mobile_number
    FROM adq_names_las3 a
        LEFT JOIN conteo b ON (
            a.primer_nombre = b.primer_nombre
            AND a.app_paterno = b.app_paterno
            --AND a.app_materno = b.app_materno
            AND a.dob = b.dob
        )
        LEFT JOIN ldz_cust_eng.ldz_dm_golden_record gr ON a.membership_number = gr.membership_number
    ORDER BY id
)
SELECT
    membership_number,
    first_name,
    lastname,
    initials,
    email,
    building,
    locality,
    home_country_code,
    balance,
    join_date,
    media_code,
    dob,
    status_cris,
    nombre,
    primer_nombre,
    app_paterno,
    app_materno,
    home_number,
    mobile_number,
    conteo,
    id AS grupo_id
FROM duplicados
WHERE conteo > 1
ORDER BY id, membership_number
;