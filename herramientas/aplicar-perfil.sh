#!/usr/bin/env bash
# aplicar-perfil.sh — aplica un perfil de Deb4me sobre un rootfs o el sistema vivo
# Uso: aplicar-perfil.sh <minimo|estandar> [DEST=/] [PERFILES_DIR=/usr/local/share/deb4me/perfiles] [--dry-run]
#
# Seguridad en sistema vivo (DEST=/):
#   * NO toca lightdm.conf ni sudoers.d (respeta autologin/sudo del host).
#   * NO toca Samba, particiones, servicios ni /home salvo ~/.config deDeb4me.
#   * Respalda todo archivo que vaya a sobrescribir en /var/backups/deb4me-<fecha>/.
#
# DEB4ME_RAIZ=1 fuerza el modo rootfs aunque DEST=/ (lo usa deb4me-instalar
# dentro del chroot del sistema instalado, donde "/" no es un sistema vivo).

set -Eeuo pipefail

fallo_perfil() {
    local rc="$1" linea="$2" comando="$3"
    trap - ERR
    printf '[deb4me] ERROR en aplicar-perfil.sh (línea %s, código %s): %s\n' \
        "$linea" "$rc" "$comando" >&2
    exit "$rc"
}
trap 'fallo_perfil "$?" "$LINENO" "$BASH_COMMAND"' ERR

PERFIL="${1:-}"
DEST="${2:-/}"
PERFILES_DIR="${3:-/usr/local/share/deb4me/perfiles}"
DRY_RUN=0
[ "${4:-}" = "--dry-run" ] && DRY_RUN=1
[ "${DEB4ME_DRY_RUN:-0}" = "1" ] && DRY_RUN=1

COMPARTIDO="${PERFILES_DIR}/common"
ESPECIFICO="${PERFILES_DIR}/${PERFIL}"
VIVO=0
[ "$DEST" = "/" ] && VIVO=1
[ "${DEB4ME_RAIZ:-0}" = "1" ] && VIVO=0

case "$PERFIL" in
    minimo|estandar) ;;
    *) printf 'Uso: %s <minimo|estandar> [DEST] [PERFILES_DIR] [--dry-run]\n' "$0" >&2; exit 2 ;;
esac
[ -d "$COMPARTIDO" ] || { printf 'No encuentro %s\n' "$COMPARTIDO" >&2; exit 1; }
[ -d "$ESPECIFICO" ] || { printf 'No encuentro %s\n' "$ESPECIFICO" >&2; exit 1; }

BACKUP_DIR="${DEST%/}/var/backups/deb4me-$(date +%Y%m%d-%H%M%S)"
[ "$DRY_RUN" -eq 0 ] && mkdir -p "$BACKUP_DIR"

respaldar() {
    local ruta="$1"
    [ -e "$ruta" ] || return 0
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[simular] respaldo: %s\n' "$ruta"
        return 0
    fi
    if [ -f "$ruta" ] && cmp -s "$ruta" "$BACKUP_DIR/$ruta" 2>/dev/null; then
        return 0
    fi
    mkdir -p "$BACKUP_DIR$(dirname "$ruta")"
    cp -a "$ruta" "$BACKUP_DIR$ruta"
}

instalar_archivo() {
    local src="$1" dst="$2" modo="${3:-644}"
    [ -f "$src" ] || return 0
    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
        return 0
    fi
    respaldar "$dst"
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[simular] instalar %s -> %s (%s)\n' "$src" "$dst" "$modo"
        return 0
    fi
    mkdir -p "$(dirname "$dst")"
    install -m "$modo" "$src" "$dst"
}

cp_tree() {
    local src="$1" dst="$2"
    [ -d "$src" ] || return 0
    if [ "$DRY_RUN" -eq 1 ]; then
        (cd "$src" && find . -type f -print0 | while IFS= read -r -d '' f; do
            printf '[simular] copiar %s -> %s/%s\n' "$src/$f" "$dst" "$f"
        done)
        return 0
    fi
    mkdir -p "$dst"
    cp -a "$src/." "$dst/"
}

