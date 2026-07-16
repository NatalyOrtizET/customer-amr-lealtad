# Depuración de Socios

## Descripción

Proyecto completo para detectar, analizar y resolver socios duplicados en la base de datos del programa de lealtad.

## Objetivo

1. Identificar socios con datos duplicados (email, nombre+apellido)
2. Determinar el golden record (registro maestro) de cada grupo
3. Consolidar millas y segmentos en el golden record
4. Exportar resultados para acción

## Queries

| Nombre         | Archivo            | Descripción                              |
|----------------|--------------------|------------------------------------------|
| universo       | universo.sql       | Todos los socios                         |
| duplicados     | duplicados.sql     | Detección de pares duplicados            |
| golden_record  | golden_record.sql  | Ranking para seleccionar registro maestro|
| vuelos         | vuelos.sql         | Vuelos de socios duplicados              |
| acumulaciones  | acumulaciones.sql  | Millas y segmentos por socio             |

## Ejecución

```bash
python scripts/execute_query.py proyectos depuracion_socios
```

## Exportaciones

- `duplicados_detectados.xlsx` — Pares de socios duplicados
- `golden_records.xlsx` — Registros maestros seleccionados
- `millas_consolidadas.xlsx` — Millas unificadas por golden record

## Criterios de Golden Record

Se selecciona como golden record al socio con:
1. Mayor cantidad de millas acumuladas
2. En caso de empate: fecha de alta más antigua
