#!/usr/bin/env python3
# datos-sensibles.py — detecta contraseñas, claves, tokens y datos personales antes
# de subirlos al repositorio (o dejarlos versionados).
#
# Modos:
#   datos-sensibles.py              Escanea el árbol de trabajo (tracked + nuevos no ignorados).
#   datos-sensibles.py --staged     Escanea lo que entra en el commit (índice). Uso: pre-commit.
#   datos-sensibles.py --pre-push   Escanea los commits que git va a subir (stdin). Uso: pre-push.
#   datos-sensibles.py --archivos RUTA...   Escanea archivos/directorios concretos del disco.
#   datos-sensibles.py --self-test  Prueba interna con secretos falsos y repo git temporal.
#
# Datos personales detectados automáticamente (leídos en tiempo de ejecución, NUNCA
# escritos en este script versionado):
#   - Usuario local del sistema: su ruta /home/<usuario> y el nombre como palabra.
#   - Nombre de máquina (hostname) local, como palabra aislada.
#   - Email de `git config user.email` (su aparición dentro del contenido de archivos).
#   - Cualquier dirección de email con dominio real en archivos propios (no vendor/).
#   Nota: el autor de los commits (user.name / user.email en la cabecera del commit) forma
#   parte de git; este escáner revisa el CONTENIDO de los archivos que se publican.
#
# Lista local adicional (NUNCA versionada, está en .gitignore):
#   - Archivo `tests/.datos-sensibles.local`, una entrada por línea:
#       texto_prohibido    Línea normal: término literal prohibido adicional.
#       !texto_permitido   Línea con `!` inicial: si aparece en la línea hallada, se ignora.
#       # comentario       Se ignora.
#   - Variables de entorno (separadas por `:`):
#       DEB4ME_DATOS_SENSIBLES   Términos prohibidos extra.
#       DEB4ME_PERMITIR_DATOS    Fragmentos que eximen la línea donde aparecen.
#       DEB4ME_SIN_AUTO_LOCAL=1  Desactivar usuario/hostname/email automáticos del equipo.
#
# Marcador puntual en una línea concreta (para fixtures de tests o ejemplos comentados):
#   Cualquier línea que contenga `datos-sensibles:allow` se exime de las heurísticas (3a/3b/3c),
#   pero NUNCA de las reglas de alta precisión (claves privadas, tokens GitHub/AWS, JWT...).
#
# Para saltarse un hook puntual de forma consciente: `git commit --no-verify` / `git push --no-verify`.

import argparse
import os
import pwd
import re
import socket
import subprocess
import sys
import tempfile

RAIZ = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
FICHERO_LOCAL = os.path.join(RAIZ, "tests", ".datos-sensibles.local")
MAX_BYTES_ARCHIVO = 50 * 1024 * 1024  # 50 MB por archivo (evita cargar ISOs en memoria)

USUARIOS_GENERICOS = {
    "root", "deb4me", "user", "usuario", "admin", "test", "runner", "build", "ubuntu", "debian",
}
HOSTNAMES_GENERICOS = {"localhost", "debian", "deb4me", "linux"}
DOMINIOS_EMAIL_PERMITIDOS = {
    "example.com", "example.org", "example.net", "example.es", "localhost", "localhost.localdomain",
}

# Reglas de alta precisión en bytes crudos: valen también dentro de binarios (imágenes, etc.).
REGEX_BYTES = [
    ("Clave privada (bloque PEM/OpenSSH)", re.compile(rb"-----BEGIN [A-Z0-9 ]*PRIVATE KEY( BLOCK)?-----")),
    ("Token de GitHub", re.compile(rb"github_pat_[A-Za-z0-9_]{20,}|gh[pousr]_[A-Za-z0-9]{20,}")),
    ("Clave API tipo sk-...", re.compile(rb"(?<![A-Za-z0-9])sk-[A-Za-z0-9_-]{20,}")),
    ("Clave de acceso AWS", re.compile(rb"(?<![A-Za-z0-9])(?:AKIA|ASIA)[0-9A-Z]{16}(?![A-Za-z0-9])")),
    ("Token de Slack", re.compile(rb"xox[baprs]-[0-9A-Za-z-]{10,}")),
    ("Clave API de Google", re.compile(rb"AIza[0-9A-Za-z_-]{35}")),
    ("Clave live de Stripe", re.compile(rb"(?<![A-Za-z0-9])[sr]k_live_[0-9a-zA-Z]{16,}")),
    ("Token JWT", re.compile(rb"eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}")),
]

REGEX_URL_CRED = re.compile(rb"(?:https?|ftp)://[^\s/@:$<>]+:([^\s/@$<>]+)@")
PASSES_URL_PERMITIDOS = {"password", "contraseña", "passwd", "pass", "example", "changeme"}

