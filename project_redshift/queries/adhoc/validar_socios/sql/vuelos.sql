-- Consulta: Vuelos por socio
-- Descripción: Obtiene el historial de vuelos de los socios
SELECT socio_id,
    vuelo_id,
    origen,
    destino,
    fecha_vuelo,
    clase,
    millas_acumuladas
FROM schema.vuelos
WHERE fecha_vuelo >= DATEADD(month, -12, GETDATE())
ORDER BY fecha_vuelo DESC;