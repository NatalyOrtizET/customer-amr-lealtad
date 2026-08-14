# FFNLA — Cruce FFN con Datos de Vuelos

## Objetivo

Enriquecer archivos Excel de socios con FFN (Frequent Flyer Number) de Aeromexico y LATAM, agregando columnas de `vendorcode`, `frequenttravelernbr`, `editcode` y nivel LATAM desde Redshift.

## Archivos

| Archivo | Descripción |
|---------|-------------|
| `FFNAM_MKAM_OPLA.SQL.SQL` | Query: socios con FFN AM, marketing AM, opera LA |
| `FFNLA_MKLA_OPAM.SQL` | Query: socios con FFN LA, marketing LA, opera AM |
| `unir_excel_sql.py` | Script principal: une Excel con datos SQL |
| `ejecutar_red30.py` | Script: cruce TDI + datos por ticket (RED30) |
| `obtener_nivel.py` | Script: obtiene nivel de viajero |
| `obtener_paxflight.py` | Script: obtiene datos de paxflight |
| `FFNAM_MKAM_OPLA_FIN.xlsx` | Excel de entrada (FFN AM) |
| `FFNLA_MKLA_OPAM_FIN.xlsx` | Excel de entrada (FFN LA) |
| `output/` | Resultados procesados |

## Ejecución

```bash
# Proceso principal: agregar vendorcode, frequenttravelernbr, editcode
python adhoc/FFNLA/unir_excel_sql.py

# Cruce RED30 (TDI + datos)
python adhoc/FFNLA/ejecutar_red30.py
```

## Lógica de `unir_excel_sql.py`

1. Lee cada archivo Excel de entrada
2. Normaliza fecha de vuelo (YYYYMMDD → YYYY-MM-DD)
3. Ejecuta query por lotes (5000 PNRs por lote) en Redshift
4. Merge por: PNR + fecha vuelo + origen + destino
5. Normaliza FFN a longitud correcta (AM=11, LA=12)
6. Mapea editcode a nombre descriptivo de nivel LATAM
7. Exporta resultado a Excel

## Dependencias

- `conexion.py` (raíz del proyecto)
- openpyxl (para lectura/escritura Excel)
