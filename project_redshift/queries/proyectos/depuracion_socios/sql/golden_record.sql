-- Consulta: Golden Record
-- Descripción: Identifica el registro maestro para cada grupo de duplicados
SELECT socio_id,
    nombre,
    apellido,
    email,
    fecha_alta,
    millas_totales,
    segmentos_totales,
    ROW_NUMBER() OVER (
        PARTITION BY email
        ORDER BY millas_totales DESC,
            fecha_alta ASC
    ) AS ranking
FROM schema.socios
WHERE estatus = 'ACTIVO'
ORDER BY email,
    ranking;