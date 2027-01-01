#!/usr/bin/env bash
# replicar.sh — aplica la personalización Deb4me sobre una Debian 13 ya instalada
# (instalada con el instalador oficial de Debian). No toca particiones, ni GRUB,
# ni servicios de red, ni Samba. Respalda lo que sobrescribe en /var/backups.
#
# Uso:
#   sudo ./replicar.sh --dry-run --perfil minimo
#   sudo ./replicar.sh --perfil estandar --usuario dan --paquetes

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PERFIL="minimo"
USUARIO=""
INSTALAR_PAQUETES=0
DRY_RUN=0
AUTOLOGIN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --perfil)     PERFIL="${2:-}"; shift 2 ;;
        --usuario)    USUARIO="${2:-}"; shift 2 ;;
        --paquetes)   INSTALAR_PAQUETES=1; shift ;;
        --autologin)  AUTOLOGIN=1; shift ;;
        --dry-run)    DRY_RUN=1; shift ;;
        -h|--help)
            cat <<EOF
replicar.sh — personaliza una Debian 13 ya instalada (sin tocar Samba ni discos)

Uso: sudo ./replicar.sh [opciones]
  --perfil minimo|estandar  Perfil a aplicar (por defecto minimo)
  --usuario NOMBRE          Usuario al que se le aplica ~/.config (por defecto uid 1000)
  --dry-run                 Muestra los cambios sin escribir nada (RECOMENDADO primero)
  --autologin               Activa autologin en lightdm para el usuario elegido
  --paquetes                Instala paquetes desde paquetes-sistema/*.list (NO live-*)

No modifica: /etc/samba, /var/lib/samba, smbd/nmbd, particiones, GRUB ni el disco.
EOF
            exit 0 ;;
        *) printf '[replicar] Opción desconocida: %s\n' "$1" >&2; exit 2 ;;
    esac
done

case "$PERFIL" in minimo|estandar) ;; *) printf '[replicar] Perfil inválido: %s\n' "$PERFIL" >&2; exit 2 ;; esac
if [ "$DRY_RUN" -ne 1 ]; then
    [ "$(id -u)" -eq 0 ] || { printf '[replicar] Necesita root (usa --dry-run para simular sin root)\n' >&2; exit 1; }
fi
[ -d "$REPO/perfiles/$PERFIL" ] || { printf '[replicar] No existe el perfil %s\n' "$PERFIL" >&2; exit 1; }

if [ -z "$USUARIO" ]; then
    USUARIO="$(getent passwd 1000 | cut -d: -f1 || true)"
fi
if [ -n "$USUARIO" ] && ! getent passwd "$USUARIO" >/dev/null; then
    printf '[replicar] El usuario %s no existe\n' "$USUARIO" >&2; exit 1
fi

printf '[replicar] Perfil: %s · Usuario: %s · Modo: %s\n' \
    "$PERFIL" "${USUARIO:-(solo /etc/skel)}" "$([ "$DRY_RUN" -eq 1 ] && echo simulación || echo aplicación)"

if [ "$INSTALAR_PAQUETES" -eq 1 ]; then
    LIST_DIR="$REPO/paquetes-sistema"
    [ -d "$LIST_DIR" ] || LIST_DIR="$REPO/config/package-lists"
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[simular] apt-get update + install desde %s\n' "$LIST_DIR"
        printf '[simular] paquetes (excluyendo live-*):\n'
        grep -hvE '^\s*(#|$)' "$LIST_DIR"/*.list 2>/dev/null | grep -vE '^(live-boot|live-config|live-config-systemd|user-setup)$' | sort -u | sed 's/^/  - /'
    else
        printf '[replicar] Se instalarán paquetes de sistema (sin live-* ni Samba).\n' >&2
        apt-get update
        mapfile -t PAQUETES < <(grep -hvE '^\s*(#|$)' "$LIST_DIR"/*.list 2>/dev/null | grep -vE '^(live-boot|live-config|live-config-systemd|user-setup)$' | sort -u)
        if [ "${#PAQUETES[@]}" -eq 0 ]; then
            printf '[replicar] No se encontraron listas en %s\n' "$LIST_DIR" >&2
            exit 1
        fi
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${PAQUETES[@]}"
    fi
fi

# Instalar árbol de Deb4me como fuente de verdad local
DEST="/usr/local/share/deb4me"
BACKUP_DIR="/var/backups/deb4me-$(date +%Y%m%d-%H%M%S)"
if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$DEST"
    cp -a "$REPO/perfiles" "$REPO/herramientas" "$REPO/docs" "$REPO/config" "$DEST/"
    [ -d "$REPO/paquetes-sistema" ] && cp -a "$REPO/paquetes-sistema" "$DEST/"
    cp -a "$REPO/vendor/stk" "$DEST/stk"
    cp -a "$REPO/VERSION" "$REPO/README.md" "$DEST/"
    chmod +x "$DEST/herramientas/"* 2>/dev/null || true
else
    printf '[simular] copiar árbol Deb4me -> %s\n' "$DEST"
fi

# Aplica /etc, /etc/skel, /usr/local/bin y ~/.config con respaldos automáticos
APLICAR_ARGS=("$PERFIL" / "$REPO/perfiles")
[ "$DRY_RUN" -eq 1 ] && APLICAR_ARGS+=(--dry-run)
DEB4ME_RAIZ=1 "$REPO/herramientas/aplicar-perfil.sh" "${APLICAR_ARGS[@]}"

# Asegurar shell zsh para el usuario (no cambia root, no toca sudoers)
if [ -n "$USUARIO" ] && command -v zsh >/dev/null 2>&1; then
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[simular] chsh -s /usr/bin/zsh %s\n' "$USUARIO"
    else
        usermod -s /usr/bin/zsh "$USUARIO" 2>/dev/null || chsh -s /usr/bin/zsh "$USUARIO" || true
    fi
fi

# Solo si se pide explícitamente: activar autologin en lightdm
if [ "$AUTOLOGIN" -eq 1 ] && [ -f /etc/lightdm/lightdm.conf ] && [ -n "$USUARIO" ]; then
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[simular] autologin-user=%s en /etc/lightdm/lightdm.conf\n' "$USUARIO"
    else
        mkdir -p "$BACKUP_DIR/etc/lightdm"
        cp -a /etc/lightdm/lightdm.conf "$BACKUP_DIR/etc/lightdm/lightdm.conf"
        grep -q '^\[Seat:\*\]' /etc/lightdm/lightdm.conf || \
            printf '\n[Seat:*]\n' >> /etc/lightdm/lightdm.conf
        sed -i -E "s|^[[:space:]]*#?[[:space:]]*autologin-user[[:space:]]*=.*|autologin-user=$USUARIO|" \
            /etc/lightdm/lightdm.conf
        grep -q '^autologin-user=' /etc/lightdm/lightdm.conf || \
            sed -i "/^\[Seat:\*\]/a autologin-user=$USUARIO" /etc/lightdm/lightdm.conf
        sed -i -E "s|^[[:space:]]*#?[[:space:]]*autologin-user-timeout[[:space:]]*=.*|autologin-user-timeout=0|" \
            /etc/lightdm/lightdm.conf
        grep -q '^autologin-user-timeout=' /etc/lightdm/lightdm.conf || \
            sed -i '/^\[Seat:\*\]/a autologin-user-timeout=0' /etc/lightdm/lightdm.conf
    fi
fi

# Validaciones (solo en aplicación real)
if [ "$DRY_RUN" -eq 0 ]; then
    bash -n /usr/local/bin/atajos /usr/local/bin/bienvenida /usr/local/bin/stk /usr/local/bin/deb4me-guias 2>/dev/null || true
    [ -f /etc/skel/.zshrc ] && zsh -n /etc/skel/.zshrc 2>/dev/null || true
    if command -v i3 >/dev/null 2>&1 && [ -f /etc/skel/.config/i3/config ]; then
        i3 -C -c /etc/skel/.config/i3/config >/dev/null 2>&1 || true
    fi
    printf '[replicar] Deb4me aplicado. Respaldo: %s\n' "$BACKUP_DIR"
    printf '[replicar] Cierra sesión y vuelve a entrar. Primera vez: bienvenida --force · atajos · sudo stk\n'
else
    printf '[replicar] Simulación terminada. No se ha modificado el host.\n'
fi
