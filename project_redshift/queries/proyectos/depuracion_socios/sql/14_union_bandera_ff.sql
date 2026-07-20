-- ==========================================================================
-- 14 - Unión Bandera FF: Agregar bandera de vuelos futuros
-- Fuente original: 14_UNION_BANDERA_FF.SAS
-- Nota: Este query combina 12_socios_banderas + 13_futuros_vuelos en uno solo.
--       Para ejecutar independientemente, usar como subquery o CTE.
-- ==========================================================================
-- Este query asume que ya tienes el resultado de 12_socios_banderas
-- y 13_futuros_vuelos. Si necesitas ejecutarlo standalone, 
-- usa la versión completa de 12 con el LEFT JOIN de 13 incluido:
SELECT df.*,
    CASE
        WHEN ff.membership_number IS NOT NULL THEN 1
        ELSE 0
    END AS flag_vuelo_fut
FROM (
        -- Aquí va el resultado de 12_socios_banderas
        -- Para uso standalone, reemplazar con el query completo de 12
        SELECT *
        FROM depuracion_flags
    ) df
    LEFT JOIN (
        -- Aquí va el resultado de 13_futuros_vuelos
        SELECT *
        FROM flight_fut
    ) ff ON df.membership_number = ff.membership_number
ORDER BY df.membership_number;