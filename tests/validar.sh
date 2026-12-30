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

# 3b2. deb4me-session lanza instalador (live install), bienvenida y wizard (instalado)
if sh -n "$REPO/herramientas/deb4me-session" 2>/dev/null \
   && grep -q 'deb4me.install=1' "$REPO/herramientas/deb4me-session" \
   && grep -q 'sudo /usr/local/bin/deb4me-instalar' "$REPO/herramientas/deb4me-session" \
   && grep -q 'deb4me-config-instalacion' "$REPO/herramientas/deb4me-session" \
   && grep -q '\.config/deb4me/configurado' "$REPO/herramientas/deb4me-session" \
   && grep -q 'bienvenida --force' "$REPO/herramientas/deb4me-session" \
   && grep -q 'command -v xterm' "$REPO/herramientas/deb4me-session"; then
    ok 'deb4me-session: instalador en live, bienvenida y wizard en instalado (con xterm fiable)'
else fail 'deb4me-session: flujos de arranque'; fi

# 3b3. Hook live-config y build.sh preparan sesión/sudoers/permisos
if sh -n "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" 2>/dev/null \
   && grep -q 'user-session=deb4me' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'autologin-session=deb4me' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'cat > "\$LIGHTDM" <<' "$REPO/config/includes.chroot/usr/lib/live/config/1160-deb4me" \
   && grep -q 'NOPASSWD' "$REPO/config/includes.chroot/etc/sudoers.d/deb4me" \
   && grep -q 'chmod 440' "$REPO/build.sh" \
   && grep -q 'deb4me.desktop' "$REPO/build.sh" \
   && grep -q 'includes.chroot/usr/local/bin' "$REPO/build.sh" \
   && grep -q 'GUIA-DE-INICIO.md' "$REPO/build.sh" \
   && grep -q 'etc/skel/bin/atajos' "$REPO/build.sh"; then
    ok 'hook live-config + build.sh (lightdm limpio con autologin, skel visible y sudoers 0440)'
else fail 'hook live-config / build.sh'; fi

# 3b4. Asistente post-instalación corregido
WIZ="$REPO/herramientas/deb4me-config-instalacion"
if bash -n "$WIZ" 2>/dev/null \
   && ! grep -qE 'TITULO-Off|ATAJO-Off' "$WIZ" \
   && ! grep -qE 'herramientas/atajo([^s]|$)' "$WIZ" \
   && ! grep -Fq '\\n' "$WIZ" \
   && grep -q 'configurado' "$WIZ" \
   && grep -q 'alias atajos=' "$WIZ" \
   && grep -q 'herramientas/atajos' "$WIZ" \
   && grep -q 'Thunar' "$WIZ" \
   && grep -q 'pcmanfm' "$WIZ" \
   && grep -q 'ranger' "$WIZ" \
   && grep -q 'firefox-esr' "$WIZ" \
   && grep -q 'qutebrowser' "$WIZ" \
   && grep -q 'paso_wallpapers' "$WIZ" \
   && grep -q 'Fondos de pantalla' "$WIZ" \
   && grep -q 'asegurar_alias_wp' "$WIZ" \
   && grep -q -- '--add' "$WIZ"; then
    ok 'deb4me-config-instalacion (sin errores de variables/escapes, marcador, alias, archivos, navegador y fondos)'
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

# 3b5. Instalador interactivo (usuario/contraseña, sesión deb4me, GRUB BIOS+UEFI)
INST="$REPO/herramientas/deb4me-instalar"
if bash -n "$INST" 2>/dev/null \
   && "$INST" --help >/dev/null 2>&1 \
   && grep -q -- '--usuario' "$INST" \
   && grep -q -- '--password' "$INST" \
   && grep -q 'chpasswd' "$INST" \
   && ! grep -q "printf '%s:deb4me'" "$INST" \
   && grep -q 'user-session=deb4me' "$INST" \
   && grep -q 'autologin-session=deb4me' "$INST" \
   && grep -q 'autologin-user=\$USUARIO' "$INST" \
   && grep -q 'cp -a /etc/skel/\.' "$INST" \
   && grep -q '\$HOME_DIR/STK' "$INST" \
   && grep -q 'grub-install --target=i386-pc' "$INST" \
   && grep -q 'grub-install --target=x86_64-efi' "$INST" \
   && grep -q 'MODO_WIZARD' "$INST" \
   && grep -q 'normalizar_locale' "$INST" \
   && grep -q -- '--navegador' "$INST" \
   && grep -q -- '--archivos' "$INST" \
   && grep -q 'firefox-esr' "$INST" \
   && grep -q 'qutebrowser' "$INST" \
   && grep -q 'pcmanfm' "$INST" \
   && grep -q -- '--barra' "$INST" \
   && grep -q 'i3blocks' "$INST" \
   && grep -q 'DEB4ME_RAIZ=1' "$INST" \
   && grep -q 'lsblk -lnpo NAME,TYPE "\$DISCO"' "$INST" \
   && ! grep -q 'lsblk -npo NAME,TYPE "\$DISCO"' "$INST"; then
    ok 'deb4me-instalar (asistente, contraseña real, sesión deb4me, home completo, idioma, extras, barra y GRUB BIOS+UEFI)'
