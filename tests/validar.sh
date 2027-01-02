#!/usr/bin/env bash
# validar.sh — comprobaciones sin construir ISO ni modificar el host
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FALLOS=0

ok()   { printf '  [OK]   %s\n' "$1"; }
fail() { printf '  [FAIL] %s\n' "$1"; FALLOS=$((FALLOS+1)); }

echo "=== Deb4me: validación estática ==="

# 1. Sintaxis de scripts
for f in "$REPO"/build.sh "$REPO"/herramientas/* \
         "$REPO"/config/hooks/normal/0900-deb4me-boot.binary \
         "$REPO"/config/includes.chroot/usr/lib/live/config/1160-deb4me; do
    [ -f "$f" ] || continue
    if bash -n "$f" 2>/dev/null; then ok "bash -n $(basename "$f")"; else fail "bash -n $(basename "$f")"; fi
done

# 2. Sintaxis zsh
if command -v zsh >/dev/null 2>&1; then
    if zsh -n "$REPO/perfiles/common/etc/skel/.zshrc" 2>/dev/null; then
        ok 'zsh -n .zshrc'
    else fail 'zsh -n .zshrc'; fi
else
    printf '  [SKIP] zsh no instalado\n'
fi

# 3. Configuraciones i3
if command -v i3 >/dev/null 2>&1; then
    for p in estandar minimo; do
        if i3 -C -c "$REPO/perfiles/$p/etc/skel/.config/i3/config" >/dev/null 2>&1; then
            ok "i3 -C perfil $p"
        else fail "i3 -C perfil $p"; fi
    done
else
    printf '  [SKIP] i3 no instalado\n'
fi

# 3b. Sesión X propia de Deb4me (LightDM con user-session=deb4me)
SESION_OK=1
for f in perfiles/common/etc/lightdm/lightdm.conf config/includes.chroot/etc/lightdm/lightdm.conf; do
    grep -q '^user-session=deb4me$' "$REPO/$f" || SESION_OK=0
    grep -q '^autologin-session=deb4me$' "$REPO/$f" || SESION_OK=0
    grep -q '^autologin-user=deb4me$' "$REPO/$f" || SESION_OK=0
    grep -q '^greeter-hide-users=false$' "$REPO/$f" || SESION_OK=0
    grep -q '^user-session=i3$' "$REPO/$f" && SESION_OK=0
done
[ -f "$REPO/perfiles/common/usr/share/xsessions/deb4me.desktop" ] || SESION_OK=0
grep -q 'Exec=/usr/local/bin/deb4me-session' "$REPO/perfiles/common/usr/share/xsessions/deb4me.desktop" || SESION_OK=0
[ -x "$REPO/herramientas/deb4me-session" ] || SESION_OK=0
sh -n "$REPO/perfiles/common/etc/skel/.xsession" 2>/dev/null || SESION_OK=0
grep -q 'deb4me-session' "$REPO/perfiles/common/etc/skel/.xsession" || SESION_OK=0
if [ "$SESION_OK" -eq 1 ]; then
    ok 'sesión deb4me (deb4me.desktop -> deb4me-session; .xsession como respaldo)'
else fail 'sesión deb4me'; fi

# 3b2. deb4me-session (solo live): aplica teclado XKB y lanza bienvenida una vez
if sh -n "$REPO/herramientas/deb4me-session" 2>/dev/null \
   && ! grep -q 'deb4me.install' "$REPO/herramientas/deb4me-session" \
   && ! grep -q 'deb4me-instalar' "$REPO/herramientas/deb4me-session" \
   && grep -q 'setxkbmap' "$REPO/herramientas/deb4me-session" \
   && grep -q 'deb4me-config-instalacion' "$REPO/herramientas/deb4me-session" \
   && grep -q '\.config/deb4me/configurado' "$REPO/herramientas/deb4me-session" \
   && grep -q 'exec /usr/local/bin/bienvenida' "$REPO/herramientas/deb4me-session" \
   && grep -q '\.config/bienvenida/visto' "$REPO/herramientas/deb4me-session" \
   && grep -q '/run/deb4me/persistencia' "$REPO/herramientas/deb4me-session" \
   && grep -q 'deb4me-persistencia' "$REPO/herramientas/deb4me-session" \
   && grep -q 'command -v xterm' "$REPO/herramientas/deb4me-session"; then
    ok 'deb4me-session: teclado XKB, bienvenida en live (hasta No volver a mostrar), aviso de persistencia con asistente y wizard instalado (sin instalador al disco)'
else fail 'deb4me-session: flujos de arranque'; fi

# 3b2b. deb4me-persistencia: diagnóstico y preparación de persistencia USB
PERSIST="$REPO/herramientas/deb4me-persistencia"
AYUDA_PERSIST="$(LC_ALL=C "$PERSIST" --ayuda 2>/dev/null || true)"
ESTADO_PERSIST="$(LC_ALL=C "$PERSIST" --estado 2>/dev/null || true)"
MANUAL_PERSIST="$(LC_ALL=C "$PERSIST" --manual 2>/dev/null || true)"
PARSER_PERSIST="$(bash -c '
    source "$1"
    sfdisk() {
        printf "%s\n" \
            "label: dos" \
            "/dev/sdb1 : start= 64, size= 2630816, type=0, bootable" \
            "/dev/sdb3 : start= 2630880, size= 5756928, type=83"
    }
    datos_particion_sfdisk /dev/sdb /dev/sdb3
' _ "$PERSIST" 2>/dev/null || true)"
if [ -x "$PERSIST" ] \
   && bash -n "$PERSIST" 2>/dev/null \
   && grep -q 'persistence.conf' "$PERSIST" \
   && grep -q 'mkfs.ext4' "$PERSIST" \
   && grep -q 'sfdisk' "$PERSIST" \
   && grep -q '/ union' "$PERSIST" \
   && grep -q 'MIN_LIBRE_MIB=512' "$PERSIST" \
   && grep -q 'BORRAR' "$PERSIST" \
   && grep -q -- '--manual' "$PERSIST" \
   && grep -q 'partx -a' "$PERSIST" \
   && grep -q 'verificar_persistencia' "$PERSIST" \
   && grep -q 'datos_particion_sfdisk' "$PERSIST" \
   && [ "$PARSER_PERSIST" = '2630880|5756928' ] \
   && grep -q 'sfdisk --append' <<< "$MANUAL_PERSIST" \
   && grep -q 'persistence.conf' <<< "$MANUAL_PERSIST" \
   && grep -q 'Instrucciones manuales' <<< "$MANUAL_PERSIST" \
   && ! grep -qE '(^|[^a-z])(parted|gdisk|sgdisk)([^a-z]|$)' "$PERSIST" \
   && grep -q 'Persistencia USB' "$REPO/herramientas/bienvenida" \
   && grep -qE '10\. .*No volver a mostrar' "$REPO/herramientas/bienvenida" \
   && grep -q 'sudo deb4me-persistencia' "$REPO/herramientas/bienvenida" \
   && grep -q 'deb4me-persistencia' "$REPO/docs/GUIA-DE-INICIO.md" \
   && grep -q '2 GB' "$REPO/docs/GUIA-DE-INICIO.md" \
   && grep -q '512 MiB' "$REPO/docs/GUIA-DE-INICIO.md" \
   && grep -q 'Prepararla a mano desde la terminal' "$REPO/docs/GUIA-DE-INICIO.md" \
   && grep -q 'sfdisk --append' "$REPO/docs/GUIA-DE-INICIO.md" \
   && grep -q -- '--manual' <<< "$AYUDA_PERSIST" \
   && grep -q 'persistence.conf' <<< "$AYUDA_PERSIST" \
   && grep -q 'Requisitos mínimos' <<< "$ESTADO_PERSIST" \
   && LC_ALL=C "$PERSIST" --listar >/dev/null 2>&1 \
   && ! "$PERSIST" --preparar /dev/disco-inexistente >/dev/null 2>&1; then
    ok 'deb4me-persistencia (diagnóstico, requisitos, preparación verificada, fallback manual, sin parted; integrado en bienvenida y guía)'
else fail 'deb4me-persistencia / integración en bienvenida y guía'; fi

# 3b2c. deb4me-wifi: asistente/diagnóstico WiFi, guía y paquetes de firmware
WIFI="$REPO/herramientas/deb4me-wifi"
AYUDA_WIFI="$(LC_ALL=C "$WIFI" --ayuda 2>/dev/null || true)"
ESTADO_WIFI="$(LC_ALL=C "$WIFI" --estado 2>/dev/null || true)"
WIFI_REDES="$(bash -c '
    source "$1"
    tiene_nmcli() { return 0; }
    sleep() { :; }
    nmcli() {
        if [ "$1" = "-t" ]; then
            printf "%s\n" \
                "*:Casa\\:5G:80:WPA1 WPA2" \
                " :Otra Red:50:WPA2" \
                " :Casa\\:5G:30:WPA2"
        fi
        return 0
    }
    listar_redes wlan0
' _ "$WIFI" 2>/dev/null || true)"
WIFI_OK=1
[ -x "$WIFI" ] || WIFI_OK=0
bash -n "$WIFI" 2>/dev/null || WIFI_OK=0
for token in nmtui rfkill firmware nmcli; do
    grep -q "$token" "$WIFI" || WIFI_OK=0
done
grep -q -- '--diagnostico' <<< "$AYUDA_WIFI" || WIFI_OK=0
grep -q -- '--conectar' <<< "$AYUDA_WIFI" || WIFI_OK=0
grep -q 'NetworkManager' <<< "$ESTADO_WIFI" || WIFI_OK=0
grep -q 'with-nth=1' "$WIFI" || WIFI_OK=0
grep -q -- '--delimiter' "$WIFI" || WIFI_OK=0
! grep -q "cut -d'│'" "$WIFI" || WIFI_OK=0
[ "$(printf '%s\n' "$WIFI_REDES" | awk -F'\t' '$2=="Casa:5G" && $3==80 && $4=="WPA1 WPA2" {n++} END {print n+0}')" = 1 ] || WIFI_OK=0
[ "$(printf '%s\n' "$WIFI_REDES" | awk -F'\t' '$2=="Otra Red" && $3==50 && $4=="WPA2" {n++} END {print n+0}')" = 1 ] || WIFI_OK=0
[ "$(printf '%s\n' "$WIFI_REDES" | grep -c . || true)" = 2 ] || WIFI_OK=0
[ -f "$REPO/docs/WIFI.md" ] || WIFI_OK=0
grep -q 'non-free-firmware' "$REPO/docs/WIFI.md" || WIFI_OK=0
grep -q 'deb4me-wifi' "$REPO/herramientas/bienvenida" || WIFI_OK=0
grep -q 'deb4me-wifi' "$REPO/herramientas/deb4me-config-instalacion" || WIFI_OK=0
grep -q 'deb4me-wifi' "$REPO/herramientas/deb4me-configurar" || WIFI_OK=0
grep -q 'WIFI.md' "$REPO/build.sh" || WIFI_OK=0
grep -q 'WIFI.md' "$REPO/herramientas/aplicar-perfil.sh" || WIFI_OK=0
grep -q -- '--archive-areas "main non-free-firmware"' "$REPO/build.sh" || WIFI_OK=0
for pkg in firmware-iwlwifi firmware-realtek firmware-atheros firmware-brcm80211 \
           firmware-mediatek firmware-libertas firmware-ti-connectivity \
           firmware-ipw2x00 firmware-linux-free wireless-regdb \
           rfkill iw pciutils usbutils; do
    grep -qx "$pkg" "$REPO/config/package-lists/deb4me.base.list.chroot" || WIFI_OK=0
    grep -qx "$pkg" "$REPO/paquetes-sistema/base.list" || WIFI_OK=0
done
if [ "$WIFI_OK" -eq 1 ]; then
    ok 'deb4me-wifi y guía WIFI.md (asistente, parser nmcli/fzf, diagnóstico, firmware non-free-firmware y herramientas)'
else fail 'deb4me-wifi / guía WIFI.md / firmware WiFi'; fi

# 3b3. Hook live-config y build.sh preparan sesión/sudoers/permisos
if sh -n "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" 2>/dev/null \
   && grep -q 'user-session=deb4me' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'autologin-session=deb4me' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'greeter-session=lightdm-greeter' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'greeter-hide-users=false' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'DEB4ME_PROFILE=' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'DEB4ME_LIVE=' "$REPO/herramientas/deb4me-perfil" \
   && grep -q 'DEB4ME_LIVE=1' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && ! grep -q 'deb4me.install' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'deb4me:deb4me' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q '8Ab05sVQ4LLps' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q '/run/live/persistence' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'cat > "\$LIGHTDM" <<' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'NOPASSWD' "$REPO/config/includes.chroot/etc/sudoers.d/deb4me" \
   && grep -q 'chmod 440' "$REPO/build.sh" \
   && grep -q 'deb4me.desktop' "$REPO/build.sh" \
   && grep -q 'includes.chroot/usr/local/bin' "$REPO/build.sh" \
   && grep -q 'GUIA-DE-INICIO.md' "$REPO/build.sh" \
   && grep -q 'etc/skel/bin/atajos' "$REPO/build.sh" \
   && [ -f "$REPO/config/includes.chroot/etc/issue" ] \
   && grep -q 'deb4me' "$REPO/config/includes.chroot/etc/issue" \
   && grep -q 'Contraseña inicial: deb4me' "$REPO/config/includes.chroot/etc/issue" \
   && grep -q 'es_default_otro_perfil' "$REPO/herramientas/aplicar-perfil.sh" \
   && grep -q 'LIVE_MODE' "$REPO/herramientas/aplicar-perfil.sh"; then
    ok 'hook live-config + build.sh (credenciales visibles, lightdm con autologin, persistencia avisada, live sin instalador, skel visible y sudoers 0440)'
else fail 'hook live-config / build.sh'; fi

# 3b4. Asistente post-instalación corregido
WIZ="$REPO/herramientas/deb4me-config-instalacion"
if bash -n "$WIZ" 2>/dev/null \
   && ! grep -qE 'TITULO-Off|ATAJO-Off' "$WIZ" \
   && ! grep -qE 'herramientas/atajo([^s]|$)' "$WIZ" \
   && ! grep -Fq '\\n' "$WIZ" \
   && grep -q 'configurado' "$WIZ" \
   && grep -q 'Alias antiguo de atajos eliminado' "$WIZ" \
   && grep -q 'Enlace ~/bin/atajos' "$WIZ" \
   && grep -q 'herramientas/atajos' "$WIZ" \
   && grep -q 'Thunar' "$WIZ" \
   && grep -q 'pcmanfm' "$WIZ" \
   && grep -q 'ranger' "$WIZ" \
   && grep -q 'firefox-esr' "$WIZ" \
   && grep -q 'qutebrowser' "$WIZ" \
   && grep -q 'paso_wallpapers' "$WIZ" \
   && grep -q 'Fondos de pantalla' "$WIZ" \
   && grep -q 'asegurar_alias_wp' "$WIZ" \
   && grep -q -- '--add' "$WIZ" \
   && ! grep -q 'Configura tu sistema recién instalado' "$WIZ"; then
    ok 'deb4me-config-instalacion (sin errores de variables/escapes, marcador, alias, archivos, navegador y fondos; texto live)'
else fail 'deb4me-config-instalacion'; fi

# 3b4b. Barra: base i3bar+i3status, mejora opcional i3blocks y extra polybar
BARRA_OK=1
for p in estandar minimo; do
    cfg="$REPO/perfiles/$p/etc/skel/.config/i3/config"
    grep -q 'status_command deb4me-barra status' "$cfg" || BARRA_OK=0
    grep -q 'exec --no-startup-id deb4me-barra auto' "$cfg" || BARRA_OK=0
done
[ -f "$REPO/perfiles/common/etc/skel/.config/i3blocks/config" ] || BARRA_OK=0
[ -f "$REPO/perfiles/common/etc/skel/.config/polybar/config.ini" ] || BARRA_OK=0
[ -f "$REPO/perfiles/common/etc/skel/.config/deb4me/barra" ] || BARRA_OK=0
[ -x "$REPO/herramientas/deb4me-barra" ] || BARRA_OK=0
grep -q 'i3blocks' "$REPO/herramientas/deb4me-extras" || BARRA_OK=0
grep -q 'polybar' "$REPO/herramientas/deb4me-extras" || BARRA_OK=0
mkdir -p "$TMP/home-barra"
if [ "$BARRA_OK" -eq 1 ] \
   && HOME="$TMP/home-barra" "$REPO/herramientas/deb4me-barra" set i3blocks >/dev/null 2>&1 \
   && [ "$(head -n1 "$TMP/home-barra/.config/deb4me/barra")" = 'i3blocks' ] \
   && HOME="$TMP/home-barra" "$REPO/herramientas/deb4me-barra" show 2>/dev/null | grep -q '^i3blocks$'; then
    ok 'barra (i3bar+i3status base, i3blocks opcional en i3 e instalador, polybar en extras y pref)'
else fail 'barra'; fi

# 3b5. Instalador al disco retirado (release live-only)
if [ ! -e "$REPO/herramientas/deb4me-instalar" ] \
   && ! grep -rq 'deb4me-instalar' "$REPO/herramientas" "$REPO/config" "$REPO/perfiles" 2>/dev/null; then
    ok 'instalador al disco retirado (sin deb4me-instalar en código vivo)'
else fail 'quedan restos de deb4me-instalar'; fi

# 3b5b. Diagnóstico: errores claros con etapa/línea/comando y registros persistentes
if grep -q 'fallo_perfil' "$REPO/herramientas/aplicar-perfil.sh" \
   && grep -q 'fallo_config' "$WIZ" \
   && grep -q 'configuracion\.log' "$WIZ" \
   && grep -q 'fallo_gestor' "$REPO/herramientas/deb4me-configurar" \
   && grep -q 'gestion\.log' "$REPO/herramientas/deb4me-configurar" \
   && ! grep -q 'deb4me-instalar' "$REPO/herramientas/deb4me-session"; then
    ok 'diagnóstico: errores con etapa/línea/comando y registro persistente en configuradores (sin instalador)'
else fail 'diagnóstico: faltan trazas o quedan referencias al instalador'; fi

# 3b6. Paquetes necesarios para la ISO live (sin instalador al disco)
FALTAN_PKG=0
for p in gpgv wpasupplicant lightdm-gtk-greeter xserver-xorg initramfs-tools \
         fdisk e2fsprogs suckless-tools firefox-esr xterm i3 lightdm network-manager; do
    grep -qE "^${p}$" "$REPO/config/package-lists/deb4me.base.list.chroot" || {
        fail "falta paquete $p en deb4me.base.list.chroot"; FALTAN_PKG=1; }
done
# paquetes solo del instalador retirado NO deben estar en base
for p in debootstrap dosfstools parted grub-common grub2-common grub-pc-bin grub-efi-amd64-bin; do
    if grep -qE "^${p}$" "$REPO/config/package-lists/deb4me.base.list.chroot"; then
        fail "paquete de instalador retirado presente en base: $p"; FALTAN_PKG=1
    fi
done
if grep -qE '^(dmenu|xserver-xorg-video-modesetting)$' \
       "$REPO/config/package-lists/deb4me.base.list.chroot"; then
    fail 'la lista base incluye paquetes inexistentes en trixie (dmenu/xserver-xorg-video-modesetting)'
    FALTAN_PKG=1
fi
[ "$FALTAN_PKG" -eq 0 ] && ok 'paquetes base de ISO live (firefox-esr presente; sin paquetes del instalador retirado)'

# 3c. build.sh y replicar.sh incluyen config/ en /usr/local/share/deb4me
if grep -q '\$REPO/config' "$REPO/build.sh" && grep -q '\$REPO/config' "$REPO/herramientas/replicar.sh"; then
    ok 'árbol Deb4me incluye config/ (replicación/auditoría)'
else fail 'falta config/ en el árbol Deb4me'; fi

# 4. Ficheros requeridos
for f in VERSION README.md \
         perfiles/common/etc/lightdm/lightdm.conf \
         perfiles/common/usr/share/xsessions/deb4me.desktop \
         perfiles/common/etc/i3status.conf \
         perfiles/common/etc/default/keyboard \
         config/includes.chroot/usr/lib/live/config/1160-deb4me \
         config/includes.chroot/etc/hostname \
         config/includes.chroot/etc/sudoers.d/deb4me \
         config/hooks/normal/0900-deb4me-boot.binary \
         config/package-lists/deb4me.base.list.chroot \
         paquetes-sistema/base.list \
         herramientas/deb4me-session herramientas/deb4me-config-instalacion \
         herramientas/deb4me-wifi herramientas/deb4me-persistencia \
         tests/revisar-iso.sh \
         docs/ARQUITECTURA.md docs/ATAJOS.md docs/CONFIGURACION.md docs/GUIA-DE-INICIO.md \
         docs/WIFI.md; do
    [ -f "$REPO/$f" ] && ok "existe $f" || fail "falta $f"
done
# Versión esperada de esta release (referencias coherentes en la documentación)
VERSION_REPO="$(tr -d '[:space:]' < "$REPO/VERSION")"
if [ "$VERSION_REPO" = "0.4.3" ] \
   && grep -q "Deb4me-${VERSION_REPO}-amd64.iso" "$REPO/docs/GUIA-DE-INICIO.md" \
   && grep -q "Deb4me-${VERSION_REPO}-amd64.iso" "$REPO/docs/ARQUITECTURA.md"; then
    ok "VERSION = $VERSION_REPO coherente con la documentación"
else fail "VERSION ($VERSION_REPO) o referencias de versión en documentación"; fi
# el sudoers fijo del instalador antiguo no debe existir
if [ -e "$REPO/perfiles/common/etc/sudoers.d/deb4me" ]; then
    fail 'perfiles/common/etc/sudoers.d/deb4me no debe existir (era del instalador retirado)'
else ok 'sin sudoers fijo de instalador en perfiles/common'; fi

# 4b. La chuleta de /etc/skel coincide con docs/ATAJOS.md
if cmp -s "$REPO/docs/ATAJOS.md" "$REPO/perfiles/common/etc/skel/ATAJOS.md"; then
    ok 'ATAJOS.md de /etc/skel sincronizado con docs/ATAJOS.md'
else fail 'ATAJOS.md de /etc/skel desactualizado'; fi

# 4c. Pack de wallpapers incluido en /etc/skel y alias wp en .zshrc
WALL_SKEL="$REPO/perfiles/common/etc/skel/Imágenes/wallpapers"
N_WALL=$(find "$WALL_SKEL" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.svg' \) 2>/dev/null | wc -l)
if [ -d "$WALL_SKEL" ] && [ "$N_WALL" -gt 0 ] \
   && compgen -G "$WALL_SKEL/deb4me0_*.jpg" >/dev/null \
   && compgen -G "$WALL_SKEL/deb4me1*.jpg" >/dev/null \
   && ! grep -rqs '/home/' "$WALL_SKEL" \
   && grep -q '^alias wp="wallpaper"$' "$REPO/perfiles/common/etc/skel/.zshrc"; then
    ok "pack de wallpapers enumerado en /etc/skel ($N_WALL imágenes) y alias wp en .zshrc"
else fail 'pack de wallpapers o alias wp en /etc/skel'; fi

# 4d. wallpaper --add: copia imágenes propias, no sobrescribe y --list las muestra
WALL_BIN="$REPO/herramientas/wallpaper"
rm -rf "$TMP/home-wall" "$TMP/entrada-wall" "$TMP/entrada-wall2"
mkdir -p "$TMP/home-wall" "$TMP/entrada-wall" "$TMP/entrada-wall2"
cp "$REPO/perfiles/common/etc/skel/Imágenes/wallpapers/deb4me1.jpg" "$TMP/entrada-wall/mi fondo.jpg"
cp "$REPO/perfiles/common/etc/skel/Imágenes/wallpapers/deb4me2.jpg" "$TMP/entrada-wall2/mi fondo.jpg"
if HOME="$TMP/home-wall" "$WALL_BIN" --help 2>/dev/null | grep -q -- '--add' \
   && HOME="$TMP/home-wall" "$WALL_BIN" --add "$TMP/entrada-wall/mi fondo.jpg" >/dev/null 2>&1 \
   && [ -f "$TMP/home-wall/Imágenes/wallpapers/mi fondo.jpg" ] \
   && HOME="$TMP/home-wall" "$WALL_BIN" --add "$TMP/entrada-wall/mi fondo.jpg" >/dev/null 2>&1 \
   && [ "$(find "$TMP/home-wall/Imágenes/wallpapers" -maxdepth 1 -type f -name 'mi fondo*' | wc -l)" -eq 1 ] \
   && HOME="$TMP/home-wall" "$WALL_BIN" --add "$TMP/entrada-wall2" >/dev/null 2>&1 \
   && [ -f "$TMP/home-wall/Imágenes/wallpapers/mi fondo_2.jpg" ] \
   && HOME="$TMP/home-wall" "$WALL_BIN" --list 2>/dev/null | grep -q '^mi fondo\.jpg$' \
   && HOME="$TMP/home-wall" "$WALL_BIN" --list 2>/dev/null | grep -q '^mi fondo_2\.jpg$'; then
    ok 'wallpaper --add copia imágenes propias sin sobrescribir y --list las muestra'
else fail 'wallpaper --add / --list'; fi

# 5. Aplicación de perfil en rootfs temporal (sin tocar el host)
for p in estandar minimo; do
    rm -rf "$TMP/$p"
    mkdir -p "$TMP/$p"
    if "$REPO/herramientas/aplicar-perfil.sh" "$p" "$TMP/$p" "$REPO/perfiles" >/dev/null 2>&1 \
       && [ -f "$TMP/$p/usr/share/xsessions/deb4me.desktop" ] \
       && [ -x "$TMP/$p/usr/local/bin/deb4me-session" ] \
       && [ -x "$TMP/$p/usr/local/bin/atajos" ] \
       && [ -x "$TMP/$p/usr/local/bin/deb4me-wifi" ] \
       && [ -x "$TMP/$p/usr/local/bin/deb4me-config-instalacion" ] \
       && [ -L "$TMP/$p/etc/skel/bin/atajos" ] \
       && [ "$(readlink "$TMP/$p/etc/skel/bin/atajos")" = "/usr/local/bin/atajos" ] \
       && [ -x "$TMP/$p/etc/skel/bin/stk" ] \
       && [ -f "$TMP/$p/etc/skel/GUIA-DE-INICIO.md" ] \
       && [ -f "$TMP/$p/etc/skel/WIFI.md" ] \
       && [ -d "$TMP/$p/etc/skel/Imágenes/wallpapers" ] \
       && compgen -G "$TMP/$p/etc/skel/Imágenes/wallpapers/*.jpg" >/dev/null \
       && grep -q '^alias wp="wallpaper"$' "$TMP/$p/etc/skel/.zshrc"; then
        ok "aplicar-perfil.sh $p en rootfs temporal (incluye accesos visibles en home)"
    else fail "aplicar-perfil.sh $p en rootfs temporal"; fi
done

# 5b. El asistente puede marcar la configuración como completada (HOME temporal)
mkdir -p "$TMP/home"
if HOME="$TMP/home" "$REPO/herramientas/deb4me-config-instalacion" --marcar >/dev/null 2>&1 \
   && [ -f "$TMP/home/.config/deb4me/configurado" ] \
   && [ -s "$TMP/home/.local/state/deb4me/configuracion.log" ]; then
    ok 'deb4me-config-instalacion --marcar crea ~/.config/deb4me/configurado y su registro'
else fail 'deb4me-config-instalacion --marcar'; fi

# 6. Simulación sobre el host (no escribe nada)
if "$REPO/herramientas/aplicar-perfil.sh" estandar / "$REPO/perfiles" --dry-run >/dev/null 2>&1; then
    ok 'aplicar-perfil.sh --dry-run (host intacto)'
else fail 'aplicar-perfil.sh --dry-run'; fi

# 7. Menús de arranque en directorio temporal
mkdir -p "$TMP/binary/live" "$TMP/binary/isolinux"
: > "$TMP/binary/live/vmlinuz-6.1.0-18-amd64"
: > "$TMP/binary/live/initrd.img-6.1.0-18-amd64"
# Módulos que live-build copia realmente a isolinux/
for mod in vesamenu.c32 libmenu.c32 libcom32.c32 libutil.c32 splash.png; do
    : > "$TMP/binary/isolinux/$mod"
done
if "$REPO/herramientas/generar_menu.sh" "$TMP/binary" >/dev/null 2>&1 \
   && [ -f "$TMP/binary/boot/grub/grub.cfg" ] \
   && [ -f "$TMP/binary/boot/grub/loopback.cfg" ] \
   && [ -f "$TMP/binary/isolinux/isolinux.cfg" ] \
   && grep -q 'Probar Deb4me' "$TMP/binary/boot/grub/grub.cfg" \
   && ! grep -q 'Instalar Deb4me' "$TMP/binary/boot/grub/grub.cfg" \
   && ! grep -q 'deb4me.install' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -q 'nomodeset' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -q 'deb4me.profile=minimo' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -q 'deb4me.profile=estandar' "$TMP/binary/isolinux/isolinux.cfg" \
   && ! grep -q 'Instalar Deb4me' "$TMP/binary/isolinux/isolinux.cfg" \
   && grep -q '^DEFAULT probar_minimo' "$TMP/binary/isolinux/isolinux.cfg" \
   && grep -q 'nomodeset' "$TMP/binary/isolinux/isolinux.cfg" \
   && grep -q 'deb4me / deb4me' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -q 'usuario: deb4me / clave: deb4me' "$TMP/binary/isolinux/isolinux.cfg" \
   && grep -qE '^    linux  .* persistence$' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -qE '^    APPEND .* persistence$' "$TMP/binary/isolinux/isolinux.cfg" \
   && ! grep -q 'persistence-media=' "$TMP/binary/boot/grub/grub.cfg" \
   && ! grep -E 'persistence$' "$TMP/binary/boot/grub/grub.cfg" | grep -q 'deb4me.profile=' \
   && ! grep -q '^search ' "$TMP/binary/boot/grub/loopback.cfg"; then
    ok 'generar_menu.sh (GRUB + Syslinux + loopback; live-only, mínimo por defecto, credenciales visibles, persistencia estándar, modo seguro nomodeset, sin instalador)'
else fail 'generar_menu.sh'; fi

# 7b. Todo módulo .c32 / fondo referenciado debe existir en isolinux/
FALTAN_MOD=0
for ref in $(grep -oE '^(UI|MENU BACKGROUND) +[^ ]+' "$TMP/binary/isolinux/isolinux.cfg" | awk '{print $NF}'); do
    [ -f "$TMP/binary/isolinux/$ref" ] || { fail "isolinux.cfg referencia $ref (ausente)"; FALTAN_MOD=1; }
done
[ "$FALTAN_MOD" -eq 0 ] && ok 'isolinux.cfg solo usa módulos presentes en el ISO'

# 7c. Sin 'quiet' (para ver errores de arranque)
if grep -q 'quiet' "$TMP/binary/boot/grub/grub.cfg"; then
    fail 'grub.cfg oculta errores con quiet'
else ok 'arranque sin quiet (errores visibles)'; fi

# 8. Listado plano de atajos (sin ANSI)
if "$REPO/herramientas/atajos" --list 2>/dev/null | grep -q 'Win + Enter'; then
    ok 'atajos --list'
else fail 'atajos --list'; fi

# 8b2. Alias wp en la chuleta ejecuta el selector y apunta su config a .zshrc
printf '001\t3. Terminal (zsh) y tmux\twp\tAlias de wallpaper\t%s\n' "$REPO/docs/ATAJOS.md" > "$TMP/preview-wp.tsv"
mkdir -p "$TMP/home-atajos"
PREV_WP="$(HOME="$TMP/home-atajos" ATAJOS_FILE="$REPO/docs/ATAJOS.md" "$REPO/herramientas/atajos" --preview 001 --data "$TMP/preview-wp.tsv" 2>/dev/null || true)"
if printf '%s' "$PREV_WP" | grep -q 'i3-sensible-terminal -e wallpaper' \
   && printf '%s' "$PREV_WP" | grep -q 'Config:.*\.zshrc' \
   && HOME="$TMP/home-atajos" ATAJOS_FILE="$REPO/docs/ATAJOS.md" "$REPO/herramientas/atajos" --list 2>/dev/null | grep -q 'wp'; then
    ok 'atajos lista wp y lo asocia al selector de fondos'
else fail 'atajos no asocia wp al selector de fondos'; fi

# 8b. Opciones de lb config válidas en live-build 13 (sin --username/--hostname)
if grep -q -- '--username\|--hostname' "$REPO/build.sh" && \
   ! grep -q '^\s*#.*--username' "$REPO/build.sh"; then
    fail 'build.sh usa opciones eliminadas de live-build 13'
elif grep -q 'username=deb4me hostname=deb4me' "$REPO/build.sh" "$REPO/herramientas/generar_menu.sh"; then
    ok 'usuario deb4me vía bootappend-live / menús'
else fail 'falta usuario deb4me en arranque'; fi

# 9. La ISO no incluye Samba
if grep -riE '(^|[[:space:]])(samba|smbd|nmbd|samba-client|samba-common|cifs-utils|winbind)([[:space:]]|$)' \
    "$REPO/config/package-lists" >/dev/null; then
    fail 'config/package-lists contiene paquetes de Samba'
else
    ok 'ISO sin paquetes de Samba'
fi

# 10. Protección contra contraseñas, tokens y datos personales
if [ -x "$REPO/tests/datos-sensibles.py" ] \
   && [ -x "$REPO/tests/instalar-hooks.sh" ] \
   && [ -x "$REPO/tests/hooks/pre-commit" ] \
   && [ -x "$REPO/tests/hooks/pre-push" ] \
   && bash -n "$REPO/tests/instalar-hooks.sh" \
   && sh -n "$REPO/tests/hooks/pre-commit" \
   && sh -n "$REPO/tests/hooks/pre-push"; then
    ok 'scripts y hooks de datos sensibles presentes y con sintaxis válida'
else fail 'scripts/hooks de datos sensibles ausentes o con error de sintaxis'; fi

if grep -qxF 'tests/.datos-sensibles.local' "$REPO/.gitignore" \
   && ! git -C "$REPO" ls-files --error-unmatch tests/.datos-sensibles.local >/dev/null 2>&1; then
    ok 'tests/.datos-sensibles.local está en .gitignore y no versionado'
else fail 'tests/.datos-sensibles.local debería estar en .gitignore y sin versionar'; fi

if (cd "$REPO" && python3 tests/datos-sensibles.py --self-test >/dev/null 2>&1); then
    ok 'datos-sensibles.py --self-test (reglas, índice, pre-push, hooks E2E y EXIF)'
else fail 'datos-sensibles.py --self-test'; fi

if (cd "$REPO" && python3 tests/datos-sensibles.py >/dev/null 2>"$TMP/ds.err" 1>"$TMP/ds.out"); then
    ok "repo sin contraseñas, tokens ni datos personales ($(tail -n 1 "$TMP/ds.out"))"
else
    cat "$TMP/ds.out"
    fail 'se encontraron posibles datos sensibles en los archivos del repo'
fi

# 10b. revisar-iso.sh: sintaxis + auto-prueba negativa/positiva con squashfs sintético
if bash -n "$REPO/tests/revisar-iso.sh" 2>/dev/null; then
    ok 'bash -n tests/revisar-iso.sh'
else fail 'bash -n tests/revisar-iso.sh'; fi

if command -v mksquashfs >/dev/null 2>&1 && command -v unsquashfs >/dev/null 2>&1; then
    rm -rf "$TMP/sqclean" "$TMP/sqbad"
    mkdir -p "$TMP/sqclean/etc/skel/bin" "$TMP/sqclean/usr/local/bin" "$TMP/sqclean/usr/bin" "$TMP/sqclean/usr/sbin" "$TMP/sqclean/usr/local/share/deb4me/stk" "$TMP/sqclean/usr/local/share/doc/deb4me" "$TMP/sqclean/usr/lib/live/config"
    printf 'deb4me\n' > "$TMP/sqclean/etc/hostname"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/etc/skel/.zshrc"
    printf '# Deb4me WiFi\n' > "$TMP/sqclean/etc/skel/WIFI.md"
    printf '# Deb4me WiFi\n' > "$TMP/sqclean/usr/local/share/doc/deb4me/WIFI.md"
    ln -s /usr/local/bin/atajos "$TMP/sqclean/etc/skel/bin/atajos"
    cp "$REPO/VERSION" "$TMP/sqclean/usr/local/share/deb4me/VERSION"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/usr/bin/i3"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/usr/bin/firefox-esr"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/usr/bin/xterm"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/usr/sbin/lightdm"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/usr/local/bin/wallpaper"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/usr/local/bin/atajos"
    printf '#!/bin/sh\n# persistence.conf mkfs.ext4 / union --manual partx -a verificar_persistencia\nexit 0\n' > "$TMP/sqclean/usr/local/bin/deb4me-persistencia"
    printf '#!/bin/sh\n# deb4me-persistencia deb4me-wifi\nexit 0\n' > "$TMP/sqclean/usr/local/bin/bienvenida"
    printf '#!/bin/sh\n# deb4me-persistencia\nexit 0\n' > "$TMP/sqclean/usr/local/bin/deb4me-session"
    printf '#!/bin/sh\n# deb4me-wifi rfkill nmtui with-nth=1\nexit 0\n' > "$TMP/sqclean/usr/local/bin/deb4me-wifi"
    printf '#!/bin/sh\n# deb4me-wifi\nexit 0\n' > "$TMP/sqclean/usr/local/bin/deb4me-config-instalacion"
    chmod 755 "$TMP/sqclean/usr/local/bin/atajos" \
              "$TMP/sqclean/usr/local/bin/deb4me-persistencia" \
              "$TMP/sqclean/usr/local/bin/bienvenida" \
              "$TMP/sqclean/usr/local/bin/deb4me-session" \
              "$TMP/sqclean/usr/local/bin/deb4me-wifi" \
              "$TMP/sqclean/usr/local/bin/deb4me-config-instalacion"
    printf '#!/bin/sh\nexit 0\n' > "$TMP/sqclean/usr/local/share/deb4me/stk/stk.sh"
    printf '#!/bin/sh\n# 8Ab05sVQ4LLps deb4me:deb4me /run/live/persistence\nexit 0\n' > "$TMP/sqclean/usr/lib/live/config/1160-deb4me"
    printf 'Deb4me live\nUsuario: deb4me\nContraseña inicial: deb4me\n' > "$TMP/sqclean/etc/issue"
    mksquashfs "$TMP/sqclean" "$TMP/clean.squashfs" -all-root -noappend -quiet >/dev/null 2>&1
    cp -a "$TMP/sqclean" "$TMP/sqbad"
    mkdir -p "$TMP/sqbad/home/usuario/.ssh"
    # Construir marcador de clave privada sin escribirlo literal en el repo
    p1='-----BEGIN OPENSSH'
    p2=' PRIVATE KEY-----'
    p3='-----END OPENSSH'
    p4=' PRIVATE KEY-----'
    printf '%s%s\nfake-test\n%s%s\n' "$p1" "$p2" "$p3" "$p4" > "$TMP/sqbad/home/usuario/.ssh/id_ed25519"
    mksquashfs "$TMP/sqbad" "$TMP/bad.squashfs" -all-root -noappend -quiet >/dev/null 2>&1
    if bash "$REPO/tests/revisar-iso.sh" "$TMP/clean.squashfs" >"$TMP/revisar-ok.log" 2>&1; then
        ok 'revisar-iso.sh acepta un squashfs limpio (auto-prueba)'
    else
        fail 'revisar-iso.sh rechazó un squashfs limpio (auto-prueba)'
    fi
    if bash "$REPO/tests/revisar-iso.sh" "$TMP/bad.squashfs" >"$TMP/revisar-bad.log" 2>&1; then
        fail 'revisar-iso.sh NO detectó un squashfs con datos sensibles (auto-prueba)'
    else
        ok 'revisar-iso.sh detecta un squashfs con datos sensibles (auto-prueba negativa)'
    fi
else
    printf '  [SKIP] mksquashfs/unsquashfs no disponibles para auto-prueba de revisar-iso.sh\n'
fi

# 10c. replicar.sh y aplicar-perfil.sh siguen siendo seguros en dry-run
if bash "$REPO/herramientas/replicar.sh" --dry-run --perfil minimo >/dev/null 2>&1; then
    ok 'replicar.sh --dry-run (sin tocar host)'
else fail 'replicar.sh --dry-run'; fi

echo "=== Fallos: $FALLOS ==="
[ "$FALLOS" -eq 0 ]
