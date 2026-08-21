"""
Script para validar un par de socios desde Redshift.
Uso: python queries/proyectos/Duplicados/validar_par.py MEMBERSHIP_A MEMBERSHIP_B
"""
import os, sys, re
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..', '..'))
os.environ['ENVIRONMENT'] = 'PROD'

from connection.redshift_connection import RedshiftConnection

_STOPWORDS_DIR = {
    'AV', 'AVE', 'AVENIDA', 'CALLE', 'BLVD', 'BOULEVARD',
    'NUM', 'NUMERO', 'NO', 'EXT', 'INT', 'INTERIOR', 'EXTERIOR',
    'COL', 'COLONIA', 'MZ', 'MZA', 'MANZANA', 'LT', 'LOTE',
    'FRACC', 'FRACCIONAMIENTO', 'PRIV', 'PRIVADA', 'PROL',
    'PROLONGACION', 'CDA', 'CERRADA', 'EDIF', 'EDIFICIO',
    'DEPTO', 'DEPARTAMENTO', 'CP', 'SN', 'SECCION', 'SEC',
}

def normalizar(texto):
    if not texto: return ""
    t = texto.upper()
    for a, r in [('Á','A'),('É','E'),('Í','I'),('Ó','O'),('Ú','U'),('Ñ','N')]:
        t = t.replace(a, r)
    t = re.sub(r'[,.:;/\\-]', ' ', t)
    t = re.sub(r'[^A-Z0-9 ]', '', t)
    t = re.sub(r'\s+', ' ', t).strip()
    return t

def similitud_tokens(a, b):
    if not a or not b: return 0.0
    tokens_a = {t for t in a.split() if t not in _STOPWORDS_DIR and len(t) > 0}
    tokens_b = {t for t in b.split() if t not in _STOPWORDS_DIR and len(t) > 0}
    if not tokens_a or not tokens_b: return 0.0
    interseccion = tokens_a & tokens_b
    denominador = min(len(tokens_a), len(tokens_b))
    return len(interseccion) / denominador if denominador > 0 else 0.0

def evaluar_materno(a, b):
    a_vacio = not a or a.strip() == ''
    b_vacio = not b or b.strip() == ''
    if a_vacio and b_vacio: return 'AMBOS_NULL'
    if a_vacio or b_vacio: return 'UNO_NULL'
    if a.upper() == b.upper(): return 'IGUALES'
    if len(a) <= 2 and b.upper().startswith(a[0].upper()): return 'IGUALES'
    if len(b) <= 2 and a.upper().startswith(b[0].upper()): return 'IGUALES'
    return 'DIFERENTES'

def nombres_compatibles(a, b):
    if not a or not b: return True
    partes_a, partes_b = a.split(), b.split()
    set_a, set_b = set(partes_a), set(partes_b)
    if set_a.issubset(set_b) or set_b.issubset(set_a): return True
    for i, pa in enumerate(partes_a):
        for j, pb in enumerate(partes_b):
            if len(pa) <= 2 and pb.startswith(pa[0]): continue
            if len(pb) <= 2 and pa.startswith(pb[0]): continue
            if i == j and pa != pb and len(pa) > 2 and len(pb) > 2: return False
    return True

