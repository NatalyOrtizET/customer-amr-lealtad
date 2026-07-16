# Validar Socios

## Descripción

Validación del universo de socios activos, sus vuelos recientes y estatus elite.

## Queries

| Nombre    | Archivo        | Descripción                     |
|-----------|----------------|---------------------------------|
| universo  | universo.sql   | Socios activos                  |
| vuelos    | vuelos.sql     | Historial de vuelos (12 meses)  |
| elite     | elite.sql      | Socios con estatus elite        |

## Ejecución

```bash
python scripts/execute_query.py adhoc validar_socios
```

## Resultados

- Total de socios activos
- Socios con vuelos en los últimos 12 meses
- Distribución por nivel elite
