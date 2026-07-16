-- Consulta: Vuelos AM
-- Descripción: Actividades aéreas de socios con partner AM
SELECT *
FROM ldz_cust_eng.ldz_air_activities_view_dyn
WHERE partner_code = 'AM'
LIMIT 10000