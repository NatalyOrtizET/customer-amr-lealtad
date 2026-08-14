/* ==========================================================================
   VALIDACIÓN DE CONTEOS - Tablas temporales de Depuración de Socios
   
   Ejecutar después de correr depuracion_completa.sql para verificar
   que cada paso generó registros correctamente.
   ========================================================================== */

SELECT 'air_act' AS tabla, COUNT(*) AS registros FROM #air_act
UNION ALL
SELECT 'nair_act', COUNT(*) FROM #nair_act
UNION ALL
SELECT 'rewards_txs', COUNT(*) FROM #rewards_txs
UNION ALL
SELECT 'mtp', COUNT(*) FROM #mtp
UNION ALL
SELECT 'cobrand', COUNT(*) FROM #cobrand
UNION ALL
SELECT 'legal', COUNT(*) FROM #legal
UNION ALL
SELECT 'family_pool', COUNT(*) FROM #family_pool
UNION ALL
SELECT 'desaf', COUNT(*) FROM #desaf
UNION ALL
SELECT 'socios_24m', COUNT(*) FROM #socios_24m
UNION ALL
SELECT 'cts_test_prod', COUNT(*) FROM #cts_test_prod
UNION ALL
SELECT 'tier_anio', COUNT(*) FROM #tier_anio
UNION ALL
SELECT 'card', COUNT(*) FROM #card
UNION ALL
SELECT 'socios_filtro', COUNT(*) FROM #socios_filtro
UNION ALL
SELECT 'data_flag', COUNT(*) FROM #data_flag
UNION ALL
SELECT 'ultima_acc', COUNT(*) FROM #ultima_acc
UNION ALL
SELECT 'ultima_rwd', COUNT(*) FROM #ultima_rwd
UNION ALL
SELECT 'acc_rdn', COUNT(*) FROM #acc_rdn
UNION ALL
SELECT 'tier_3anios', COUNT(*) FROM #tier_3anios
UNION ALL
SELECT 'depuracion_flags', COUNT(*) FROM #depuracion_flags
UNION ALL
SELECT 'flight_fut', COUNT(*) FROM #flight_fut
UNION ALL
SELECT 'depuracion_flags_v2', COUNT(*) FROM #depuracion_flags_v2
UNION ALL
SELECT 'universo_final', COUNT(*) FROM #universo_final
ORDER BY 1;
