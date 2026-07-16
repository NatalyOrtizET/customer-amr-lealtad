"""
Constantes globales del proyecto.

Define valores que se reutilizan en todo el framework
y que no deberían cambiar entre ejecuciones.
"""

# Tipos de análisis válidos
VALID_ANALYSIS_TYPES: list[str] = ["adhoc", "proyectos"]

# Archivos esperados dentro de cada análisis
CONFIG_FILENAME: str = "config.json"
MAIN_FILENAME: str = "main.py"
HELPERS_FILENAME: str = "helpers.py"
SQL_DIR_NAME: str = "sql"

# Formatos de exportación soportados
EXPORT_FORMATS: list[str] = ["xlsx", "csv", "parquet", "json"]

# Configuración de logs
LOG_FORMAT: str = "%(asctime)s | %(levelname)s | %(message)s"
LOG_DATE_FORMAT: str = "%Y-%m-%d %H:%M:%S"
LOG_FILENAME_PREFIX: str = "execution"

# Timeout de conexión (segundos)
CONNECTION_TIMEOUT: int = 30
