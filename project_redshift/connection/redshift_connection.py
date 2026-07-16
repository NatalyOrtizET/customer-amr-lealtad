"""
Módulo de conexión a Amazon Redshift.

Encapsula la lógica de conexión, ejecución de queries
y manejo del ciclo de vida de la conexión.
"""

import logging
import time
from typing import Optional

import pandas as pd
import psycopg2
from psycopg2 import OperationalError, ProgrammingError

from config.settings import get_redshift_config
from config.constants import CONNECTION_TIMEOUT

logger = logging.getLogger(__name__)


class RedshiftConnection:
    """
    Gestiona la conexión a Amazon Redshift.

    Implementa el patrón context manager para garantizar
    el cierre correcto de la conexión.

    Ejemplo de uso:
        with RedshiftConnection() as rs:
            df = rs.execute_query("SELECT * FROM tabla LIMIT 10")
    """

    def __init__(self) -> None:
        self._connection = None
        self._config = get_redshift_config()

    def connect(self) -> None:
        """
        Establece la conexión a Redshift.

        Raises:
            ConnectionError: Si no puede establecer la conexión.
        """
        try:
            self._connection = psycopg2.connect(
                host=self._config["host"],
                port=self._config["port"],
                dbname=self._config["database"],
                user=self._config["user"],
                password=self._config["password"],
                connect_timeout=CONNECTION_TIMEOUT,
            )
            self._connection.autocommit = True
            logger.info("Conexión a Redshift establecida exitosamente.")
        except OperationalError as e:
            logger.error(f"Error al conectar a Redshift: {e}")
            raise ConnectionError(
                f"No se pudo conectar a Redshift. Verifica tus credenciales y red. Detalle: {e}"
            ) from e

    def disconnect(self) -> None:
        """Cierra la conexión a Redshift de forma segura."""
        if self._connection and not self._connection.closed:
            self._connection.close()
            logger.info("Conexión a Redshift cerrada.")

    def execute_query(self, sql: str, query_name: str = "query") -> pd.DataFrame:
        """
        Ejecuta una consulta SQL y retorna un DataFrame.

        Args:
            sql: Consulta SQL a ejecutar.
            query_name: Nombre identificador de la consulta (para logs).

        Returns:
            DataFrame con los resultados de la consulta.

        Raises:
            RuntimeError: Si la conexión no está establecida.
            ProgrammingError: Si la consulta SQL tiene errores.
        """
        if not self._connection or self._connection.closed:
            raise RuntimeError(
                "No hay conexión activa a Redshift. Usa connect() o el context manager."
            )

        logger.info(f"Ejecutando query: {query_name}")
        start_time = time.time()

        try:
            cursor = self._connection.cursor()
            cursor.execute(sql)

            # Obtener nombres de columnas
            columns = [desc[0] for desc in cursor.description]
            rows = cursor.fetchall()
            cursor.close()

            df = pd.DataFrame(rows, columns=columns)
            elapsed = time.time() - start_time
            logger.info(
                f"Query '{query_name}' completada: {len(df)} registros en {elapsed:.2f}s"
            )
            return df
        except (ProgrammingError, Exception) as e:
            elapsed = time.time() - start_time
            logger.error(
                f"Error en query '{query_name}' después de {elapsed:.2f}s: {e}"
            )
            raise

    @property
    def is_connected(self) -> bool:
        """Verifica si la conexión está activa."""
        return self._connection is not None and not self._connection.closed

    def __enter__(self) -> "RedshiftConnection":
        self.connect()
        return self

    def __exit__(self, exc_type, exc_val, exc_tb) -> None:
        self.disconnect()

    def __repr__(self) -> str:
        status = "conectado" if self.is_connected else "desconectado"
        return f"RedshiftConnection(host={self._config['host']}, status={status})"
