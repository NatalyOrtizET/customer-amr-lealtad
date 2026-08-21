# Proyecto: Deduplicación de Socios

Pipeline modular para identificar y clasificar socios duplicados en el CRM de Aeromexico Rewards (3M+ registros).

## Estructura

```
Duplicados/
├── main.py                     # Punto de entrada - ejecuta run_pipeline()
├── config.json                 # Configuración del proyecto
├── requirements.txt            # Dependencias (polars, pyarrow, psycopg2)
├── README.md                   # Este archivo
├── prompt.MD                   # Especificación original del proyecto
├── pipeline/
│   ├── __init__.py
│   ├── extraccion.py           # Fase 1: Extracción desde Redshift
│   ├── normalizacion.py        # Fase 2: Limpieza y normalización
│   ├── validacion.py           # Fase 3: Motor de validación por pares
│   └── clasificacion.py        # Fase 4: Clasificación y exportación
├── sql/
│   └── duplicados.sql          # Query de extracción (editable)
└── data/                       # Archivos intermedios (parquet, auto-generados)
```

## Ejecución

```bash
# 1. Instalar dependencias
pip install -r queries/proyectos/Duplicados/requirements.txt

# 2. Configurar ambiente PROD
set ENVIRONMENT=PROD

# 3. Ejecutar desde la raíz del proyecto (project_redshift/)
python queries/proyectos/Duplicados/main.py
```

## Modificar la Query SQL

Si necesitas ajustar los criterios de extracción, edita directamente:

```
queries/proyectos/Duplicados/sql/duplicados.sql
```

El pipeline recargará la query automáticamente en la próxima ejecución.

## Salidas

Se generan en `exports/duplicados/`:

| Archivo | Descripción |
|---------|-------------|
| `socios_duplicados_activos.parquet` | Pares confirmados donde todos son ACT |
| `socios_duplicados_mixtos.parquet` | Pares confirmados con estatus variados |
| `socios_descartados_activos.parquet` | Sin match confirmado, todos ACT |
| `socios_descartados_mixtos.parquet` | Sin match confirmado, estatus variados |

### Columnas de auditoría (en archivos de duplicados)

- `grupo_id` / `grupo_id_dup`: Identificador del grupo de candidatos
- `id_duplicado`: Membership number del par duplicado
- `motivo_match`: Razón de confirmación (ej. `"NAME_MATCH + EMAIL"`)
- `porcentaje_similitud`: Score de 0.0 a 1.0

## Fases del Pipeline

1. **Extracción**: Conecta a Redshift (PROD), ejecuta la query SQL y guarda `candidatos_base.parquet`
2. **Normalización**: Limpia direcciones, valida teléfonos, normaliza emails
3. **Validación**: Compara pares dentro de cada grupo aplicando reglas de negocio
4. **Clasificación**: Segmenta en duplicados/descartados × activos/mixtos

## Notas

- Usa Polars LazyFrame para eficiencia de memoria
- Los archivos intermedios en `data/` permiten re-ejecutar fases individuales sin reconectar a Redshift
- El log completo queda en `logs/duplicados_pipeline.log`
