#!/usr/bin/env bash
# revisar-iso.sh — audita una ISO Deb4me (privacidad + estructura live).
# Uso:
#   ./tests/revisar-iso.sh /ruta/Deb4me-0.5.0-amd64.iso
#   ./tests/revisar-iso.sh /ruta/filesystem.squashfs
# No requiere root. Usa temporales en disco y los limpia.

set -euo pipefail

OBJ="${1:-}"
[ -n "$OBJ" ] && [ -e "$OBJ" ] || { printf 'Uso: %s <iso|filesystem.squashfs>\n' "$0" >&2; exit 2; }

for cmd in xorriso unsquashfs python3; do
    command -v "$cmd" >/dev/null 2>&1 || { printf '[revisar] Falta %s\n' "$cmd" >&2; exit 1; }
done

TMPBASE="${TMPDIR:-/var/tmp}"
TMP="$(mktemp -d "$TMPBASE/deb4me-iso-audit.XXXXXX")"
cleanup() { rm -rf -- "$TMP"; }
trap cleanup EXIT

fail() { printf '[FAIL] %s\n' "$*" >&2; FAILS=$((FAILS+1)); }
ok()   { printf '[OK]   %s\n' "$*"; }
info() { printf '[..]   %s\n' "$*"; }
FAILS=0

ISO=""
SQ=""
case "$OBJ" in
    *.iso)
        ISO="$OBJ"
        info "Extrayendo filesystem.squashfs de la ISO..."
        xorriso -indev "$ISO" -osirrox on -extract /live/filesystem.squashfs "$TMP/filesystem.squashfs" >/dev/null 2>&1 \
            || { printf '[revisar] No se pudo extraer /live/filesystem.squashfs\n' >&2; exit 1; }
        SQ="$TMP/filesystem.squashfs"
        ;;
    *.squashfs)
        SQ="$OBJ"
        ;;
    *)
        printf '[revisar] Extensión no soportada (usa .iso o .squashfs)\n' >&2; exit 2 ;;
esac

