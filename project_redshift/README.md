# Project Redshift — Framework de Análisis

Framework profesional en Python para ejecutar análisis de datos sobre Amazon Redshift. Diseñado para ser modular, escalable y reutilizable.

---

## Tabla de Contenidos

- [Instalación](#instalación)
- [Configuración](#configuración)
- [Estructura del Proyecto](#estructura-del-proyecto)
- [Cómo usar el framework](#cómo-usar-el-framework)
- [Crear un nuevo Ad Hoc](#crear-un-nuevo-ad-hoc)
- [Crear un nuevo Proyecto](#crear-un-nuevo-proyecto)
- [Ejecución](#ejecución)
- [Exportaciones](#exportaciones)
- [Logs](#logs)

---

## Instalación

### 1. Clonar el repositorio

```bash
git clone <url-del-repo>
cd project_redshift
```

### 2. Crear un entorno virtual

```bash
python -m venv venv
```

**Windows:**
```bash
venv\Scripts\activate
```

**Mac/Linux:**
```bash
source venv/bin/activate
```

### 3. Instalar dependencias

```bash
pip install -r requirements.txt
```

---

## Configuración

### Archivo `.env`

Copia el archivo de ejemplo y completa tus credenciales:

```bash
copy config\.env.example config\.env
```

Edita `config/.env` con tus datos de conexión:

```env
REDSHIFT_HOST=tu-cluster.region.redshift.amazonaws.com
REDSHIFT_PORT=5439
REDSHIFT_DATABASE=tu_base_de_datos
REDSHIFT_USER=tu_usuario
REDSHIFT_PASSWORD=tu_password
ENVIRONMENT=DEV
```

> **Importante:** El archivo `.env` está en el `.gitignore`. Nunca subas credenciales al repositorio.

---

## Estructura del Proyecto

```
project_redshift/
├── config/                    # Configuración global
│   ├── settings.py            # Variables de entorno y rutas
│   ├── constants.py           # Constantes del framework
│   └── .env                   # Credenciales (NO se sube a git)
│
├── connection/                # Módulo de conexión
│   └── redshift_connection.py # Clase RedshiftConnection
│
├── queries/                   # Todos los análisis
│   ├── adhoc/                 # Análisis Ad Hoc (rápidos, puntuales)
│   │   └── validar_socios/    # Ejemplo de Ad Hoc
│   │       ├── sql/           # Consultas SQL
│   │       ├── config.json    # Configuración del análisis
│   │       ├── main.py        # Procesamiento (opcional)
│   │       └── README.md      # Documentación
│   │
│   └── proyectos/             # Proyectos (complejos, largo plazo)
│       └── depuracion_socios/ # Ejemplo de Proyecto
│           ├── sql/           # Consultas SQL
│           ├── config.json    # Configuración
│           ├── main.py        # Procesamiento
│           ├── helpers.py     # Funciones auxiliares
│           └── README.md      # Documentación
│
├── scripts/                   # Scripts ejecutables
│   └── execute_query.py       # Ejecutor principal
│
├── exports/                   # Archivos exportados
├── logs/                      # Logs de ejecución
├── requirements.txt           # Dependencias
└── README.md                  # Este archivo
```

---

## Cómo usar el framework

El flujo es simple:

1. Crea una carpeta para tu análisis
2. Agrega tus archivos SQL
3. Crea un `config.json`
4. (Opcional) Crea un `main.py` para procesar resultados
5. Ejecuta con un solo comando

---

## Crear un nuevo Ad Hoc

Un Ad Hoc es un análisis rápido y puntual. Para crear uno nuevo:

### 1. Crear la carpeta

```bash
mkdir queries\adhoc\mi_nuevo_adhoc
mkdir queries\adhoc\mi_nuevo_adhoc\sql
```

### 2. Crear los archivos SQL

Agrega uno o más archivos `.sql` en la carpeta `sql/`:

```sql
-- queries/adhoc/mi_nuevo_adhoc/sql/consulta_principal.sql
SELECT *
FROM schema.mi_tabla
WHERE condicion = 'valor'
LIMIT 1000;
```

### 3. Crear `config.json`

```json
{
    "name": "mi_nuevo_adhoc",
    "description": "Descripción breve del análisis",
    "queries": [
        {
            "name": "consulta_principal",
            "file": "consulta_principal.sql"
        }
    ]
}
```

### 4. (Opcional) Crear `main.py`

```python
import pandas as pd


def run(dataframes: dict[str, pd.DataFrame], config: dict) -> None:
    """Punto de entrada del análisis."""
    df = dataframes["consulta_principal"]
    
    # Tu procesamiento aquí
    print(f"Registros obtenidos: {len(df):,}")
```

### 5. Ejecutar

```bash
python scripts/execute_query.py adhoc mi_nuevo_adhoc
```

---

## Crear un nuevo Proyecto

Un Proyecto es un análisis más complejo, con múltiples queries y procesamiento elaborado.

### 1. Crear la estructura

```bash
mkdir queries\proyectos\mi_proyecto
mkdir queries\proyectos\mi_proyecto\sql
```

### 2. Agregar SQL, config.json y main.py

Mismo proceso que un Ad Hoc, pero puedes agregar:

- **Múltiples consultas SQL** sin límite
- **`helpers.py`** con funciones reutilizables del proyecto
- **Exportaciones** a Excel, CSV, Parquet o JSON

### 3. Ejecutar

```bash
python scripts/execute_query.py proyectos mi_proyecto
```

---

## Ejecución

El comando general es:

```bash
python scripts/execute_query.py <tipo> <nombre>
```

**Tipos válidos:**
- `adhoc` — Análisis rápidos y puntuales
- `proyectos` — Proyectos complejos

**Ejemplos:**

```bash
python scripts/execute_query.py adhoc validar_socios
python scripts/execute_query.py proyectos depuracion_socios
```

### ¿Qué hace el ejecutor?

1. Localiza la carpeta del análisis
2. Lee `config.json`
3. Ejecuta cada query SQL en orden
4. Guarda resultados en DataFrames
5. Busca `main.py` y lo ejecuta
6. Pasa todos los DataFrames al `main.py`

---

## Exportaciones

Desde `main.py` o `helpers.py` puedes exportar a:

| Formato  | Extensión | Librería  |
|----------|-----------|-----------|
| Excel    | .xlsx     | openpyxl  |
| CSV      | .csv      | pandas    |
| Parquet  | .parquet  | pyarrow   |
| JSON     | .json     | pandas    |

Los archivos se guardan en la carpeta `exports/`.

---

## Logs

Cada ejecución genera un log en `logs/` con:

- Fecha y hora
- Queries ejecutadas
- Duración de cada query
- Registros obtenidos
- Errores (si los hay)

Formato del archivo: `execution_<tipo>_<nombre>_<timestamp>.log`

---

## Buenas Prácticas

- **Nunca modifiques `execute_query.py`** para agregar nuevos análisis
- Solo agrega carpetas con SQL + config.json
- Mantén cada análisis **autocontenido**
- Documenta cada análisis con un `README.md`
- Usa `helpers.py` para funciones reutilizables dentro de un proyecto
- Las credenciales van **exclusivamente** en el `.env`

---

## Escalabilidad Futura

El framework está preparado para agregar:

- Múltiples ambientes (DEV, QA, PROD)
- Múltiples conexiones a bases de datos
- Otros motores (PostgreSQL, MySQL, etc.)
- Parámetros dinámicos en SQL
- Procedimientos almacenados
- Dashboards y reportes automatizados
- Scheduling / automatizaciones
