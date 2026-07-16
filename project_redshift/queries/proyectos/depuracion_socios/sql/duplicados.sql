-- Consulta: Detección de duplicados
-- Descripción: Identifica socios con datos duplicados (email o nombre+apellido)
SELECT a.socio_id AS socio_id_original,
    b.socio_id AS socio_id_duplicado,
    a.email,
    a.nombre,
    a.apellido,
    a.fecha_alta AS fecha_alta_original,
    b.fecha_alta AS fecha_alta_duplicado
FROM schema.socios a
    INNER JOIN schema.socios b ON (
        a.email = b.email
        OR (
            a.nombre = b.nombre
            AND a.apellido = b.apellido
        )
    )
    AND a.socio_id < b.socio_id
ORDER BY a.socio_id;