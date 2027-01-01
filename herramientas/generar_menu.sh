#!/usr/bin/env bash
# generar_menu.sh — escribe los menús GRUB (UEFI/ISO) y Syslinux (BIOS)
# de Deb4me (ISO live) con opciones claras: probar (mínimo/estándar), modo seguro
# y persistencia. Sin instalador al disco: la instalación la hace Debian oficial.
# Uso: generar_menu.sh <directorio_binary> [nombre_iso]

set -euo pipefail

BIN_DIR="${1:-}"
[ -n "$BIN_DIR" ] && [ -d "$BIN_DIR" ] || { printf 'Uso: %s <directorio_binary>\n' "$0" >&2; exit 2; }

# En live-build, los archivos del kernel/initrd se llaman vmlinuz-<flavour> e
# initrd.img-<flavour>. El hook de binary crea estos dos enlaces estables.
mkdir -p "$BIN_DIR/live" "$BIN_DIR/boot/grub" "$BIN_DIR/isolinux"
ensure_symlink() {
    local target="$1" link="$2" candidato
    if [ -e "$link" ] || [ -L "$link" ]; then return 0; fi
    candidato=$(find "$BIN_DIR/live" -maxdepth 1 -name "$target*" -type f | head -1 || true)
    [ -n "$candidato" ] || { printf '[deb4me] No encuentro %s en %s/live\n' "$target" "$BIN_DIR" >&2; exit 1; }
    ln -s "$(basename "$candidato")" "$link"
}
ensure_symlink vmlinuz "$BIN_DIR/live/vmlinuz"
ensure_symlink initrd.img "$BIN_DIR/live/initrd.img"

# Sin 'quiet' para que cualquier error de arranque sea visible en pantalla
COMMON="boot=live components username=deb4me hostname=deb4me"
KERNEL="/live/vmlinuz"
INITRD="/live/initrd.img"

# ---------- GRUB (arranque UEFI y ISO híbrida) ----------
cat > "$BIN_DIR/boot/grub/grub.cfg" <<EOF
# Deb4me — menú GRUB generado por herramientas/generar_menu.sh
set default=0
set timeout=30
set menu_color_normal=white/black
set menu_color_highlight=black/light-gray
insmod part_msdos
insmod part_gpt
insmod iso9660
search --set=root --file /.disk/info

menuentry 'Probar Deb4me — Mínimo (equipos antiguos, sin instalar) [deb4me / deb4me]' {
    linux  $KERNEL $COMMON deb4me.profile=minimo
    initrd $INITRD
}
menuentry 'Probar Deb4me — Estándar liviano (sin instalar) [deb4me / deb4me]' {
    linux  $KERNEL $COMMON deb4me.profile=estandar
    initrd $INITRD
}
menuentry 'Modo seguro (nomodeset, perfil mínimo) [deb4me / deb4me]' {
    linux  $KERNEL $COMMON deb4me.profile=minimo nomodeset
    initrd $INITRD
}
menuentry 'Persistencia — guardar cambios en USB (conserva perfil) [deb4me / deb4me]' {
    linux  $KERNEL $COMMON persistence
    initrd $INITRD
}
EOF

# loopback.cfg: mismo menú sin 'search' (lo usa GRUB desde ISO en Ventoy/QEMU)
grep -v '^search ' "$BIN_DIR/boot/grub/grub.cfg" > "$BIN_DIR/boot/grub/loopback.cfg"

# ---------- Syslinux (arranque BIOS) ----------
cat > "$BIN_DIR/isolinux/isolinux.cfg" <<EOF
# Deb4me — menú Syslinux generado por herramientas/generar_menu.sh
DEFAULT probar_minimo
TIMEOUT 300
PROMPT 0
UI vesamenu.c32
MENU TITLE Deb4me live - usuario: deb4me / clave: deb4me
MENU BACKGROUND splash.png
MENU COLOR title 1;36;40 #ffffffff #00000000 std
MENU COLOR sel   7;37;40 #ff000000 #ffffe000 std

LABEL probar_minimo
    MENU LABEL Probar Deb4me - Minimo (equipos antiguos, sin instalar)
    KERNEL $KERNEL
    APPEND initrd=$INITRD $COMMON deb4me.profile=minimo

LABEL probar_estandar
    MENU LABEL Probar Deb4me - Estandar liviano (sin instalar)
    KERNEL $KERNEL
    APPEND initrd=$INITRD $COMMON deb4me.profile=estandar

LABEL seguro
    MENU LABEL Modo seguro (nomodeset, perfil minimo)
    KERNEL $KERNEL
    APPEND initrd=$INITRD $COMMON deb4me.profile=minimo nomodeset

LABEL persistencia
    MENU LABEL Persistencia - guardar cambios en USB (conserva perfil)
    KERNEL $KERNEL
    APPEND initrd=$INITRD $COMMON persistence
EOF

printf '[deb4me] Menús de arranque escritos en %s\n' "$BIN_DIR"