if [ -n "$ISO" ]; then
    info "Comprobando arranque y menús dentro de la ISO..."
    xorriso -indev "$ISO" -osirrox on \
        -extract /boot/grub/grub.cfg "$TMP/grub.cfg" \
        -extract /boot/grub/loopback.cfg "$TMP/loopback.cfg" \
        -extract /isolinux/isolinux.cfg "$TMP/isolinux.cfg" >/dev/null 2>&1 || fail "No se pudieron extraer menús de la ISO"

    # El Torito / EFI
    if xorriso -indev "$ISO" -report_el_torito plain 2>/dev/null | grep -q 'El Torito boot img'; then
        ok "ISO con El Torito (arranque BIOS)"
    else
        fail "ISO sin El Torito"
    fi
    if xorriso -indev "$ISO" -report_el_torito plain 2>/dev/null | grep -q 'UEFI'; then
        ok "ISO con imagen UEFI"
    else
        fail "ISO sin imagen UEFI"
    fi
    # efi.img debe contener grub.cfg que apunta a /boot/grub/grub.cfg
    xorriso -indev "$ISO" -osirrox on -extract /boot/grub/efi.img "$TMP/efi.img" >/dev/null 2>&1 || true
    if [ -f "$TMP/efi.img" ] && command -v mcopy >/dev/null 2>&1; then
        mcopy -o -i "$TMP/efi.img" ::/boot/grub/grub.cfg "$TMP/efi-grub.cfg" >/dev/null 2>&1 || true
        if [ -f "$TMP/efi-grub.cfg" ] && grep -q 'configfile' "$TMP/efi-grub.cfg" && grep -q '/boot/grub/grub.cfg' "$TMP/efi-grub.cfg"; then
            ok "efi.img delega en /boot/grub/grub.cfg"
        else
            fail "efi.img no delega correctamente en /boot/grub/grub.cfg"
        fi
    fi

    for f in "$TMP/grub.cfg" "$TMP/loopback.cfg" "$TMP/isolinux.cfg"; do
        [ -f "$f" ] || continue
        bn="$(basename "$f")"
        if grep -qi 'deb4me.install' "$f"; then fail "$bn contiene deb4me.install (instalador retirado)"; else ok "$bn sin deb4me.install"; fi
        if grep -qi 'quiet' "$f"; then fail "$bn contiene 'quiet'"; else ok "$bn sin quiet"; fi
        # Se permite "sin instalar"; se bloquea cualquier entrada/modo de instalación real
        if grep -qiE 'instalar al disco|instalar deb4me|deb4me-instalar|debian-installer|(^|[[:space:]])d-i([[:space:]]|$)' "$f"; then
            fail "$bn contiene referencia a instalador"
        else
            ok "$bn sin menú de instalación al disco"
        fi
        if grep -qi 'persistence' "$f"; then
            fail "$bn contiene modo persistencia (retirado en 0.5.0)"
        else
            ok "$bn sin modo persistencia"
        fi
    done
    # perfil por defecto mínimo en isolinux
    if [ -f "$TMP/isolinux.cfg" ]; then
        if grep -q '^DEFAULT probar_minimo' "$TMP/isolinux.cfg"; then ok "isolinux por defecto = mínimo"; else fail "isolinux no arranca por defecto en mínimo"; fi
        if grep -q 'UI vesamenu.c32' "$TMP/isolinux.cfg"; then ok "isolinux usa vesamenu.c32"; else fail "isolinux no usa vesamenu.c32"; fi
        if grep -q 'nomodeset' "$TMP/isolinux.cfg"; then ok "isolinux incluye modo seguro nomodeset"; else fail "isolinux sin modo seguro nomodeset"; fi
    fi
    if [ -f "$TMP/grub.cfg" ]; then
        if grep -q 'set default=0' "$TMP/grub.cfg" && awk '/menuentry/{n++; if(n==1){found=1}} found && /deb4me.profile=minimo/{print; exit}' "$TMP/grub.cfg" | grep -q minimo; then
            ok "GRUB por defecto = mínimo (primera entrada)"
        else
            fail "GRUB no arranca por defecto en mínimo"
        fi
        if grep -q 'nomodeset' "$TMP/grub.cfg"; then ok "GRUB incluye modo seguro nomodeset"; else fail "GRUB sin modo seguro nomodeset"; fi
        if grep -q 'search --set=root --file /.disk/info' "$TMP/grub.cfg"; then ok "GRUB tiene search por /.disk/info"; else fail "GRUB sin search /.disk/info"; fi
    fi
    if [ -f "$TMP/loopback.cfg" ]; then
        if grep -q '^search ' "$TMP/loopback.cfg"; then fail "loopback.cfg contiene search (rompe Ventoy)"; else ok "loopback.cfg sin search"; fi
    fi
    if grep -q 'deb4me / deb4me' "$TMP/grub.cfg" && grep -q 'usuario: deb4me / clave: deb4me' "$TMP/isolinux.cfg"; then
        ok "menús muestran usuario/contraseña inicial (deb4me / deb4me)"
    else
        fail "menús sin credenciales visibles (deb4me / deb4me)"
    fi

    # Sin instalador debian oficial dentro de la ISO live
    if xorriso -indev "$ISO" -find / -name '*debian-installer*' 2>/dev/null | grep -q .; then
        fail "La ISO contiene artefactos de debian-installer"
    else
        ok "La ISO no contiene debian-installer"
    fi
fi

info "Inspeccionando rutas del squashfs..."
# Extraer ruta completa (campo 6+); para symlinks recortar antes de ' -> '
unsquashfs -ll "$SQ" 2>/dev/null | awk '{
  # formato: perms user/group size date time path [-> target]
  # el path empieza en el campo 6
  p=$6; for(i=7;i<=NF;i++){ if($i=="->") break; p=p" "$i }
  if (NR>3 && p!="") print p
}' > "$TMP/paths.txt"

# Rutas prohibidas
while IFS= read -r pat desc; do
    if grep -Eq "$pat" "$TMP/paths.txt"; then
        fail "squashfs contiene $desc ($pat)"
        grep -E "$pat" "$TMP/paths.txt" | head -5 | sed 's/^/    /' >&2 || true
    else
        ok "squashfs sin $desc"
    fi
done <<'PATS'
(^|/)\.git(/|$)	rutas .git
(^|/)\.ssh/	claves/config ssh
(^|/)(id_rsa|id_ed25519|id_ecdsa)(\.|$)	claves privadas ssh
\.bash_history$	historial bash
\.zsh_history$	historial zsh
(^|/)system-connections/	conexiones NetworkManager guardadas
deb4me-instalar	script instalador retirado
deb4me-persistencia	herramienta de persistencia retirada
(^|/)AGENTS\.md$	AGENTS.md
PATS

