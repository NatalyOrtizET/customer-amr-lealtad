"""
Módulos del pipeline de deduplicación.

Cada módulo corresponde a una fase del proceso:
    - extraccion: Fase 1 - Conexión a Redshift y descarga de candidatos
    - normalizacion: Fase 2 - Limpieza y normalización de datos
    - validacion: Fase 3 - Motor de comparación por pares
    - clasificacion: Fase 4 - Segmentación y exportación final
"""