# 1. /etc/skel (compartido y luego superpuesto por el perfil)
if [ "$VIVO" -eq 1 ] && [ -d "$DEST/etc/skel" ]; then
    respaldar "$DEST/etc/skel"
fi
cp_tree "$COMPARTIDO/etc/skel" "$DEST/etc/skel"
cp_tree "$ESPECIFICO/etc/skel" "$DEST/etc/skel"

# 2. /etc del sistema (en vivo solo lo estrictamente necesario)
instalar_archivo "$COMPARTIDO/etc/i3status.conf" "$DEST/etc/i3status.conf" 644
instalar_archivo "$COMPARTIDO/etc/default/keyboard" "$DEST/etc/default/keyboard" 644
# Sesión X propia de Deb4me (LightDM user-session=deb4me)
instalar_archivo "$COMPARTIDO/usr/share/xsessions/deb4me.desktop" "$DEST/usr/share/xsessions/deb4me.desktop" 644
if [ "$VIVO" -eq 0 ]; then
    # Solo en rootfs/ISO: lightdm y sudoers del usuario deb4me
    instalar_archivo "$COMPARTIDO/etc/lightdm/lightdm.conf" "$DEST/etc/lightdm/lightdm.conf" 644
    instalar_archivo "$COMPARTIDO/etc/sudoers.d/deb4me" "$DEST/etc/sudoers.d/deb4me" 440
fi
instalar_archivo "${ESPECIFICO}/etc/deb4me/env" "$DEST/etc/deb4me/profile" 644

