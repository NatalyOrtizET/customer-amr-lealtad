"""
Configuración global del proyecto.

Carga las credenciales desde credentials.json y selecciona
el ambiente según la variable ENVIRONMENT.
"""

import json
import os
from pathlib import Path

# Rutas base del proyecto
BASE_DIR: Path = Path(__file__).resolve().parent.parent
CONFIG_DIR: Path = BASE_DIR / "config"
QUERIES_DIR: Path = BASE_DIR / "queries"
EXPORTS_DIR: Path = BASE_DIR / "exports"
LOGS_DIR: Path = BASE_DIR / "logs"

# Archivo de credenciales
CREDENTIALS_FILE: Path = CONFIG_DIR / "credentials.json"

# Entorno actual (por defecto DEV)
ENVIRONMENT: str = os.getenv("ENVIRONMENT", "DEV").upper()


def get_redshift_config() -> dict[str, str | int]:
    """
    Retorna la configuración de conexión a Redshift
    según el ambiente actual (DEV o PROD).

    El ambiente se controla con la variable de entorno ENVIRONMENT
    o directamente modificando la constante ENVIRONMENT en este archivo.

    Returns:
        Diccionario con host, port, database, user y password.

    Raises:
        FileNotFoundError: Si no existe credentials.json.
        KeyError: Si el ambiente solicitado no existe en el JSON.
    """
    # Leer ambiente en tiempo de ejecución (no solo al importar)
    env = os.getenv("ENVIRONMENT", ENVIRONMENT).upper()

    if not CREDENTIALS_FILE.exists():
        raise FileNotFoundError(
            f"No se encontró {CREDENTIALS_FILE}.\n"
            f"Crea el archivo con las credenciales de DEV y PROD."
        )

    with open(CREDENTIALS_FILE, "r", encoding="utf-8") as f:
        credentials = json.load(f)

    if env not in credentials:
        available = ", ".join(credentials.keys())
        raise KeyError(
            f"Ambiente '{env}' no encontrado en credentials.json.\n"
            f"Ambientes disponibles: {available}"
        )

    return credentials[env]
