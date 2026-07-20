# Project Redshift — Framework de Análisis CRM

Framework en Python para ejecutar queries contra Amazon Redshift. Diseñado para el equipo de Customer & Lealtad.

---

## Inicio Rápido (5 minutos)

### 1. Clonar el repositorio

```bash
git clone <url-del-repo>
cd cutomer-amr-lealtad
```

### 2. Crear entorno virtual e instalar dependencias

```bash
cd project_redshift
python -m venv ..\.venv
..\.venv\Scripts\activate
pip install -r requirements.txt
```

### 3. Configurar credenciales

Crea o edita el archivo `config/credentials.json`:

```json
{
    "DEV": {
        "host": "tu-cluster-dev.region.redshift.amazonaws.com",
        "port": 5439,
        "database": "tu_base",
        "user": "tu_usuario",
        "password": "tu_password"
    },
    "PROD": {
        "host": "tu-cluster-prod.region.redshift.amazonaws.com",
        "port": 5439,
        "database": "tu_base",
        "user": "tu_usuario",
        "password": "tu_password"
    }
}
```

> Este archivo NO se sube a git. Pide las credenciales al administrador del equipo.

### 4. Probar conexión

```bash
python scripts/test_connection.py
```

---

## Estructura del Proyecto

```
project_redshift/
├── config/                         # Configuración y credenciales
│   ├── credentials.json            # Credenciales por ambiente (NO va a git)
│   ├── settings.py                 # Rutas y carga de config
│   └── constants.py                # Constantes del framework
│
├── connection/                     # Módulo de conexión a Redshift
│   └── redshift_connection.py
│
├── queries/                        # Todos los análisis viven aquí
│   ├── adhoc/                      # Análisis puntuales y rápidos
│   │   ├── ejemplo/                # Ejemplo base para copiar
│   │   ├── validar_socios/
│   │   └── multiplica_Hugo/
│   │
│   └── proyectos/                  # Proyectos complejos (largo plazo)
│       └── depuracion_socios/
│           ├── sql/                # Archivos .sql individuales
│           ├── queries.py          # Queries factorizadas como variables Python
│           ├── config.json
│           ├── main.py
│           └── helpers.py
│
├── scripts/                        # Scripts ejecutables
│   ├── execute_query.py            # Ejecutor de análisis completos
│   ├── run_sql.py                  # Ejecutor rápido de queries individuales
│   └── test_connection.py          # Probar conexión
│
├── exports/                        # Archivos exportados (csv, xlsx, etc.)
├── logs/                           # Logs de ejecución
└── requirements.txt                # Dependencias Python
```

---

## Cómo ejecutar queries

Todos los comandos se ejecutan desde la carpeta `project_redshift/`:

```bash
cd project_redshift
```

### Opción A: Ejecutar un archivo .sql directamente

```bash
python scripts/run_sql.py --file queries/proyectos/depuracion_socios/sql/01_mtp.sql
```

### Opción B: Ejecutar una variable Python (queries factorizadas)

```bash
python scripts/run_sql.py --query queries.proyectos.depuracion_socios.queries.mtp
```

### Opción C: Query inline rápida

```bash
python scripts/run_sql.py --sql "SELECT COUNT(*) FROM ldz_cust_eng.ldz_dm_status_enhancements"
```

### Opciones adicionales

| Flag | Corto | Descripción |
|------|-------|-------------|
| `--count` | `-c` | Envuelve la query en COUNT(*) |
| `--limit N` | `-l N` | Mostrar máximo N filas (default: 50, 0=todas) |
| `--export archivo` | `-x` | Exportar resultado a csv/xlsx |
| `--env PROD` | `-e` | Cambiar ambiente (default: DEV) |

**Ejemplos combinados:**

```bash
# Count de socios MTP:
python scripts/run_sql.py --query queries.proyectos.depuracion_socios.queries.mtp --count

# Ver solo 10 filas del historial de tarjetas:
python scripts/run_sql.py --file queries/proyectos/depuracion_socios/sql/09_card_history.sql --limit 10

# Exportar socios filtro a CSV:
python scripts/run_sql.py --query queries.proyectos.depuracion_socios.queries.socios_filtro --export socios_filtro.csv

# Query en producción:
python scripts/run_sql.py --query queries.proyectos.depuracion_socios.queries.mtp --env PROD
```

---

## Cómo funcionan las queries factorizadas (queries.py)

Para proyectos complejos como `depuracion_socios`, las queries están en un archivo Python donde cada query es una variable reutilizable:

