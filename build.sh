#!/usr/bin/env bash
# build.sh — construye la ISO híbrida BIOS+UEFI de Deb4me con live-build
# Requiere ejecutarse como root en Debian 13 con live-build instalado.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(tr -d '[:space:]' < "$REPO/VERSION")"
BUILD_DIR="${BUILD_DIR:-$REPO/build}"
OUT_DIR="${OUT_DIR:-$(dirname "$REPO")}"
LOG="${LOG:-$REPO/build.log}"
SOLO_CONFIG=0

for arg in "$@"; do
    case "$arg" in
        --config-only) SOLO_CONFIG=1 ;;
        --clean)
            rm -rf -- "$BUILD_DIR" "$LOG"
            printf '[deb4me] Limpieza completada.\n'
            exit 0
            ;;
        -h|--help)
            cat <<EOF
build.sh — construye Deb4me $VERSION (ISO híbrida BIOS+UEFI)

Uso: sudo ./build.sh [opciones]
  --config-only   Prepara el directorio de live-build sin ejecutar lb build
  --clean         Borra build/ y build.log
  --help          Muestra esta ayuda

Variables: BUILD_DIR, OUT_DIR, LOG
Entregables: \$OUT_DIR/Deb4me-$VERSION-amd64.iso y \$OUT_DIR/Deb4me-$VERSION-amd64.iso.sha256
EOF
            exit 0
            ;;
        *) printf '[deb4me] Opción desconocida: %s\n' "$arg" >&2; exit 2 ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    printf '[deb4me] Este script necesita root (live-build). Usa: sudo ./build.sh\n' >&2
    exit 1
fi

# Garantía: la ISO no incluye ningún paquete de Samba
if grep -riE '(^|[[:space:]])(samba|smbd|nmbd|samba-client|samba-common|cifs-utils|winbind)([[:space:]]|$)' \
    "$REPO/config/package-lists" >/dev/null; then
    printf '[deb4me] ERROR: hay paquetes de Samba en config/package-lists\n' >&2
    exit 1
fi

faltan=0
for cmd in lb debootstrap xorriso mksquashfs grub-mkimage mcopy; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        printf '[deb4me] Falta %s\n' "$cmd" >&2
        faltan=1
    fi
done
[ "$faltan" -eq 0 ] || {
    printf '[deb4me] Instala: sudo apt install live-build debootstrap xorriso squashfs-tools \\\n' >&2
    printf '    grub-efi-amd64-bin grub-pc-bin syslinux-common mtools\n' >&2
    exit 1
}

printf '[deb4me] Preparando %s ...\n' "$BUILD_DIR"
rm -rf -- "$BUILD_DIR"
mkdir -p "$BUILD_DIR/config/includes.chroot"

# ---------- Configuración de live-build ----------
FLAGS=(
    noauto
    --distribution trixie
    --architectures amd64
    --binary-images iso-hybrid
    --bootappend-live "username=deb4me hostname=deb4me"
    --image-name "Deb4me-$VERSION-amd64"
    --iso-application "Deb4me"
    --iso-volume "Deb4me $VERSION"
    --iso-preparer "Deb4me"
    --iso-publisher "Deb4me"
    --debian-installer none
    --source false
    --updates true
    --security true
    --backports false
    --apt-indices true
    # Los firmware WiFi están en non-free-firmware (Debian 12+)
    --archive-areas "main non-free-firmware"
    --mirror-bootstrap http://deb.debian.org/debian
    --mirror-chroot http://deb.debian.org/debian
    --mirror-chroot-security http://security.debian.org/debian-security
)
# BIOS + UEFI cuando la versión de live-build lo soporta
HELP_LB="$(lb config --help 2>/dev/null || true)"
case "$HELP_LB" in
    *--bootloaders*) FLAGS+=(--bootloaders syslinux,grub-efi) ;;
esac

(cd "$BUILD_DIR" && lb config "${FLAGS[@]}")

# ---------- Overlays del repositorio ----------
cp -a "$REPO/config/package-lists" "$BUILD_DIR/config/"
cp -a "$REPO/config/hooks" "$BUILD_DIR/config/"
cp -a "$REPO/config/includes.binary" "$BUILD_DIR/config/"
cp -a "$REPO/config/includes.chroot/." "$BUILD_DIR/config/includes.chroot/"

# Precargar /etc/skel antes de que live-config cree al usuario deb4me;
# el hook 1160-deb4me sobrescribe la configuración con el perfil elegido.
# Se precarga el perfil MINIMO (por defecto de la ISO) para coherencia.
mkdir -p "$BUILD_DIR/config/includes.chroot/etc/skel/bin"
cp -a "$REPO/perfiles/common/etc/skel/." "$BUILD_DIR/config/includes.chroot/etc/skel/"
cp -a "$REPO/perfiles/minimo/etc/skel/." "$BUILD_DIR/config/includes.chroot/etc/skel/"
# Accesos visibles en el home del usuario live (además de los dotfiles)
# atajos queda unificado: ~/bin/atajos es un enlace al binario del sistema.
ln -sfn /usr/local/bin/atajos \
    "$BUILD_DIR/config/includes.chroot/etc/skel/bin/atajos"
