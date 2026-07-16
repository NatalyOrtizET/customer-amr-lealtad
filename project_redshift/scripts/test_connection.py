"""
Script de prueba de conexión a Redshift.

Verifica que las credenciales y la red sean correctas
antes de ejecutar análisis completos.

Uso:
    python scripts/test_connection.py --env dev
    python scripts/test_connection.py --env prod
"""

import sys
import socket
import time
import argparse
from pathlib import Path

# Agregar el directorio raíz al path
ROOT_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT_DIR))


def test_dns(host: str) -> bool:
    """Verifica que el host sea resolvible por DNS."""
    print(f"\n[1/4] Resolviendo DNS: {host}")
    try:
        ip = socket.gethostbyname(host)
        print(f"      ✓ Resuelto a: {ip}")
        return True
    except socket.gaierror as e:
        print(f"      ✗ No se pudo resolver: {e}")
        print("      → Verifica que estés conectado a la VPN o que el host sea correcto.")
        return False


def test_port(host: str, port: int, timeout: int = 10) -> bool:
    """Verifica que el puerto esté accesible (red/firewall)."""
    print(f"\n[2/4] Probando puerto {port} en {host}")
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(timeout)
        result = sock.connect_ex((host, port))
        sock.close()

        if result == 0:
            print(f"      ✓ Puerto {port} accesible")
            return True
        else:
            print(f"      ✗ Puerto {port} no accesible (código: {result})")
            print("      → El cluster no es accesible desde tu red.")
            print("      → Posibles causas:")
            print("        - No estás conectado a la VPN")
            print("        - Security Group no permite tu IP")
            print("        - El cluster es privado y estás fuera de la VPC")
            return False
    except socket.timeout:
        print(f"      ✗ Timeout después de {timeout}s")
        print("      → No hay ruta de red al cluster.")
        return False
    except Exception as e:
        print(f"      ✗ Error: {e}")
        return False


def test_credentials(config: dict) -> bool:
    """Intenta conectar con psycopg2."""
    print(f"\n[3/4] Conectando con credenciales...")
    try:
        import psycopg2

        conn = psycopg2.connect(
            host=config["host"],
            port=config["port"],
            dbname=config["database"],
            user=config["user"],
            password=config["password"],
            connect_timeout=15,
        )
        conn.autocommit = True
        print(f"      ✓ Conexión establecida")
        print(f"      → Base de datos: {config['database']}")
        print(f"      → Usuario: {config['user']}")
        conn.close()
        return True
    except ImportError:
        print("      ✗ psycopg2 no instalado")
        print("      → Ejecuta: pip install psycopg2-binary")
        return False
    except Exception as e:
        print(f"      ✗ Error de conexión: {e}")
        return False


def test_query(config: dict) -> bool:
    """Ejecuta un SELECT 1 para validar que todo funciona."""
    print(f"\n[4/4] Ejecutando query de prueba (SELECT 1)...")
    try:
        import psycopg2

        start = time.time()
        conn = psycopg2.connect(
            host=config["host"],
            port=config["port"],
            dbname=config["database"],
            user=config["user"],
            password=config["password"],
            connect_timeout=15,
        )
        conn.autocommit = True
        cursor = conn.cursor()
        cursor.execute("SELECT 1 AS test, GETDATE() AS server_time, CURRENT_USER AS usuario;")
        row = cursor.fetchone()
        elapsed = time.time() - start

        print(f"      ✓ Query exitosa en {elapsed:.2f}s")
        print(f"      → Resultado: {row[0]}")
        print(f"      → Hora del servidor: {row[1]}")
        print(f"      → Usuario conectado: {row[2]}")

        cursor.close()
        conn.close()
        return True
    except Exception as e:
        print(f"      ✗ Error al ejecutar query: {e}")
        return False


def main():
    parser = argparse.ArgumentParser(description="Test de conexión a Redshift")
    parser.add_argument("--env", "-e", default="DEV", help="Ambiente (DEV o PROD)")
    args = parser.parse_args()

    # Setear environment
    import os
    os.environ["ENVIRONMENT"] = args.env.upper()

    from config.settings import get_redshift_config, ENVIRONMENT

    print("=" * 60)
    print(f"TEST DE CONEXIÓN A REDSHIFT")
    print(f"Ambiente: {ENVIRONMENT}")
    print("=" * 60)

    config = get_redshift_config()

    print(f"\nConfiguración:")
    print(f"  Host:     {config['host']}")
    print(f"  Puerto:   {config['port']}")
    print(f"  Database: {config['database']}")
    print(f"  User:     {config['user']}")

    # Tests secuenciales
    results = []

    # 1. DNS
    dns_ok = test_dns(config["host"])
    results.append(("DNS", dns_ok))
    if not dns_ok:
        print("\n" + "=" * 60)
        print("FALLO EN DNS. No se puede continuar.")
        print("Verifica tu conexión a internet o VPN.")
        sys.exit(1)

    # 2. Puerto
    port_ok = test_port(config["host"], config["port"])
    results.append(("Puerto", port_ok))
    if not port_ok:
        print("\n" + "=" * 60)
        print("FALLO EN CONECTIVIDAD DE RED.")
        print("\nSoluciones posibles:")
        print("  1. Conéctate a la VPN corporativa")
        print("  2. Ejecuta desde una EC2 dentro de la misma VPC")
        print("  3. Pide que agreguen tu IP al Security Group del cluster")
        sys.exit(1)

    # 3. Credenciales
    cred_ok = test_credentials(config)
    results.append(("Credenciales", cred_ok))
    if not cred_ok:
        print("\n" + "=" * 60)
        print("FALLO EN AUTENTICACIÓN.")
        print("Verifica usuario y password en credentials.json")
        sys.exit(1)

    # 4. Query
    query_ok = test_query(config)
    results.append(("Query", query_ok))

    # Resumen
    print("\n" + "=" * 60)
    print("RESUMEN:")
    all_ok = True
    for name, ok in results:
        status = "✓" if ok else "✗"
        print(f"  {status} {name}")
        if not ok:
            all_ok = False

    if all_ok:
        print("\n✓ TODO CORRECTO. Listo para ejecutar análisis.")
        print(f"\nEjemplo:")
        print(f"  python scripts/execute_query.py --type adhoc --name ejemplo --env {args.env.lower()}")
    else:
        print("\n✗ Hay problemas. Revisa los errores arriba.")

    print("=" * 60)


if __name__ == "__main__":
    main()