# Detección heurística de asignaciones de secretos en claro (solo archivos propios de texto).
REGEX_ASIGNACION = re.compile(
    r"(?<![A-Za-z0-9_])(password|passwd|contraseña|passphrase|api[_-]?key|secret|secret[_-]?key|token|auth[_-]?token)"
    r"\s*[:=]\s*['\"]?([^\s'\"`,;#\\]{4,})",
    re.IGNORECASE,
)
MARCA_PERMITIR = "datos-sensibles:allow"
PLACEHOLDERS_PASSWORD = {
    "password", "contraseña", "passwd", "pass", "secret", "token", "apikey", "api_key",
    "changeme", "change-me", "change_me", "cambiar", "cambiame", "ejemplo", "example",
    "placeholder", "xxxx", "xxxxx", "xxxxxx", "todo", "fixme", "none", "null", "true", "false",
    "yes", "no", "all", "root", "deb4me", "usuario", "user", "admin", "requerido", "required",
    "opcional", "optional", "oculto", "oculta", "prompt", "generada", "aleatoria", "tu_api_key_aqui",
    "contrasena", "ingresar", "introducir", "escribe", "poner",
}

BASENAMES_PROHIBIDOS = {
    "id_rsa", "id_dsa", "id_ecdsa", "id_ed25519",
    ".netrc", ".pgpass", ".env", "credentials", "shadow", "gshadow",
}
EXT_PROHIBIDAS = (".pem", ".key", ".p12", ".pfx", ".keystore")
REGEX_HOST_KEY = re.compile(r"^ssh_host_.*_key$")

REGEX_EMAIL = re.compile(r"[A-Za-z0-9._%+-]+@([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)")


def git_out(args, repo=None, check=True):
    p = subprocess.run(["git"] + args, cwd=repo or RAIZ, capture_output=True)
    if check and p.returncode != 0:
        raise RuntimeError("git %s falló: %s" % (" ".join(args), p.stderr.decode("utf-8", "replace")))
    return p.stdout


def leer_blobs_git(oids, repo=None):
    """Lee múltiples blobs con un único `git cat-file --batch`. Devuelve {oid: bytes}."""
    oids_unicos = sorted(set(oids))
    if not oids_unicos:
        return {}
    entrada = "".join(o + "\n" for o in oids_unicos).encode("ascii")
    p = subprocess.run(["git", "cat-file", "--batch"], cwd=repo or RAIZ,
                       input=entrada, capture_output=True, check=True)
    salida = p.stdout
    pos = 0
    res = {}
    for _ in oids_unicos:
        fin = salida.index(b"\n", pos)
        cab = salida[pos:fin].decode("ascii").split()
        pos = fin + 1
        if len(cab) < 3 or cab[1] != "blob":
            continue
        tam = int(cab[2])
        res[cab[0]] = salida[pos:pos + tam]
        pos += tam + 1  # '\n' que añade --batch tras cada blob
    return res


def listar_worktree(repo=None):
    repo = repo or RAIZ
    salida = git_out(["ls-files", "-z", "--cached", "--others", "--exclude-standard"], repo=repo)
    items = []
    for cruda in salida.split(b"\0"):
        if not cruda:
            continue
        ruta = os.fsdecode(cruda)
        completa = os.path.join(repo, ruta)
        if os.path.isfile(completa):
            tam = os.path.getsize(completa)
            if tam > MAX_BYTES_ARCHIVO:
                print("  [AVISO] %s supera 50 MB; omitido del escaneo." % ruta, file=sys.stderr)
                continue
            with open(completa, "rb") as f:
                items.append((ruta, f.read()))
    return items


def listar_staged(repo=None):
    """(ruta, bytes) de la versión EN EL ÍNDICE de los archivos del commit (aunque el worktree cambie)."""
    diff = git_out(["diff", "--cached", "--name-only", "-z", "--diff-filter=ACMRT"], repo=repo)
    en_commit = {os.fsdecode(x) for x in diff.split(b"\0") if x}
    if not en_commit:
        return []
    ls = git_out(["ls-files", "-s", "-z"], repo=repo)
    oids_por_ruta = {}
    for entrada in ls.split(b"\0"):
        if not entrada:
            continue
        meta, ruta_b = entrada.split(b"\t", 1)
        campos = meta.decode("ascii").split()
        if campos[2] != "0":
            continue
        ruta = os.fsdecode(ruta_b)
        if ruta in en_commit:
            oids_por_ruta[ruta] = campos[1]
    blobs = leer_blobs_git(list(oids_por_ruta.values()), repo=repo)
    return [(r, blobs[o]) for r, o in sorted(oids_por_ruta.items()) if o in blobs]


def es_sha_cero(sha):
    return bool(sha) and set(sha) == {"0"}