# Dueños no root (uid/gid >= 1000) — ignorar nogroup (65534) y sistema (<1000)
if unsquashfs -lln "$SQ" 2>/dev/null | awk 'NR>3 && $2 ~ /^[0-9]+\/[0-9]+$/ {split($2,a,"/"); uid=a[1]+0; gid=a[2]+0; if (uid>=1000 || (gid>=1000 && gid!=65534)) print}' | grep -q .; then
    fail "squashfs contiene ficheros con UID/GID >= 1000 (posible dueño del host)"
    unsquashfs -lln "$SQ" 2>/dev/null | awk 'NR>3 && $2 ~ /^[0-9]+\/[0-9]+$/ {split($2,a,"/"); uid=a[1]+0; gid=a[2]+0; if (uid>=1000 || (gid>=1000 && gid!=65534)) print}' | head -10 >&2
else
    ok "squashfs sin ficheros con UID/GID de usuario del host"
fi

# Comprobación de contenido sensible (extracción selectiva a disco)
info "Extrayendo /etc /root /usr/local /home /opt para escaneo de contenido..."
mkdir -p "$TMP/rootfs"
unsquashfs -no-progress -q -no-xattrs -d "$TMP/rootfs" "$SQ" /etc /root /home /opt /usr/local /usr/lib/live/config >/dev/null 2>&1 || true

python3 - "$TMP/rootfs" "$0" <<'PY'
import sys, os, importlib.util
root = sys.argv[1]
# Cargar escáner desde el repo (junto a este script)
script = os.path.realpath(sys.argv[2])
repo = os.path.dirname(os.path.dirname(script))
ds_path = os.path.join(repo, 'tests', 'datos-sensibles.py')
if not os.path.exists(ds_path):
    print('[FAIL] No se encontró tests/datos-sensibles.py para el escaneo')
    sys.exit(2)
spec = importlib.util.spec_from_file_location('ds', ds_path)
ds = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ds)
cfg = ds.Configuracion(auto_local=True)
total = 0
for base, dirs, files in os.walk(root, followlinks=False):
    for f in files:
        p = os.path.join(base, f)
        if os.path.islink(p) or not os.path.isfile(p): continue
        try:
            size = os.path.getsize(p)
        except OSError:
            continue
        if size > ds.MAX_BYTES_ARCHIVO: continue
        rel = 'iso' + p[len(root):]
        try:
            data = open(p, 'rb').read()
        except OSError:
            continue
        # Reglas de alta precisión (siempre)
        for motivo, rx in ds.REGEX_BYTES:
            for m in rx.finditer(data):
                print(f'  [SECRETO] {rel}:{data.count(b"\\n",0,m.start())+1}: {motivo}')
                total += 1
        for m in ds.REGEX_URL_CRED.finditer(data):
            clave = m.group(1).decode('utf-8','replace').lower().strip()
            if clave not in ds.PASSES_URL_PERMITIDOS:
                print(f'  [SECRETO] {rel}:{data.count(b"\\n",0,m.start())+1}: contraseña en URL')
                total += 1
        if b"\0" in data[:8192]:
            continue
        texto = data.decode('utf-8', errors='ignore')
        for num, linea in enumerate(texto.splitlines(), 1):
            if ds.MARCA_PERMITIR in linea:
                continue
            for motivo, rx in cfg.patrones_personales:
                if rx.search(linea):
                    print(f'  [DATO PERSONAL] {rel}:{num}: {motivo}')
                    total += 1
print(f'__TOTAL__={total}')
sys.exit(0 if total == 0 else 1)
PY
rc=$?
if [ "$rc" -eq 0 ]; then
    ok "contenido sin datos personales/secretos (reglas de alta precisión + términos locales)"
else
    fail "contenido con datos personales o secretos"
fi

# Comprobar credenciales iniciales y ausencia de persistencia en el rootfs
if [ -f "$TMP/rootfs/etc/issue" ] && grep -q 'Contraseña inicial: deb4me' "$TMP/rootfs/etc/issue" \
   && [ -f "$TMP/rootfs/usr/lib/live/config/1160-deb4me" ] \
   && grep -q 'deb4me:deb4me' "$TMP/rootfs/usr/lib/live/config/1160-deb4me" \
   && grep -q '8Ab05sVQ4LLps' "$TMP/rootfs/usr/lib/live/config/1160-deb4me" \
   && ! grep -q '/run/live/persistence' "$TMP/rootfs/usr/lib/live/config/1160-deb4me" \
   && ! grep -q '/run/deb4me/persistencia' "$TMP/rootfs/usr/lib/live/config/1160-deb4me"; then
    ok "rootfs con credenciales iniciales deb4me/deb4me y sin persistencia"
