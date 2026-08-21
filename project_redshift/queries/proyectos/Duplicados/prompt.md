Actúa como un Lead Data Engineer experto en Python, AWS Redshift y Polars. Necesito que construyas una canalización (pipeline) modular, limpia y optimizada para la deduplicación de 3 millones de registros de socios desde cero.

### 1. Entorno Técnico y Arquitectura
- Lenguaje: Python 3.10+ (con type hints y docstrings).
- Conexión DB: `redshift_connector` o `sqlalchemy` (extraer eficiente a Arrow/Polars).
- Procesamiento Local: Polars (Uso obligatorio de LazyFrame API `pl.scan_parquet()` y streaming `sink_parquet()` para control estricto de memoria RAM).

---

### 2. Flujo de Trabajo Paso a Paso

#### Fase 1: Extracción desde Redshift y Persistencia Inicial
1. Conectarse al CRM en Redshift usando credenciales seguras (variables de entorno o archivo de configuración).
2. Ejecutar la consulta SQL de extracción (te proporcionaré la query exacta donde se pre-identifican las candidaturas por coincidencia de nombre, apellido paterno y fecha de nacimiento `dob`, asignando un `id` como grupo).
3. Guardar el resultado extraído directamente en un archivo local `candidatos_base.parquet`.

#### Fase 2: Filtrado y Normalización Vectorizada (Polars Lazy)
- Cargar `candidatos_base.parquet` usando `pl.scan_parquet()`.
- Excluir del análisis a cualquier socio cuyo `nombre` sea `"ANONIMO"` o nulo.
- **Normalización de Dirección (`building` / `locality`):**
  1. Convertir a mayúsculas (`to_uppercase`).
  2. Eliminar acentos/diacríticos.
  3. Conservar solo caracteres alfanuméricos y espacios (`[^A-Z0-9 ]`).
  4. Expandir abreviaturas (`AV` -> `AVENIDA`, `COL` -> `COLONIA`, `MZ` -> `MANZANA`, `LT` -> `LOTE`).
  5. Eliminar stopwords de dirección: `NUM`, `NUMERO`, `NO`, `COL`, `COLONIA`, `CP`, `SN`.
- **Limpieza de Teléfono (`mobile_number` / `home_number`):**
  1. Extraer solo dígitos (`\D`) y tomar los últimos 10.
  2. Invalidar (`NULL`) si cumple: menos de 8 dígitos, inicia con `0`, todos los dígitos iguales (ej. `5555555555`), solo 2 dígitos únicos (ej. `5550000000`), secuencia tipo `1234567890`, o termina en 6+ ceros.

#### Fase 3: Motor de Validación por Pares dentro de cada `grupo_id`
Evaluar duplicidad dentro del mismo `id` aplicando:

1. **Compatibilidad de Nombres:**
   - Subconjuntos/Inclusión (`JOSE` vs `JOSE ALBERTO`) -> **COMPATIBLE**.
   - Iniciales (`J. ALBERTO` vs `JOSE ALBERTO`) -> **COMPATIBLE**.
   - Conflicto explícito (`JOSE LUIS` vs `JOSE ALBERTO`) -> **NO COMPATIBLE**.

2. **Apellidos y Prevención de Falsos Positivos Familiares:**
   - Si `app_materno` es `NULL` en alguno de los registros -> Compatible (ej. `MIRANDA` vs `NULL`).
   - Si ambos tienen `app_materno` cargado y son DIFERENTES (`HERNANDEZ` vs `RAMIREZ`) -> **CONFLICTO DE IDENTIDAD**.
   - **Regla de Conflicto:** Si hay conflicto en apellido materno, coincidir en dirección (`building`) o teléfono fijo NO VALIDA duplicidad (previene unir familiares). Solo se confirmará si coinciden en `email` o `mobile_number` personal.

3. **Confirmación de Duplicados:**
   - Se confirma duplicado si nombres/apellidos son compatibles Y coinciden en al menos UN contacto válido (`email`, `mobile_number`, o `building`/`locality` según la regla de apellidos).

#### Fase 4: Clasificación y Exportación Segmentada
- **Grupos:**
  - Registro con al menos un par confirmado -> `socios_duplicados`.
  - Registro sin coincidencia validada -> `socios_descartados`.
- **Estatus (`status_cris`):**
  - **Activos:** Si TODOS los miembros del grupo son `status_cris == 'ACT'`.
  - **Mixtos:** Si los miembros del grupo tienen estatus variados o inactivos.

---

### 3. Entregables Esperados
Escribe un script modular organizado con una función principal `run_pipeline()` que ejecute el flujo de principio a fin y genere 4 archivos finales:
1. `socios_duplicados_activos.parquet` (o `.csv`)
2. `socios_duplicados_mixtos.parquet`
3. `socios_descartados_activos.parquet`
4. `socios_descartados_mixtos.parquet`

Incluye en los archivos duplicados las columnas de auditoría: `grupo_id`, `id_duplicado`, `motivo_match` (ej. `"NAME_MATCH + EMAIL"`) y `porcentaje_similitud`. Dejar claramente delimitada la sección donde pegaré mi query SQL de extracción.