def listar_pre_push(entrada_stdin, repo=None):
    """Escanea TODOS los blobs nuevos/modificados en los commits que se van a subir.

    Importante: no basta con mirar HEAD; un secreto añadido en un commit intermedio y
    borrado en el siguiente también acabaría publicado en el historial de GitHub.
    """
    refs_locales = []
    for linea in entrada_stdin.splitlines():
        partes = linea.split()
        if len(partes) != 4:
            continue
        _, local_sha, _, remote_sha = partes
        if es_sha_cero(local_sha):
            continue  # borrado de rama en remoto: no sube contenido
        refs_locales.append((local_sha, remote_sha))

    # (ruta, oid) únicos a inspeccionar
    pendientes = {}
    for local_sha, remote_sha in refs_locales:
        args = ["rev-list", local_sha]
        if remote_sha and not es_sha_cero(remote_sha):
            existe = subprocess.run(["git", "cat-file", "-e", remote_sha + "^{commit}"],
                                    cwd=repo or RAIZ, capture_output=True).returncode == 0
            if existe:
                args.append("^" + remote_sha)
        args += ["--not", "--remotes"]
        commits = git_out(args, repo=repo).decode("ascii", "replace").split()
        for c in commits:
            raw = git_out(["diff-tree", "--root", "--no-commit-id", "--no-renames",
                           "--diff-filter=ACMT", "-r", "-z", c], repo=repo)
            toks = raw.split(b"\0")
            i = 0
            while i + 1 < len(toks):
                cab = toks[i]
                if not cab.startswith(b":"):
                    i += 1
                    continue
                ruta = os.fsdecode(toks[i + 1])
                campos = cab[1:].decode("ascii", "replace").split()
                if len(campos) >= 4:
                    pendientes[(ruta, campos[3])] = campos[3]
                i += 2

    blobs = leer_blobs_git(list(pendientes.values()), repo=repo)
    return [(ruta, blobs[oid]) for (ruta, oid), _ in sorted(pendientes.items()) if oid in blobs]


def listar_rutas_disco(rutas_iniciales):
    resultado = []

    def anadir(p):
        if not os.path.isfile(p):
            return
        if os.path.getsize(p) > MAX_BYTES_ARCHIVO:
            print("  [AVISO] %s supera 50 MB; omitido." % p, file=sys.stderr)
            return
        with open(p, "rb") as f:
            resultado.append((p, f.read()))

    for inicio in rutas_iniciales:
        if os.path.isfile(inicio):
            anadir(inicio)
        elif os.path.isdir(inicio):
            for base, dirs, archivos in os.walk(inicio):
                dirs[:] = sorted(d for d in dirs if d != ".git")
                for a in sorted(archivos):
                    anadir(os.path.join(base, a))
    return resultado


def construir_patron_literal(termino):
    esc = re.escape(termino)
    if re.fullmatch(r"[A-Za-z0-9_]+", termino):
        return re.compile(r"(?<![A-Za-z0-9_])" + esc + r"(?![A-Za-z0-9_])", re.IGNORECASE)
    return re.compile(esc, re.IGNORECASE)


class Configuracion:
    def __init__(self, auto_local=None, extra=None, permitir=None, local_file=None):
        if auto_local is None:
            auto_local = os.environ.get("DEB4ME_SIN_AUTO_LOCAL", "0") != "1"
        self.patrones_personales = []  # (descripción del motivo, regex)
        self.permitir_global = [p.lower() for p in (permitir or [])]
        extra_local = list(extra or [])
        if local_file is None:
            local_file = FICHERO_LOCAL

        if local_file and os.path.isfile(local_file):
            with open(local_file, encoding="utf-8", errors="ignore") as f:
                for linea in f:
                    t = linea.strip()
                    if not t or t.startswith("#"):
                        continue
                    if t.startswith("!"):
                        self.permitir_global.append(t[1:].strip().lower())
                    else:
                        extra_local.append(t)
        for x in os.environ.get("DEB4ME_DATOS_SENSIBLES", "").split(":"):
            if x.strip():
                extra_local.append(x.strip())
        for x in os.environ.get("DEB4ME_PERMITIR_DATOS", "").split(":"):
            if x.strip():
                self.permitir_global.append(x.strip().lower())

        self.email_git = None
        if auto_local:
            try:
                usuario = pwd.getpwuid(os.getuid()).pw_name
            except Exception:
                usuario = os.environ.get("USER", "")
            if usuario and usuario.lower() not in USUARIOS_GENERICOS and len(usuario) >= 2:
                self.patrones_personales.append((
                    "Ruta personal /home/<usuario local>",
                    re.compile(re.escape("/home/" + usuario), re.IGNORECASE),
                ))
                if len(usuario) >= 4:
                    self.patrones_personales.append((
                        "Nombre de usuario local del equipo",
                        construir_patron_literal(usuario),
                    ))
            host = socket.gethostname().split(".")[0]
            if host and host.lower() not in HOSTNAMES_GENERICOS and len(host) >= 4:
                self.patrones_personales.append((
                    "Nombre de equipo (hostname) local",
                    construir_patron_literal(host),
                ))
            try:
                email_git = git_out(["config", "user.email"]).decode("utf-8", "replace").strip()
            except Exception:
                email_git = ""
            if email_git and "@" in email_git:
                self.email_git = email_git
                self.patrones_personales.append((
                    "Email de `git config user.email` en el contenido",
                    re.compile(re.escape(email_git), re.IGNORECASE),
                ))

        for termino in extra_local:
            self.patrones_personales.append((
                "Término personal prohibido (lista local/env)",
                construir_patron_literal(termino),
            ))


