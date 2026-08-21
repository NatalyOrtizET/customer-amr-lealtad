# Siguientes Pasos - Proyecto Duplicados

## Estado Actual (v1)

Pipeline funcional con match exacto:
- Query SQL agrupa por `primer_nombre + app_paterno + DOB` (match exacto)
- Validación por fases: nombre completo → apellido materno → campos de contacto
- Umbral: 2 campos de contacto coincidentes (building, locality, phone, email)
- Similitud de tokens al 50% para building/locality

---

## Mejora Propuesta: Pasada 2 - Match Fonético (Typos)

### Problema Detectado
Existen socios duplicados que no caen en el mismo grupo porque tienen un typo en el apellido paterno:
- "JUMENEZ" vs "JIMENEZ" (error de dedo en la U)
- "HERNADEZ" vs "HERNANDEZ" (falta una letra)
- "GONZALES" vs "GONZALEZ" (S vs Z)

Estos nunca se comparan porque la query actual exige match exacto en `app_paterno`.

### Solución: SOUNDEX como segundo blocking

Redshift soporta `SOUNDEX()` que convierte un string a un código fonético:
- SOUNDEX('JIMENEZ') = 'J552'
- SOUNDEX('JUMENEZ') = 'J552' (mismo código)
- SOUNDEX('GONZALEZ') = 'G524'
- SOUNDEX('GONZALES') = 'G524' (mismo código)

### Implementación

1. Crear una segunda query SQL (`duplicados_fonetico.sql`):

```sql
-- Pasada 2: Candidatos por similitud fonética
-- Captura typos en apellido paterno
SELECT ...
FROM adq_names_las3 a
GROUP BY primer_nombre, SOUNDEX(app_paterno), dob
HAVING COUNT(membership_number) > 1
```

2. Ejecutar el mismo pipeline de validación sobre este segundo set
3. Excluir los pares que ya se detectaron en la Pasada 1 (para no duplicar)
4. Unir resultados

### Consideraciones
- Soundex generará MÁS candidatos (es más permisivo)
- Puede agrupar apellidos diferentes que suenan parecido (ej. "MARTINEZ" y "MARTIN")
- Se recomienda agregar una validación adicional: Levenshtein entre apellidos <= 2 ediciones
- Estimar volumen antes de ejecutar (correr un COUNT primero)

### Estimación de Esfuerzo
- Query SQL: 1 hora
- Ajustes al pipeline: 2-3 horas
- Validación de resultados: 2-4 horas
- Total: ~1 día

---

## Otras Mejoras Futuras

### Normalización avanzada de locality
- Crear catálogo de colonias/municipios oficiales (SEPOMEX)
- Normalizar contra el catálogo para resolver variantes:
  - "Lindavista" vs "Linda Vista"
  - "Col. Del Valle" vs "Del Valle Centro"

### Detección por email/phone sin nombre
- Socios con mismo email pero nombre completamente diferente
- Podría ser la misma persona que se registró con datos falsos o cambiados
- Requiere un enfoque diferente (blocking por email en vez de nombre)

### Golden Record
- Una vez confirmados los duplicados, definir cuál es el registro "maestro"
- Criterios: más actividad reciente, más datos completos, más millas acumuladas
- Consolidar millas y beneficios en el registro maestro

### Automatización
- Programar ejecución periódica (mensual/trimestral)
- Detectar nuevos duplicados conforme ingresan socios
- Alertas cuando se detecten clusters grandes (>10 registros)
