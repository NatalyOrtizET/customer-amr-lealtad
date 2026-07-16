-- Consulta: Universo completo de socios
-- Descripción: Obtiene todos los socios sin importar estatus
SELECT socio_id,
    nombre,
    apellido,
    email,
    telefono,
    fecha_alta,
    fecha_baja,
    estatus
FROM schema.socios
ORDER BY socio_id;