install -m 755 "$REPO/herramientas/stk" \
    "$BUILD_DIR/config/includes.chroot/etc/skel/bin/stk"
install -m 755 "$REPO/herramientas/deb4me-config-instalacion" \
    "$BUILD_DIR/config/includes.chroot/etc/skel/bin/deb4me-config-instalacion"
install -m 644 "$REPO/docs/GUIA-DE-INICIO.md" \
    "$BUILD_DIR/config/includes.chroot/etc/skel/GUIA-DE-INICIO.md"
install -m 644 "$REPO/docs/WIFI.md" \
    "$BUILD_DIR/config/includes.chroot/etc/skel/WIFI.md"
# Copia del sistema de las guías (ruta que usan bienvenida, atajos, deb4me-guias y deb4me-wifi)
mkdir -p "$BUILD_DIR/config/includes.chroot/usr/local/share/doc/deb4me"
install -m 644 "$REPO"/docs/*.md \
    "$BUILD_DIR/config/includes.chroot/usr/local/share/doc/deb4me/"

DEST="$BUILD_DIR/config/includes.chroot/usr/local/share/deb4me"
mkdir -p "$DEST"
cp -a "$REPO/perfiles" "$REPO/herramientas" "$REPO/docs" "$REPO/config" "$DEST/"
[ -d "$REPO/paquetes-sistema" ] && cp -a "$REPO/paquetes-sistema" "$DEST/"
cp -a "$REPO/vendor/stk" "$DEST/stk"
cp -a "$REPO/VERSION" "$REPO/README.md" "$DEST/"

# Herramientas y sesión X propias ya presentes en la ISO viva (sin depender del hook)
mkdir -p "$BUILD_DIR/config/includes.chroot/usr/local/bin" \
         "$BUILD_DIR/config/includes.chroot/usr/share/xsessions"
cp -a "$REPO/herramientas/." "$BUILD_DIR/config/includes.chroot/usr/local/bin/"
install -m 644 "$REPO/perfiles/common/usr/share/xsessions/deb4me.desktop" \
    "$BUILD_DIR/config/includes.chroot/usr/share/xsessions/deb4me.desktop"

# El hook binary necesita generar_menu.sh dentro del árbol de construcción
mkdir -p "$BUILD_DIR/config/includes.chroot/usr/local/share/deb4me/herramientas"
cp -a "$REPO/herramientas/generar_menu.sh" "$BUILD_DIR/config/includes.chroot/usr/local/share/deb4me/herramientas/"

chown -R root:root "$BUILD_DIR/config/includes.chroot" \
                     "$BUILD_DIR/config/includes.binary" \
                     "$BUILD_DIR/config/hooks" \
                     "$BUILD_DIR/config/package-lists"
chmod 755 "$BUILD_DIR/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
          "$BUILD_DIR/config/hooks/normal/0900-deb4me-boot.binary" \
          "$BUILD_DIR/config/includes.chroot/usr/local/share/deb4me/herramientas/"* \
          "$BUILD_DIR/config/includes.chroot/usr/local/bin/"*
chmod 440 "$BUILD_DIR/config/includes.chroot/etc/sudoers.d/deb4me"
chmod 644 "$BUILD_DIR/config/includes.chroot/usr/share/xsessions/deb4me.desktop"

if [ "$SOLO_CONFIG" -eq 1 ]; then
    printf '[deb4me] Configuración lista en %s (sin construir ISO).\n' "$BUILD_DIR"
    exit 0
fi

printf '[deb4me] Construyendo ISO (registro: %s) ...\n' "$LOG"
(cd "$BUILD_DIR" && lb build) 2>&1 | tee "$LOG"

ISO="$(find "$BUILD_DIR" -maxdepth 1 -name '*.iso' -type f | head -1 || true)"
[ -n "$ISO" ] || { printf '[deb4me] No se generó ninguna ISO; revisa %s\n' "$LOG" >&2; exit 1; }

mkdir -p "$OUT_DIR"
DESTINO="$OUT_DIR/Deb4me-$VERSION-amd64.iso"
mv -f "$ISO" "$DESTINO"
SUMA="$DESTINO.sha256"
(cd "$OUT_DIR" && sha256sum "$(basename "$DESTINO")" > "$SUMA")

printf '[deb4me] Auditando ISO...\n'
if [ -f "$REPO/tests/revisar-iso.sh" ]; then
    bash "$REPO/tests/revisar-iso.sh" "$DESTINO" || {
        printf '[deb4me] ERROR: la ISO no pasó la auditoría de privacidad/estructura.\n' >&2
        exit 1
    }
else
    printf '[deb4me] AVISO: falta tests/revisar-iso.sh (se omite auditoría automática).\n' >&2
fi

printf '[deb4me] Listo: %s\n' "$DESTINO"
cat "$SUMA"
