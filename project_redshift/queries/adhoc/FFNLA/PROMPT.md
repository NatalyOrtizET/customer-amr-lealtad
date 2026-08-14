# Historial de Prompts — FFNLA

## Versión 1.0
Fecha: 2025-06-15

### Prompt
Necesito generar las queries SQL para obtener socios con FFN de Aeromexico que vuelan en operación LATAM, y viceversa (FFN LATAM que vuelan en operación AM). Las queries deben incluir datos de vuelo, ticket y nivel de viajero.

### Motivo
Análisis de socios que tienen FFN cruzado entre AM y LA para entender el comportamiento de uso entre aerolíneas.

### Resultado
- Se creó:
  - `FFNAM_MKAM_OPLA.SQL.SQL` — Query FFN AM, marketing AM, opera LA
  - `FFNLA_MKLA_OPAM.SQL` — Query FFN LA, marketing LA, opera AM
- Resumen: Queries SQL con CTEs para obtener vuelos, unir con uniid, tickets y nivel de viajero.

---

## Versión 2.0
Fecha: 2025-06-25

### Prompt
Tengo los resultados de las queries en Excel. Necesito un script que les agregue vendorcode, frequenttravelernbr y editcode desde Redshift, cruzando por PNR + fecha de vuelo + origen + destino. Debe procesar ambos archivos (AM y LA). Además mapear editcode a nombre de nivel LATAM.

### Motivo
Los archivos Excel necesitan enriquecerse con datos adicionales que no estaban en la query original.

### Resultado
- Se creó:
  - `unir_excel_sql.py` — Script principal que procesa ambos archivos
  - `output/` — Carpeta de resultados
- Resumen: Script con ejecución por lotes (5000 PNRs), merge por 4 llaves, normalización de FFN y mapeo de editcode.

---

## Versión 2.1
Fecha: 2025-07-05

### Prompt
Necesito un script adicional que cruce TDI con datos por ticket para agregar valcpn_rvn y txt_ftn1 al resultado.

### Motivo
Se necesitan campos adicionales del RED30 que no se obtuvieron en el cruce anterior.

### Resultado
- Se creó:
  - `ejecutar_red30.py` — Script de cruce TDI + datos por ticket
- Resumen: Ejecuta query RED30 en Redshift y valida que los registros de salida coincidan con la entrada.

---

## Versión 2.2
Fecha: 2025-07-10

### Prompt
Agregar scripts auxiliares para obtener nivel de viajero y datos de paxflight por separado.

### Motivo
Se requieren consultas individuales para validaciones puntuales.

### Resultado
- Se creó:
  - `obtener_nivel.py` — Obtiene nivel de viajero desde Redshift
  - `obtener_paxflight.py` — Obtiene datos de paxflight
- Resumen: Scripts auxiliares que complementan el análisis principal.
