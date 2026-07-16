-- Consulta: Vuelos de socios duplicados
-- Descripción: Historial de vuelos para los socios identificados como duplicados
SELECT v.socio_id,
    v.vuelo_id,
    v.fecha_vuelo,
    v.origen,
    v.destino,
    v.millas_acumuladas
FROM schema.vuelos v
    INNER JOIN (
        SELECT DISTINCT b.socio_id
        FROM schema.socios a
            INNER JOIN schema.socios b ON a.email = b.email
            AND a.socio_id < b.socio_id
    ) dup ON v.socio_id = dup.socio_id
ORDER BY v.socio_id,
    v.fecha_vuelo;