def escanear_contenido(ruta, data, cfg):
    """Devuelve lista [(línea, motivo)]. Nunca incluye el valor del secreto en el motivo."""
    hallazgos = []
    base = os.path.basename(ruta)
    ruta_norm = ruta.replace(os.sep, "/")
    en_vendor = ruta_norm.startswith("vendor/") or "/vendor/" in ruta_norm

    # 1. Nombres de archivo que no deben publicarse
    if (base in BASENAMES_PROHIBIDOS
            or base.lower().endswith(EXT_PROHIBIDAS)
            or REGEX_HOST_KEY.match(base)):
        hallazgos.append((1, "Nombre de archivo sensible (claves/credenciales): %s" % base))

    # 2. Reglas de alta precisión en bytes crudos (también dentro de imágenes/binarios)
    for motivo, rx in REGEX_BYTES:
        for m in rx.finditer(data):
            hallazgos.append((data.count(b"\n", 0, m.start()) + 1, motivo + " (valor oculto)"))

    for m in REGEX_URL_CRED.finditer(data):
        clave = m.group(1).decode("utf-8", "replace").lower().strip()
        if clave not in PASSES_URL_PERMITIDOS:
            hallazgos.append((data.count(b"\n", 0, m.start()) + 1, "Contraseña incrustada en URL"))

    # 2b. Metadatos EXIF en imágenes (pueden contener GPS/autor/dispositivo).
    # JPEG: SOI + APP1 con cabecera Exif\0\0
    if data[:2] == b"\xff\xd8" and b"Exif\x00\x00" in data[:131072]:
        hallazgos.append((1, "Imagen JPEG con metadatos EXIF (puede contener GPS/autor/dispositivo)"))
    # PNG: chunk eXIf
    if data[:8] == b"\x89PNG\r\n\x1a\n" and b"eXIf" in data[:131072]:
        hallazgos.append((1, "Imagen PNG con metadatos EXIF (puede contener GPS/autor/dispositivo)"))

    if b"\0" in data[:8192]:
        return deduplicar(hallazgos)  # binario: solo reglas de bytes de alta precisión

    texto = data.decode("utf-8", errors="ignore")

    for numero, linea in enumerate(texto.splitlines(), 1):
        low_linea = linea.lower()
        if MARCA_PERMITIR in linea or any(p in low_linea for p in cfg.permitir_global):
            continue

        # 3a. Datos personales automáticos y términos locales
        for motivo, rx in cfg.patrones_personales:
            if rx.search(linea):
                hallazgos.append((numero, motivo))

        # 3b/3c. Heurísticas solo en archivos propios (vendor/ se respeta sin parchear)
        if not en_vendor:
            for m in REGEX_EMAIL.finditer(linea):
                email, dominio = m.group(0), m.group(1).lower()
                if dominio not in DOMINIOS_EMAIL_PERMITIDOS and not email.lower().endswith(".invalid"):
                    hallazgos.append((numero, "Dirección de email en archivo (%s…@…)" % email[:2]))

            for m in REGEX_ASIGNACION.finditer(linea):
                v_raw = m.group(2)
                v_clean = v_raw.strip().strip("'\"").rstrip(".,;:)]}").lower()
                if not v_clean or v_raw[0] in ("$", "`", "%", "{", "<", "(", "\\"):
                    continue
                if v_clean in PLACEHOLDERS_PASSWORD or len(v_clean) < 6:
                    continue
                if re.fullmatch(r"[0-9]+", v_clean):  # puertos/PINs numéricos en ejemplos
                    continue
                hallazgos.append((numero, "Posible contraseña/secreto literal asignado a '%s'" % m.group(1)))

    return deduplicar(hallazgos)


def deduplicar(hallazgos):
    vistos = set()
    salida = []
    for item in hallazgos:
        if item not in vistos:
            vistos.add(item)
            salida.append(item)
    salida.sort(key=lambda x: x[0])
    return salida


def escanear_lista(items, cfg):
    total = 0
    for ruta, data in items:
        for linea, motivo in escanear_contenido(ruta, data, cfg):
            print("  [DATO SENSIBLE] %s:%d  %s" % (ruta, linea, motivo))
            total += 1
    return total


def self_test():
    """Prueba detector (falsos positivos/negativos), modos staged/pre-push y hooks git reales."""
    if _self_test_unidad() != 0:
        return 1
    return self_test_git_e2e()


