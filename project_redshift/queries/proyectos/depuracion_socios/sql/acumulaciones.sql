-- Consulta: Acumulaciones por socio
-- Descripción: Total de millas y segmentos acumulados por cada socio
SELECT socio_id,
    SUM(millas_acumuladas) AS millas_totales,
    COUNT(DISTINCT vuelo_id) AS total_vuelos,
    COUNT(DISTINCT segmento_id) AS total_segmentos,
    MIN(fecha_vuelo) AS primer_vuelo,
    MAX(fecha_vuelo) AS ultimo_vuelo
FROM schema.acumulaciones
GROUP BY socio_id
ORDER BY millas_totales DESC;