if __name__ == '__main__':
    if len(sys.argv) < 3:
        print("Uso: python validar_par.py MEMBERSHIP_A MEMBERSHIP_B")
        sys.exit(1)

    mem_a, mem_b = sys.argv[1], sys.argv[2]

    sql = f"""
    SELECT a.membership_number, a.first_name, a.lastname, a.initials, a.email,
           UPPER(a.building) as building, a.locality,
           CAST(a.dob AS DATE) as dob, a.status as status_cris,
           gr.home_number, gr.mobile_number
    FROM ldz_cust_eng.ldz_adq_names_ls a
    LEFT JOIN ldz_cust_eng.ldz_dm_golden_record gr ON a.membership_number = gr.membership_number
    WHERE a.membership_number IN ('{mem_a}','{mem_b}')
    """

    with RedshiftConnection() as rs:
        df = rs.execute_query(sql, 'validar_par')

    if len(df) < 2:
        print(f"No se encontraron ambos socios. Encontrados: {len(df)}")
        print(df.to_string())
        sys.exit(1)

    r1 = df.iloc[0]
    r2 = df.iloc[1]

    print("=" * 60)
    print(f"VALIDACION: {mem_a} vs {mem_b}")
    print("=" * 60)
    print(f"\nA: {r1['first_name']} | {r1['lastname']} | {r1['initials']}")
    print(f"   Building: {r1['building']}")
    print(f"   Locality: {r1['locality']}")
    print(f"   Mobile: {r1['mobile_number']} | Home: {r1['home_number']}")
    print(f"   Email: {r1['email']} | DOB: {r1['dob']}")

    print(f"\nB: {r2['first_name']} | {r2['lastname']} | {r2['initials']}")
    print(f"   Building: {r2['building']}")
    print(f"   Locality: {r2['locality']}")
    print(f"   Mobile: {r2['mobile_number']} | Home: {r2['home_number']}")
    print(f"   Email: {r2['email']} | DOB: {r2['dob']}")

    # Normalizar
    nombre_a = re.sub(r'[^A-ZÑ ]', '', (r1['first_name'] or '').upper())
    nombre_b = re.sub(r'[^A-ZÑ ]', '', (r2['first_name'] or '').upper())
    mat_a = re.sub(r'[^A-ZÑ ]', '', (r1['initials'] or '').upper()) if r1['initials'] else ''
    mat_b = re.sub(r'[^A-ZÑ ]', '', (r2['initials'] or '').upper()) if r2['initials'] else ''

    building_a = normalizar(r1['building'])
    building_b = normalizar(r2['building'])
    locality_a = normalizar(r1['locality'])
    locality_b = normalizar(r2['locality'])

    UMBRAL_SIM = 0.50

    print(f"\n--- FASE A: Nombre ---")
    compat = nombres_compatibles(nombre_a, nombre_b)
    print(f"  {nombre_a} vs {nombre_b} -> {'compatible' if compat else 'CONFLICTO'}")

    print(f"\n--- FASE B: Apellido materno ---")
    caso = evaluar_materno(mat_a, mat_b)
    umbral = 1 if caso == 'IGUALES' else 2
    print(f"  {mat_a or '(vacio)'} vs {mat_b or '(vacio)'} -> {caso} (umbral={umbral})")

    print(f"\n--- FASE C: Campos de contacto ---")
    sim_b = similitud_tokens(building_a, building_b)
    sim_l = similitud_tokens(locality_a, locality_b)
    print(f"  Building: '{building_a}' vs '{building_b}' -> {sim_b:.0%} -> {'MATCH' if sim_b >= UMBRAL_SIM else 'no'}")
    print(f"  Locality: '{locality_a}' vs '{locality_b}' -> {sim_l:.0%} -> {'MATCH' if sim_l >= UMBRAL_SIM else 'no'}")

    # Phone
    phone_match = False
    mob_a = str(r1['mobile_number'] or '')
    mob_b = str(r2['mobile_number'] or '')
    home_a = str(r1['home_number'] or '')
    home_b = str(r2['home_number'] or '')
    if mob_a and mob_b and mob_a == mob_b: phone_match = True
    if home_a and home_b and home_a == home_b: phone_match = True
    print(f"  Phone: mob({mob_a}) vs mob({mob_b}), home({home_a}) vs home({home_b}) -> {'MATCH' if phone_match else 'no'}")

    # Email
    email_a = (r1['email'] or '').lower().strip()
    email_b = (r2['email'] or '').lower().strip()
    email_match = bool(email_a and email_b and email_a == email_b)
    print(f"  Email: {email_a} vs {email_b} -> {'MATCH' if email_match else 'no'}")

    campos = int(sim_b >= UMBRAL_SIM) + int(sim_l >= UMBRAL_SIM) + int(phone_match) + int(email_match)
    print(f"\n--- RESULTADO ---")
    print(f"  Campos coincidentes: {campos}")
    print(f"  Umbral: {umbral}")

    if not compat:
        print(f"  >> DESCARTADO (nombres no compatibles)")
    elif caso == 'DIFERENTES':
        print(f"  >> DESCARTADO (apellido materno diferente)")
    elif campos >= umbral:
        print(f"  >> CONFIRMADO")
    elif campos >= 1:
        print(f"  >> POSIBLE (revision manual)")
    else:
        print(f"  >> DESCARTADO (0 campos)")
