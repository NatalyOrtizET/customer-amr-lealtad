-- Consulta: Universo de socios activos
-- Descripción: Obtiene el universo completo de socios con estatus activo
SELECT socio_id,
    nombre,
    apellido,
    email,
    fecha_alta,
    estatus
FROM schema.socios
WHERE estatus = 'ACTIVO'
ORDER BY fecha_alta DESC;