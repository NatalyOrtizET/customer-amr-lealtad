# Guía Git — Configuración para un nuevo usuario

Esta guía explica paso a paso cómo configurar Git y conectarse al repositorio desde cero.

---

## Requisitos previos

- Tener **Git** instalado: [https://git-scm.com/downloads](https://git-scm.com/downloads)
- Tener una **cuenta de GitHub**
- Tener acceso al repositorio: `git@github.com:NatalyOrtizET/customer-amr-lealtad.git`

---

## Paso 1: Verificar que Git esté instalado

Abre una terminal (PowerShell o CMD) y ejecuta:

```bash
git --version
```

Debe mostrar algo como `git version 2.x.x`. Si no, instala Git desde el enlace de arriba.

---

## Paso 2: Generar una SSH Key

Esto crea una llave que te permite conectarte a GitHub sin escribir tu contraseña cada vez.

```bash
ssh-keygen -t ed25519 -C "tu-email@empresa.com"
```

- Te pedirá una ubicación: presiona **Enter** para aceptar la default
- Te pedirá una passphrase: puedes dejarla vacía (Enter) o poner una contraseña

Esto crea dos archivos:
- `~/.ssh/id_ed25519` (llave privada — **nunca la compartas**)
- `~/.ssh/id_ed25519.pub` (llave pública — esta se sube a GitHub)

---

## Paso 3: Copiar tu llave pública

```bash
cat ~/.ssh/id_ed25519.pub
```

En Windows PowerShell:
```powershell
Get-Content ~/.ssh/id_ed25519.pub
```

Copia todo el texto que aparece (empieza con `ssh-ed25519 ...`).

---

## Paso 4: Agregar la SSH Key en GitHub

1. Ve a: [https://github.com/settings/keys](https://github.com/settings/keys)
2. Click en **"New SSH Key"**
3. **Title**: Un nombre descriptivo (ej: "Laptop Trabajo")
4. **Key type**: Authentication Key
5. **Key**: Pega la llave pública que copiaste
6. Click **"Add SSH Key"**

---

## Paso 5: Verificar conexión

```bash
ssh -T git@github.com
```

Debe responder:
```
Hi TU_USUARIO! You've successfully authenticated, but GitHub does not provide shell access.
```

Si dice `Permission denied`, revisa que pegaste la llave correcta en GitHub.

---

## Paso 6: Clonar el repositorio

```bash
cd C:\Users\TU_USUARIO\repositorios
git clone git@github.com:NatalyOrtizET/customer-amr-lealtad.git
cd customer-amr-lealtad
```

---

## Paso 7: Configurar tu identidad (dentro del repo)

```bash
git config user.name "Tu Nombre"
git config user.email "tu-email@empresa.com"
```

Esto es para que los commits tengan tu nombre. Solo se necesita hacer una vez por repo.

---

## Uso diario

### Ver qué cambió
```bash
git status
```

### Agregar cambios
```bash
git add .
```

### Hacer commit (guardar cambios con un mensaje)
```bash
git commit -m "descripción corta de lo que hiciste"
```

### Subir cambios a GitHub
```bash
git push
```

### Bajar cambios que otros subieron
```bash
git pull
```

---

## Flujo completo (ejemplo)

```bash
cd C:\Users\TU_USUARIO\repositorios\customer-amr-lealtad

# 1. Ver qué cambió
git status

# 2. Agregar todos los cambios
git add .

# 3. Guardar con un mensaje descriptivo
git commit -m "feat: nuevo adhoc análisis de socios elite"

# 4. Subir a GitHub
git push
```

---

## Problemas comunes

### "Permission denied (publickey)"
- Tu SSH key no está en GitHub. Revisa Paso 4.
- O la key que generaste es diferente. Verifica con `cat ~/.ssh/id_ed25519.pub`.

### "fatal: not a git repository"
- No estás dentro de la carpeta del repo. Usa `cd` para entrar.

### "Updates were rejected because the remote contains work..."
- Alguien más subió cambios. Haz `git pull` primero y después `git push`.

### "Please tell me who you are"
- No configuraste tu nombre/email. Ejecuta el Paso 7.

---

## Resumen de comandos

| Acción | Comando |
|--------|---------|
| Ver estado | `git status` |
| Agregar todo | `git add .` |
| Commit | `git commit -m "mensaje"` |
| Subir | `git push` |
| Bajar | `git pull` |
| Ver historial | `git log --oneline` |
| Verificar SSH | `ssh -T git@github.com` |