```python
# queries.py

# Query base - se puede ejecutar sola
mtp = """
SELECT DISTINCT membership_number
FROM ldz_cust_eng.ldz_dm_status_enhancements
WHERE cobrand_status = 'V'
  AND enhancement_code IN ('MKMPA', 'MKMPB', ...)
"""

# Query compuesta - reutiliza las anteriores como subqueries
socios_filtro = f"""
SELECT *
FROM ldz_cust_eng.ldz_adq_names_ls t1
WHERE t1.membership_number NOT IN ({mtp})
  AND t1.membership_number NOT IN ({cobrand})
  ...
"""
```

**Ventajas:**
- Cada query chica se puede probar individualmente
- Los queries grandes reusan las chicas sin duplicar código
- No se crean tablas temporales
- Un solo `SELECT` va a Redshift

**Variables disponibles en `depuracion_socios/queries.py`:**

| Variable | Descripción |
|----------|-------------|
| `mtp` | Socios con MTP vigente |
| `cobrand` | Socios con cobrand AMX/SE/IND |
| `rep_legal` | Representantes legales corporativos |
| `pool_family` | Socios en pool familiar |
| `desafios` | Socios con desafío vigente |
| `socios_24m` | Socios inscritos últimos 24 meses |
| `cts_test_prod` | Cuentas test productivas |
| `pts_tier` | Puntos tier por año (2023-2026) |
| `card_history` | Tier actual por socio |
| `ultima_acc` | Última fecha de acumulación |
| `ultima_rwd` | Última fecha de redención |
| `tier_3anios` | Puntos tier últimos 3 años |
| `futuros_vuelos` | Socios con vuelo futuro |
| `socios_filtro` | Cruce principal con todas las exclusiones |
| `socios_banderas` | Todas las banderas de clasificación |
| `depuracion_flags_v2` | Banderas + vuelos futuros |
| `histograma` | Resumen por rango balance/movimiento |

---

## Ejecutar un análisis completo (con main.py)

Para proyectos que tienen `config.json` + `main.py`:

```bash
python scripts/execute_query.py --type adhoc --name ejemplo
python scripts/execute_query.py --type proyectos --name depuracion_socios
```

Esto ejecuta todas las queries del `config.json` en orden, pasa los DataFrames al `main.py`, y exporta los resultados.

---

## Crear un nuevo análisis

### Ad Hoc (rápido, puntual)

```bash
mkdir queries\adhoc\mi_analisis
mkdir queries\adhoc\mi_analisis\sql
```

1. Crea tus archivos `.sql` en la carpeta `sql/`
2. Crea `config.json`:

```json
{
    "name": "mi_analisis",
    "description": "Qué hace este análisis",
    "queries": [
        { "name": "resultado", "file": "mi_query.sql" }
    ]
}
```

3. (Opcional) Crea `main.py` para procesar resultados
4. Ejecuta:

```bash
python scripts/execute_query.py --type adhoc --name mi_analisis
```

### Proyecto (complejo, largo plazo)

Mismo proceso pero en `queries/proyectos/`. Puedes agregar `helpers.py` y `queries.py` para factorizar.

---

## Esquemas en Redshift

Los esquemas principales que usamos:

| Esquema | Tipo | Tablas comunes |
|---------|------|----------------|
| `ldz_cust_eng` | Landing zone | `ldz_dm_status_enhancements`, `ldz_dm_golden_record`, `ldz_dm_card_history`, `ldz_adq_names_ls`, `ldz_air_activities_view_dyn`, `ldz_nonair_activities_view_dyn`, `ldz_rewards_txs_view_dyn` |
| `mdz_cust_eng` | Modelado | `mdz_masters_ressuptktpax_tr`, `mdz_cdb_customer360_tr_full`, `mdz_cdb_c_uniid_pnr_tr` |

---

## Reglas del equipo

- **Credenciales:** Nunca subir `credentials.json` a git
- **Branches:** Trabaja en tu rama, haz PR a main
- **Naming:** Usa nombres descriptivos para carpetas de análisis
- **SQL:** No crear tablas temporales — todo en SELECT puros
- **Documentación:** Cada análisis debe tener al menos un README o descripción en config.json

---

## Troubleshooting

| Problema | Solución |
|----------|----------|
| `ModuleNotFoundError` | Asegúrate de estar en `project_redshift/` y con el venv activado |
| `ConnectionError` | Verifica credenciales y que estés en la VPN |
| `FileNotFoundError` en SQL | Revisa que el path sea relativo a `project_redshift/` |
| `No se encontró credentials.json` | Crea el archivo en `config/credentials.json` |

---

## Contacto

Si tienes dudas, contacta al equipo de Customer Analytics.
