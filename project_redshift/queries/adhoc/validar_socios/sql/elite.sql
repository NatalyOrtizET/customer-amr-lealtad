-- Consulta: Socios Elite
-- Descripción: Identifica socios con estatus elite y sus niveles
SELECT socio_id,
    nivel_elite,
    millas_totales,
    segmentos_calificables,
    fecha_ultimo_vuelo
FROM schema.socios_elite
WHERE nivel_elite IN ('Gold', 'Platinum', 'Diamond')
ORDER BY millas_totales DESC;