else fail 'deb4me-instalar'; fi

# 3b5b. Diagnóstico: errores claros con etapa/línea/comando y registros persistentes
if grep -q 'fallo_instalador' "$INST" \
   && grep -q 'deb4me-instalar\.log' "$INST" \
   && grep -q 'Comprobaciones previas' "$INST" \
   && grep -q '\[chroot\] ERROR' "$INST" \
   && grep -q "trap 'fallo_instalador" "$INST" \
   && grep -q 'fallo_perfil' "$REPO/herramientas/aplicar-perfil.sh" \
   && grep -q 'fallo_config' "$WIZ" \
   && grep -q 'configuracion\.log' "$WIZ" \
   && grep -q 'fallo_gestor' "$REPO/herramientas/deb4me-configurar" \
   && grep -q 'gestion\.log' "$REPO/herramientas/deb4me-configurar" \
   && grep -q 'deb4me-instalar\.log' "$REPO/herramientas/deb4me-session"; then
    ok 'diagnóstico: errores con etapa/línea/comando y registro persistente en instalador/configuradores'
else fail 'diagnóstico: faltan trazas o registros de error'; fi

# 3b6. Paquetes necesarios para instalar desde la ISO viva
FALTAN_PKG=0
for p in gpgv grub-common grub2-common grub-efi-amd64-bin grub-pc-bin \
         wpasupplicant lightdm-gtk-greeter xserver-xorg initramfs-tools \
         fdisk e2fsprogs suckless-tools; do
    grep -qE "^${p}$" "$REPO/config/package-lists/deb4me.base.list.chroot" || {
        fail "falta paquete $p en deb4me.base.list.chroot"; FALTAN_PKG=1; }
done
if grep -qE '^(dmenu|xserver-xorg-video-modesetting)$' \
       "$REPO/config/package-lists/deb4me.base.list.chroot"; then
    fail 'la lista base incluye paquetes inexistentes en trixie (dmenu/xserver-xorg-video-modesetting)'
    FALTAN_PKG=1
fi
[ "$FALTAN_PKG" -eq 0 ] && ok 'paquetes de instalación (debootstrap/GRUB/WiFi/X11) en la lista base'

# 3c. build.sh y replicar.sh incluyen config/ en /usr/local/share/deb4me
if grep -q '\$REPO/config' "$REPO/build.sh" "$REPO/herramientas/replicar.sh"; then
    ok 'árbol Deb4me incluye config/ (listas para el instalador)'
else fail 'falta config/ en el árbol Deb4me'; fi

# 4. Ficheros requeridos
for f in VERSION README.md \
         perfiles/common/etc/lightdm/lightdm.conf \
         perfiles/common/etc/sudoers.d/deb4me \
         perfiles/common/usr/share/xsessions/deb4me.desktop \
         perfiles/common/etc/i3status.conf \
         perfiles/common/etc/default/keyboard \
         config/includes.chroot/usr/lib/live/config/1160-deb4me \
         config/includes.chroot/etc/hostname \
         config/hooks/normal/0900-deb4me-boot.binary \
         config/package-lists/deb4me.base.list.chroot \
         herramientas/deb4me-session herramientas/deb4me-config-instalacion \
         docs/ARQUITECTURA.md docs/ATAJOS.md docs/CONFIGURACION.md docs/GUIA-DE-INICIO.md; do
    [ -f "$REPO/$f" ] && ok "existe $f" || fail "falta $f"
done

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
       && [ -x "$TMP/$p/usr/local/bin/deb4me-config-instalacion" ] \
       && [ -x "$TMP/$p/etc/skel/bin/atajos" ] \
       && [ -x "$TMP/$p/etc/skel/bin/stk" ] \
       && [ -f "$TMP/$p/etc/skel/GUIA-DE-INICIO.md" ] \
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
   && [ -f "$TMP/binary/isolinux/isolinux.cfg" ] \
   && grep -q 'Probar Deb4me' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -q 'Instalar Deb4me en el disco' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -q 'deb4me.profile=minimo' "$TMP/binary/boot/grub/grub.cfg" \
   && grep -q 'deb4me.profile=estandar' "$TMP/binary/isolinux/isolinux.cfg" \
   && grep -q 'Instalar Deb4me en el disco' "$TMP/binary/isolinux/isolinux.cfg"; then
    ok 'generar_menu.sh (GRUB + Syslinux, 4 opciones claras: probar/instalar/persistencia)'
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
    ok 'datos-sensibles.py --self-test (reglas, índice, pre-push y hooks E2E)'
else fail 'datos-sensibles.py --self-test'; fi

if (cd "$REPO" && python3 tests/datos-sensibles.py >/dev/null 2>"$TMP/ds.err" 1>"$TMP/ds.out"); then
    ok "repo sin contraseñas, tokens ni datos personales ($(tail -n 1 "$TMP/ds.out"))"
else
    cat "$TMP/ds.out"
    fail 'se encontraron posibles datos sensibles en los archivos del repo'
fi

echo "=== Fallos: $FALLOS ==="
[ "$FALLOS" -eq 0 ]
