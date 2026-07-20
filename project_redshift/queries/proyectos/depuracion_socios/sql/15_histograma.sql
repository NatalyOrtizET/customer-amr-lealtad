-- ==========================================================================
-- 15 - Histograma: Resumen por rango de balance y movimiento
-- Fuente original: 15_HISTOGRAMA.SAS
-- Nota: Requiere resultado de la tabla final con banderas.
-- ==========================================================================
SELECT flag_sin_tier,
    CASE
        WHEN DATEDIFF(month, join_date, CURRENT_DATE) > 36 THEN '36+'
        WHEN DATEDIFF(month, join_date, CURRENT_DATE) > 24 THEN '24M'
        WHEN DATEDIFF(month, join_date, CURRENT_DATE) > 12 THEN '12M'
        ELSE 'SIN TXS'
    END AS flag_movimiento,
    CASE
        WHEN balance = 0 THEN '0'
        WHEN balance BETWEEN 1 AND 500 THEN '0001 - 0500'
        WHEN balance BETWEEN 501 AND 1000 THEN '0501 - 1000'
        WHEN balance BETWEEN 1001 AND 1500 THEN '1001 - 1500'
        WHEN balance BETWEEN 1501 AND 2000 THEN '1501 - 2000'
        WHEN balance BETWEEN 2001 AND 2500 THEN '2001 - 2500'
        WHEN balance BETWEEN 2501 AND 2999 THEN '2501 - 2999'
        ELSE '3000+'
    END AS rango_balance,
    COUNT(*) AS socios
FROM depuracion_flags_v2
WHERE flag = 'Cuentas_filtro'
    AND status_cris = 'ACT'
    AND flag_dormido = 0
    AND flag_vuelo_fut = 0
GROUP BY flag_sin_tier,
    flag_movimiento,
    rango_balance
ORDER BY flag_sin_tier,
    flag_movimiento,
    rango_balance;