# 3. Documentación y herramientas instaladas
if [ -d "${PERFILES_DIR%/*}/docs" ]; then
    for d in "${PERFILES_DIR%/*}"/docs/*; do
        [ -f "$d" ] || continue
        instalar_archivo "$d" "$DEST/usr/local/share/doc/deb4me/$(basename "$d")" 644
    done
fi
if [ -d "${PERFILES_DIR%/*}/herramientas" ]; then
    for h in "${PERFILES_DIR%/*}"/herramientas/*; do
        [ -f "$h" ] || continue
        instalar_archivo "$h" "$DEST/usr/local/bin/$(basename "$h")" 755
    done
fi
if [ -f "$DEST/usr/local/share/doc/deb4me/ATAJOS.md" ]; then
    instalar_archivo "$DEST/usr/local/share/doc/deb4me/ATAJOS.md" "$DEST/etc/skel/ATAJOS.md" 644
fi
# Accesos visibles en el home para que el sistema recién instalado no parezca vacío
instalar_archivo "${PERFILES_DIR%/*}/herramientas/atajos" "$DEST/etc/skel/bin/atajos" 755
instalar_archivo "${PERFILES_DIR%/*}/herramientas/stk" "$DEST/etc/skel/bin/stk" 755
instalar_archivo "${PERFILES_DIR%/*}/herramientas/deb4me-config-instalacion" \
    "$DEST/etc/skel/bin/deb4me-config-instalacion" 755
instalar_archivo "${PERFILES_DIR%/*}/docs/GUIA-DE-INICIO.md" \
    "$DEST/etc/skel/GUIA-DE-INICIO.md" 644

# 4. Aplicar al usuario vivo (solo si Destino es / y existe el usuario uid 1000)
if [ "$VIVO" -eq 1 ] && command -v getent >/dev/null; then
    USUARIO="$(getent passwd 1000 | cut -d: -f1 || true)"
    if [ -n "$USUARIO" ]; then
        HOME_USER="$(getent passwd "$USUARIO" | cut -d: -f6)"
        if [ -d "$HOME_USER" ]; then
            # Iterar solo sobre los archivos propios de Deb4me (no sobre /etc/skel
            # del host, que puede contener .bashrc/.face u otros archivos ajenos).
            {
                (cd "$COMPARTIDO/etc/skel" && find . -type f -print0)
                (cd "$ESPECIFICO/etc/skel" && find . -type f -print0)
            } | while IFS= read -r -d '' f; do
                case "$f" in
                    ./*/atajos/custom.md|./.config/atajos/custom.md|./.config/bienvenida/visto|./.zsh_history|./.bash_history) continue ;;
                esac
                if [ -f "$HOME_USER/$f" ] && cmp -s "$COMPARTIDO/etc/skel/$f" "$HOME_USER/$f" 2>/dev/null; then
                    continue
                fi
                if [ -f "$HOME_USER/$f" ] && cmp -s "$ESPECIFICO/etc/skel/$f" "$HOME_USER/$f" 2>/dev/null; then
                    continue
                fi
                src="$ESPECIFICO/etc/skel/$f"
                [ -f "$src" ] || src="$COMPARTIDO/etc/skel/$f"
                respaldar "$HOME_USER/$f"
                if [ "$DRY_RUN" -eq 1 ]; then
                    printf '[simular] copiar %s -> %s\n' "$src" "$HOME_USER/$f"
                    continue
                fi
                mkdir -p "$HOME_USER/$(dirname "$f")"
                cp -a "$src" "$HOME_USER/$f"
                chown "$USUARIO:$(id -gn "$USUARIO")" "$HOME_USER/$f"
            done

            # Carpetas de skel creadas por root (p. ej. Imágenes/wallpapers) deben ser del usuario
            if [ "$DRY_RUN" -eq 0 ] && [ -d "$HOME_USER/Imágenes" ]; then
                chown -R "$USUARIO:$(id -gn "$USUARIO")" "$HOME_USER/Imágenes"
            fi

            # Accesos visibles generados por Deb4me (bin/atajos, bin/stk, guía)
            for extra in bin/atajos bin/stk bin/deb4me-config-instalacion GUIA-DE-INICIO.md; do
                src="$DEST/etc/skel/$extra"
                [ -f "$src" ] || continue
                if [ -f "$HOME_USER/$extra" ] && cmp -s "$src" "$HOME_USER/$extra"; then
                    continue
                fi
                respaldar "$HOME_USER/$extra"
                if [ "$DRY_RUN" -eq 1 ]; then
                    printf '[simular] copiar %s -> %s\n' "$src" "$HOME_USER/$extra"
                    continue
                fi
                mkdir -p "$HOME_USER/$(dirname "$extra")"
                cp -a "$src" "$HOME_USER/$extra"
                case "$extra" in
                    bin/*) chmod 755 "$HOME_USER/$extra" ;;
                    *)     chmod 644 "$HOME_USER/$extra" ;;
                esac
                chown "$USUARIO:$(id -gn "$USUARIO")" "$HOME_USER/$extra"
            done
        fi
    fi
fi

# 5. Validaciones (si las herramientas están presentes)
if [ "$DRY_RUN" -eq 0 ]; then
    if command -v i3 >/dev/null 2>&1; then
        i3 -C -c "$DEST/etc/skel/.config/i3/config" >/dev/null 2>&1 || \
            printf '[deb4me] AVISO: i3 -C falló para el perfil %s\n' "$PERFIL" >&2
    fi
    if command -v zsh >/dev/null 2>&1; then
        zsh -n "$DEST/etc/skel/.zshrc" >/dev/null 2>&1 || \
            printf '[deb4me] AVISO: zsh -n falló en .zshrc\n' >&2
    fi
fi

if [ "$DRY_RUN" -eq 1 ]; then
    printf '[deb4me] Simulación terminada (perfil %s). No se ha modificado nada.\n' "$PERFIL"
else
    printf '[deb4me] Perfil aplicado: %s (TERMINAL=%s)\n' "$PERFIL" \
        "$(. "$DEST/etc/deb4me/profile"; printf '%s' "${TERMINAL:-xterm}")"
    printf '[deb4me] Respaldo de archivos sobrescritos: %s\n' "$BACKUP_DIR"
fi