def _self_test_unidad():
    """Parte unitaria: reglas del detector y funciones de listado en git temporal."""
    fallos = []
    pass_fuerte = "X7k9P2mQ8vN4"
    tok_gh = "ghp_" + "a1B2c3" * 5

    cfg = Configuracion(auto_local=False, extra=["nombre" + "PersonalPrueba"])
    priv_begin = "-----BEGIN " + "OPENSSH " + "PRIVATE KEY" + "-----"
    tok_aws = "AKIA" + "ABCDEFGHJKLMNOPQRSTUVWXYZ1234567890"[:16]
    tok_sk = "sk" + "-" + "Z9y8X7" * 5
    jwt = "eyJhbGciOiJIUzI1NiJ9" + "." + "eyJzdWIiOiIxMjM0NTY3ODkwIn0" + "." + "SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJVadQssw5c"

    # JPEG mínimo con segmento APP1 EXIF (sin GPS real, solo marcador Exif\0\0)
    jpeg_exif = b"\xff\xd8\xff\xe1\x00\x10Exif\x00\x00II*\x00\x08\x00\x00\x00\xff\xd9"
    png_exif = b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0aeXIf\x00\x00\x00\x00IEND\xaeB`\x82"
    casos_malos = [
        ("clave_ssh_contenido", "clave.txt", priv_begin + "\nabc123\n"),
        ("nombre_id_rsa", "id_rsa", "contenido cualquiera\n"),
        ("nombre_dot_env", ".env", "DEBUG=1\n"),
        ("nombre_pem", "servidor.pem", "texto\n"),
        ("nombre_host_key", "ssh_host_ed25519_key", "texto\n"),
        ("nombre_shadow", "etc/shadow", "root:x:0:0::/root:/bin/sh\n"),
        ("token_github", "script.sh", "TOKEN=" + tok_gh + "\n"),
        ("token_github_en_binario", "imagen.jpg", b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x00" + tok_gh.encode() + b"\n"),
        ("jpeg_con_exif", "foto.jpg", jpeg_exif),
        ("png_con_exif", "foto.png", png_exif),
        ("token_aws", "config.txt", "aws = " + tok_aws + "\n"),
        ("token_sk", "notas.md", "clave: " + tok_sk + "\n"),
        ("jwt", "notas.md", jwt + "\n"),
        ("url_pass", "notas.md", "https://usuario:" + pass_fuerte + "@interno.example.net/repo\n"),
        ("password_literal", "run.sh", "PASSWORD='" + pass_fuerte + "'\n"),
        ("contraseña_literal", "conf.ini", "contraseña = " + pass_fuerte + "\n"),
        ("api_key_literal", "a.conf", 'api_key = "' + pass_fuerte + 'Abcd"\n'),
        ("email_propio", "docs.md", "Contacto: alguien" + "@" + "dominio-personal.net\n"),
        ("palabra_extra", "notas.txt", "Texto con nombre" + "PersonalPrueba" + " aquí.\n"),
        ("home_usuario", "ruta.txt", "Copia esto en /home/cuenta_secreta_test/archivo.txt\n"),
        ("dato_en_vendor_nombre_no", "vendor/x/notas.txt", "password = '" + pass_fuerte + "'\n"),  # esperado: NO detecta
    ]

    cfg_home = Configuracion(auto_local=False, extra=["/home/cuenta_secreta_test"])
    for nombre, rel, contenido in casos_malos[:-1]:
        usar_cfg = cfg_home if nombre == "home_usuario" else cfg
        b = contenido if isinstance(contenido, bytes) else contenido.encode("utf-8")
        if not escanear_contenido(rel if nombre != "nombre_shadow" else rel, b, usar_cfg):
            fallos.append("NO detectó caso malo: " + nombre)

    # vendor/ no aplica reglas 3b/3c, pero sí las de bytes (tokens/claves)
    if escanear_contenido("vendor/x/notas.txt", casos_malos[-1][2].encode(), cfg):
        fallos.append("Falso positivo de asignación en vendor/")
    if not escanear_contenido("vendor/x/notas.txt", ("ghp_" + "z9" * 15).encode(), cfg):
        fallos.append("vendor/ debería seguir detectando tokens de alta precisión")

    # auto_local=True detecta el usuario real y el email de git sin escribirlos en el código
    cfg_real = Configuracion(auto_local=True)
    try:
        mi_usuario = pwd.getpwuid(os.getuid()).pw_name
    except Exception:
        mi_usuario = ""
    if mi_usuario and mi_usuario.lower() not in USUARIOS_GENERICOS:
        if not escanear_contenido("t.txt", ("ruta /home/%s/prueba\n" % mi_usuario).encode(), cfg_real):
            fallos.append("auto_local no detectó /home/<usuario_real>")
        if len(mi_usuario) >= 4 and not escanear_contenido("t.txt", ("dueño: %s\n" % mi_usuario).encode(), cfg_real):
            fallos.append("auto_local no detectó el nombre de usuario real")

    casos_buenos = [
        ("script.sh", 'PASSWORD="$PASSWORD"\ncontraseña="<elegir una>"\npasswd=${PASS:-}\ntoken=$(leer_token)\n'),
        ("script2.sh", 'if [ -n "$PASSWORD" ]; then chpasswd; fi\nNOPASSWD: ALL\n'),
        ("docs.md", "Rutas: /home/usuario, /home/$USER, /home/deb4me, /root/.ssh, /home/*/.cache\n"),
        ("docs2.md", "Email de contacto: soporte@example.com y test@example.org\n"),
        ("docs3.md", "URL https://example.com/descargar y https://user:password@example.com/\n"),
        ("id_ed25519.pub", "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINotAPrivateKeyJustPublicDataExample\n"),
        (".env.example", "API_KEY=tu_api_key_aqui\nPASSWORD=changeme\nTOKEN=<pegar-token>\n"),
        ("conf.ini", "password = password\nsecret = placeholder\ntoken = null\npasswd = xxxx\n"),
        ("jpeg_sin_exif", b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00H\x00H\x00\x00\xff\xd9".decode('latin1')),
    ]
    for rel, contenido in casos_buenos:
        hs = escanear_contenido("docs/" + rel, contenido.encode("utf-8"), cfg)
        if hs:
            fallos.append("Falso positivo en caso bueno %s: %s" % (rel, hs))

    # Allowlist local (!término) suprime solo las líneas que la contienen
    cfg_allow = Configuracion(auto_local=False, extra=["PalabraSecretaXYZ"],
                              permitir=["documentado en ejemplo"], local_file="/no/existe")
    hs = escanear_contenido("ok.txt", b"PalabraSecretaXYZ documentado en ejemplo\nPalabraSecretaXYZ suelta\n", cfg_allow)
    if len(hs) != 1 or hs[0][0] != 2:
        fallos.append("Allowlist por línea no funcionó: %s" % hs)

    # Marcador inline exime heurísticas, pero jamás un token real
    hs_inline = escanear_contenido(
        "t.txt",
        ("password='%s'  # %s\nTOKEN=%s  # %s\n" % (pass_fuerte, MARCA_PERMITIR, tok_gh, MARCA_PERMITIR)).encode(),
        cfg,
    )
    if len(hs_inline) != 1 or "GitHub" not in hs_inline[0][1]:
        fallos.append("Marcador inline no respetó la distinción heurística/token: %s" % hs_inline)

    # --- Integración real con git en un repo temporal aislado (índice y pre-push) ---
    with tempfile.TemporaryDirectory(prefix="ds-git-") as tmp:
        env_iso = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        env_iso.update({"HOME": tmp, "GIT_CONFIG_NOSYSTEM": "1"})
        remoto = os.path.join(tmp, "remoto.git")
        local = os.path.join(tmp, "local")
        subprocess.run(["git", "init", "-q", "--bare", remoto], check=True, env=env_iso)
        subprocess.run(["git", "init", "-q", "-b", "main", local], check=True, env=env_iso)
        for k, v in (("user.email", "test@example.com"), ("user.name", "Test")):
            subprocess.run(["git", "-C", local, "config", k, v], check=True, env=env_iso)

        def git_l(*args):
            return subprocess.run(["git", "-C", local] + list(args), check=True, capture_output=True, env=env_iso)

        with open(os.path.join(local, "limpio.sh"), "w") as f:
            f.write('#!/bin/sh\npassword="$1"\n')
        git_l("add", "limpio.sh")
        git_l("commit", "-q", "-m", "base")
        git_l("remote", "add", "origin", remoto)
        git_l("push", "-q", "origin", "main")
        # Actualizar ref remota local para que rev-list --not --remotes sepa qué hay en remoto
        git_l("fetch", "-q", "origin")

        # 1) --staged mira el ÍNDICE aunque el worktree ya esté limpio
        malo = os.path.join(local, "secreto.txt")
        with open(malo, "w") as f:
            f.write(tok_gh + "\n")
        git_l("add", "secreto.txt")
        with open(malo, "w") as f:
            f.write("ya limpio en worktree\n")

        staged_items = listar_staged(repo=local)
        cfg_st = Configuracion(auto_local=False, local_file="/no/existe")
        encontrados_staged = sum(len(escanear_contenido(r, b, cfg_st)) for r, b in staged_items)
        if encontrados_staged < 1:
            fallos.append("listar_staged no detectó el token presente solo en el índice")

        # 2) --pre-push detecta un secreto añadido en C1 y borrado en C2 (HEAD limpio)
        git_l("commit", "-q", "-m", "añade secreto")
        git_l("rm", "-q", "-f", "secreto.txt")
        git_l("commit", "-q", "-m", "retira secreto (HEAD limpio)")
        local_sha = git_l("rev-parse", "HEAD").stdout.decode().strip()
        remoto_sha = git_l("rev-parse", "origin/main").stdout.decode().strip()
        entrada_pp = "refs/heads/main %s refs/heads/main %s\n" % (local_sha, remoto_sha)
        pp_items = listar_pre_push(entrada_pp, repo=local)
        encontrados_pp = sum(len(escanear_contenido(r, b, cfg_st)) for r, b in pp_items)
        if encontrados_pp < 1:
            fallos.append("listar_pre_push no detectó el secreto en commit intermedio con HEAD limpio")
        if not any(r == "secreto.txt" for r, _ in pp_items):
            fallos.append("listar_pre_push no incluyó secreto.txt en los blobs revisados")

        # Push normal sin commits nuevos -> nada que escanear
        git_l("push", "-q", "origin", "main")
        git_l("fetch", "-q", "origin")
        local_sha2 = git_l("rev-parse", "HEAD").stdout.decode().strip()
        entrada_pp2 = "refs/heads/main %s refs/heads/main %s\n" % (local_sha2, local_sha2)
        if listar_pre_push(entrada_pp2, repo=local) != []:
            fallos.append("listar_pre_push devolvió contenido cuando no hay nada nuevo que subir")

    if fallos:
        for f in fallos:
            print("  [SELF-TEST FAIL] %s" % f, file=sys.stderr)
        return 1
    print("self-test OK: detector + modos --staged/--pre-push verificados en repo temporal.")
    return 0


def self_test_git_e2e():
    """Prueba los hooks reales (pre-commit y pre-push) y instalar-hooks.sh con git de verdad.

    Aísla HOME y la config del sistema para que la configuración global del equipo
    (firmas, hooksPath globales, templates) no influya en los resultados.
    """
    fallos = []
    tok_gh = "ghp_" + "QwErTy" * 5
    raiz_real = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))

    with tempfile.TemporaryDirectory(prefix="ds-e2e-") as tmp:
        home_tmp = os.path.join(tmp, "home")
        os.makedirs(home_tmp)
        env_limpio = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        env_limpio.update({
            "HOME": home_tmp,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_TERMINAL_PROMPT": "0",
            "DEB4ME_SIN_AUTO_LOCAL": "1",  # en e2e probamos tokens/locales sin depender del usuario del host
        })
        # Sin los 3 scripts versionados aún en el repo temporal, instalar-hooks.sh los busca en tests/:
        repo = os.path.join(tmp, "clon")
        remoto = os.path.join(tmp, "remoto.git")
        os.makedirs(os.path.join(repo, "tests", "hooks"), exist_ok=True)
        for rel in ("tests/datos-sensibles.py", "tests/instalar-hooks.sh",
                    "tests/hooks/pre-commit", "tests/hooks/pre-push"):
            dst = os.path.join(repo, rel)
            with open(os.path.join(raiz_real, rel), "rb") as src, open(dst, "wb") as out:
                out.write(src.read())
            os.chmod(dst, 0o755)

        def run(args, cwd=repo, entrada=None):
            return subprocess.run(args, cwd=cwd, env=env_limpio, input=entrada,
                                  capture_output=True, text=True)

        subprocess.run(["git", "init", "-q", "--bare", remoto], check=True, env=env_limpio)
        r = run(["git", "init", "-q", "-b", "main"])
        if r.returncode != 0:
            return ["No se pudo crear repo e2e: " + r.stderr]
        run(["git", "config", "user.email", "test@example.com"])
        run(["git", "config", "user.name", "Tester"])
        run(["git", "remote", "add", "origin", remoto])

        # .gitignore con la lista local privada, como en el repo real
        with open(os.path.join(repo, ".gitignore"), "w") as f:
            f.write("tests/.datos-sensibles.local\n")

        # instalar-hooks.sh: --estado -> activar -> --estado
        if run([os.path.join(repo, "tests/instalar-hooks.sh"), "--estado"]).returncode != 0:
            fallos.append("instalar-hooks.sh --estado falló")
        r = run([os.path.join(repo, "tests/instalar-hooks.sh")])
        if r.returncode != 0 or run(["git", "config", "core.hooksPath"]).stdout.strip() != "tests/hooks":
            fallos.append("instalar-hooks.sh no activó core.hooksPath=tests/hooks: " + r.stderr)

        # No sobrescribir un core.hooksPath ajeno
        run(["git", "config", "core.hooksPath", "otros-hooks"])
        if run([os.path.join(repo, "tests/instalar-hooks.sh")]).returncode == 0:
            fallos.append("instalar-hooks.sh sobrescribió un core.hooksPath ajeno")
        run(["git", "config", "core.hooksPath", "tests/hooks"])

        # 1) Commit limpio pasa
        with open(os.path.join(repo, "app.sh"), "w") as f:
            f.write('#!/bin/sh\necho "hola"\n')
        run(["git", "add", "app.sh", ".gitignore", "tests/"])
        r = run(["git", "commit", "-q", "-m", "inicial limpio"])
        if r.returncode != 0:
            fallos.append("Commit limpio bloqueado por pre-commit: " + r.stdout + r.stderr)

        # 2) Commit con token es bloqueado y NO imprime el token en el mensaje
        with open(os.path.join(repo, "token.txt"), "w") as f:
            f.write("token = " + tok_gh + "\n")
        run(["git", "add", "token.txt"])
        r = run(["git", "commit", "-q", "-m", "intento con token"])
        salida_total = r.stdout + r.stderr
        if r.returncode == 0:
            fallos.append("pre-commit dejó pasar un commit con token de GitHub")
        if tok_gh in salida_total:
            fallos.append("El mensaje del hook imprimió el token completo (fuga en logs)")

        # 3) Commit con nombre prohibido en tests/.datos-sensibles.local también se bloquea
        with open(os.path.join(repo, "tests/.datos-sensibles.local"), "w") as f:
            f.write("DatoPrivadoLocalXYZ\n")
        # La lista local no se añade al índice (está ignorada)
        run(["git", "reset", "-q", "token.txt"])
        with open(os.path.join(repo, "nota.txt"), "w") as f:
            f.write("referencia a DatoPrivadoLocalXYZ\n")
        run(["git", "add", "nota.txt"])
        if run(["git", "commit", "-q", "-m", "con dato local"]).returncode == 0:
            fallos.append("pre-commit ignoró tests/.datos-sensibles.local")
        run(["git", "reset", "-q", "nota.txt"])
        os.remove(os.path.join(repo, "nota.txt"))
        os.remove(os.path.join(repo, "tests/.datos-sensibles.local"))

        # 4) Push: secreto añadido en C1 y borrado en C2 (HEAD limpio) debe ser bloqueado por pre-push
        run(["git", "reset", "-q"])
        with open(os.path.join(repo, "borrable.txt"), "w") as f:
            f.write(tok_gh + "\n")
        run(["git", "add", "borrable.txt"])
        run(["git", "commit", "-q", "--no-verify", "-m", "C1 con secreto (--no-verify)"])
        run(["git", "rm", "-q", "borrable.txt"])
        run(["git", "commit", "-q", "-m", "C2 borra secreto"])
        r = run(["git", "push", "origin", "main"])
        salida_push = r.stdout + r.stderr
        if r.returncode == 0:
            fallos.append("pre-push dejó subir un commit intermedio que contenía un token")
        if tok_gh in salida_push:
            fallos.append("El mensaje de pre-push imprimió el token completo")
        ls_remote = run(["git", "ls-remote", "origin"]).stdout
        if "refs/heads/main" in ls_remote:
            fallos.append("El push bloqueado llegó a crear la rama en el remoto")

        # 5) Push limpio (sin commits con secretos pendientes) sí sube
        # Reescribimos la rama local sin el commit del secreto para simular historial limpio
        run(["git", "reset", "-q", "--hard", "HEAD~2"])
        with open(os.path.join(repo, "limpio2.txt"), "w") as f:
            f.write("contenido totalmente limpio\n")
        run(["git", "add", "limpio2.txt"])
        run(["git", "commit", "-q", "-m", "commit limpio para subir"])
        r = run(["git", "push", "origin", "main"])
        if r.returncode != 0:
            fallos.append("pre-push bloqueó un push limpio: " + r.stdout + r.stderr)
        if "refs/heads/main" not in run(["git", "ls-remote", "origin"]).stdout:
            fallos.append("El push limpio no creó la rama en el remoto")

        # 6) --desactivar quita core.hooksPath y deja de bloquear
        run([os.path.join(repo, "tests/instalar-hooks.sh"), "--desactivar"])
        if run(["git", "config", "core.hooksPath"]).stdout.strip() == "tests/hooks":
            fallos.append("instalar-hooks.sh --desactivar no quitó core.hooksPath")

    if fallos:
        for f in fallos:
            print("  [SELF-TEST E2E FAIL] %s" % f, file=sys.stderr)
        return 1
    print("self-test E2E OK: hooks git pre-commit/pre-push e instalar-hooks.sh verificados de extremo a extremo.")
    return 0


def main():
    ap = argparse.ArgumentParser(description="Detector de contraseñas, tokens y datos personales")
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--staged", action="store_true", help="Escanear lo que hay en el índice de git (pre-commit)")
    g.add_argument("--pre-push", action="store_true", help="Escanear commits del stdin de pre-push")
    g.add_argument("--archivos", nargs="+", metavar="RUTA", help="Escanear archivos o directorios dados")
    g.add_argument("--self-test", action="store_true", help="Ejecutar prueba interna")
    ap.add_argument("--sin-auto-local", action="store_true",
                    help="No usar usuario/hostname/email local automáticamente")
    args = ap.parse_args()

    if args.self_test:
        return self_test()

    if args.staged:
        items = listar_staged()
    elif args.pre_push:
        items = listar_pre_push(sys.stdin.read())
    elif args.archivos:
        items = listar_rutas_disco(args.archivos)
    else:
        items = listar_worktree()

    cfg = Configuracion(auto_local=False if args.sin_auto_local else None)
    total = escanear_lista(items, cfg)
    if total:
        print("\nBloqueado: %d posible(s) dato(s) sensible(s) en %d archivo(s) revisado(s)." % (total, len(items)))
        print("Revisa el archivo/línea indicados (el valor del secreto se omite en el mensaje).")
        print("Si es un falso positivo, añade una excepción en tests/.datos-sensibles.local (línea `!texto`),")
        print("que está en .gitignore y no se publica. Para saltarte un hook: git commit/push --no-verify.")
        return 1
    print("OK: %d archivo(s)/versión(es) revisados sin contraseñas, tokens ni datos personales." % len(items))
    return 0


if __name__ == "__main__":
    sys.exit(main())