else
    fail "rootfs sin credenciales iniciales o con restos de persistencia"
fi

if [ ! -e "$TMP/rootfs/usr/local/bin/deb4me-persistencia" ] \
   && [ -x "$TMP/rootfs/usr/local/bin/bienvenida" ] \
   && ! grep -q 'deb4me-persistencia' "$TMP/rootfs/usr/local/bin/bienvenida" \
   && ! grep -q '/run/deb4me/persistencia' "$TMP/rootfs/usr/local/bin/bienvenida" \
   && [ -x "$TMP/rootfs/usr/local/bin/deb4me-session" ] \
   && ! grep -q 'deb4me-persistencia' "$TMP/rootfs/usr/local/bin/deb4me-session" \
   && ! grep -q '/run/deb4me/persistencia' "$TMP/rootfs/usr/local/bin/deb4me-session"; then
    ok "rootfs sin herramienta de persistencia ni avisos de persistencia en bienvenida/sesión"
else
    fail "rootfs conserva restos del modo persistencia"
fi

if [ -x "$TMP/rootfs/usr/local/bin/deb4me-wifi" ] \
   && grep -q 'rfkill' "$TMP/rootfs/usr/local/bin/deb4me-wifi" \
   && grep -q 'nmtui' "$TMP/rootfs/usr/local/bin/deb4me-wifi" \
   && grep -q 'with-nth=1' "$TMP/rootfs/usr/local/bin/deb4me-wifi" \
   && ! grep -q "cut -d'│'" "$TMP/rootfs/usr/local/bin/deb4me-wifi" \
   && [ -f "$TMP/rootfs/usr/local/share/doc/deb4me/WIFI.md" ] \
   && [ -f "$TMP/rootfs/etc/skel/WIFI.md" ] \
   && grep -q 'deb4me-wifi' "$TMP/rootfs/usr/local/bin/bienvenida" \
   && grep -q 'deb4me-wifi' "$TMP/rootfs/usr/local/bin/deb4me-config-instalacion"; then
    ok "rootfs con deb4me-wifi corregido, guía WIFI.md y acceso desde bienvenida/configuración"
else
    fail "rootfs sin deb4me-wifi, guía WIFI.md o integración"
fi

if [ -L "$TMP/rootfs/etc/skel/bin/atajos" ] \
   && [ "$(readlink "$TMP/rootfs/etc/skel/bin/atajos")" = "/usr/local/bin/atajos" ] \
   && [ -x "$TMP/rootfs/usr/local/bin/atajos" ] \
   && ! grep -qE '^alias atajos=' "$TMP/rootfs/etc/skel/.zshrc" 2>/dev/null; then
    ok "atajos unificado: /etc/skel/bin/atajos enlaza a /usr/local/bin/atajos"
else
    fail "atajos duplicado o enlace incorrecto en /etc/skel/bin/atajos"
fi

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
if [ -f "$REPO_DIR/VERSION" ] \
   && [ -f "$TMP/rootfs/usr/local/share/deb4me/VERSION" ] \
   && cmp -s "$REPO_DIR/VERSION" "$TMP/rootfs/usr/local/share/deb4me/VERSION"; then
    ok "raíz squashfs incluye VERSION coherente con el repositorio ($(tr -d '[:space:]' < "$REPO_DIR/VERSION"))"
elif [ ! -f "$REPO_DIR/VERSION" ]; then
    fail "falta VERSION en el repositorio"
else
    fail "VERSION de la ISO ausente o desincronizada con el repositorio"
fi

# Comprobar que hay piezas clave esperadas en la ISO live
for need in \
    squashfs-root/usr/bin/i3 \
    squashfs-root/usr/bin/firefox-esr \
    squashfs-root/usr/bin/xterm \
    squashfs-root/usr/sbin/lightdm \
    squashfs-root/usr/local/bin/wallpaper \
    squashfs-root/usr/local/bin/atajos \
    squashfs-root/usr/local/bin/deb4me-wifi \
    squashfs-root/usr/local/share/doc/deb4me/WIFI.md \
    squashfs-root/usr/local/share/deb4me/stk/stk.sh; do
    if grep -qx "$need" "$TMP/paths.txt"; then
        ok "incluye ${need#squashfs-root}"
    else
        fail "falta ${need#squashfs-root}"
    fi
done

printf '\nResultado: %s fallo(s)\n' "$FAILS"
[ "$FAILS" -eq 0 ]
