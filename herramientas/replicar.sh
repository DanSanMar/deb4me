#!/usr/bin/env bash
# replicar.sh — aplica la configuración de Deb4me sobre una Debian 13 ya instalada
# No formatea ni toca particiones, servicios ni Samba: solo archivos de texto.
# Por defecto respalda todo archivo sobrescrito en /var/backups/deb4me-<fecha>/.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PERFIL="estandar"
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
replicar.sh — aplica Deb4me sobre una Debian instalada (sin tocar Samba)

Uso: sudo ./replicar.sh [opciones]
  --perfil minimo|estandar  Perfil a aplicar (por defecto estandar)
  --usuario NOMBRE          Usuario al que se le aplica ~/.config (por defecto uid 1000)
  --dry-run                 Muestra los cambios sin escribir nada (RECOMENDADO primero)
  --autologin               Activa autologin en lightdm (NO se hace por defecto)
  --paquetes                Ejecuta apt-get install (EVITAR en host con servicios activos)

No modifica: /etc/samba, /var/lib/samba, smbd/nmbd, particiones ni el shell del usuario.
EOF
            exit 0 ;;
        *) printf '[replicar] Opción desconocida: %s\n' "$1" >&2; exit 2 ;;
    esac
done

case "$PERFIL" in minimo|estandar) ;; *) printf '[replicar] Perfil inválido: %s\n' "$PERFIL" >&2; exit 2 ;; esac
[ "$(id -u)" -eq 0 ] || { printf '[replicar] Necesita root\n' >&2; exit 1; }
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
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '[simular] apt-get update + install de los paquetes de config/package-lists\n'
    else
        printf '[replicar] AVISO: se instalarán paquetes del ISO (incluye live-boot, linux-image-amd64).\n' >&2
        apt-get update
        mapfile -t PAQUETES < <(grep -hvE '^\s*(#|$)' "$REPO"/config/package-lists/*.list.chroot | sort -u)
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${PAQUETES[@]}"
    fi
fi

# Instalar árbol de Deb4me como fuente de verdad local
DEST="/usr/local/share/deb4me"
BACKUP_DIR="/var/backups/deb4me-$(date +%Y%m%d-%H%M%S)"
if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$DEST"
    cp -a "$REPO/perfiles" "$REPO/herramientas" "$REPO/docs" "$REPO/config" "$DEST/"
    cp -a "$REPO/vendor/stk" "$DEST/stk"
    cp -a "$REPO/VERSION" "$REPO/README.md" "$DEST/"
    chmod +x "$DEST/herramientas/"*
else
    printf '[simular] copiar árbol Deb4me -> %s\n' "$DEST"
fi

# Aplica /etc, /etc/skel, /usr/local/bin y ~/.config con respaldos automáticos
# Se ejecuta desde el repositorio para que --dry-run funcione sin instalación previa
APLICAR_ARGS=("$PERFIL" / "$REPO/perfiles")
[ "$DRY_RUN" -eq 1 ] && APLICAR_ARGS+=(--dry-run)
"$REPO/herramientas/aplicar-perfil.sh" "${APLICAR_ARGS[@]}"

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
    bash -n /usr/local/bin/atajos /usr/local/bin/bienvenida /usr/local/bin/stk /usr/local/bin/deb4me-guias
    zsh -n /etc/skel/.zshrc
    if command -v i3 >/dev/null 2>&1; then
        i3 -C -c /etc/skel/.config/i3/config >/dev/null
    fi
    printf '[replicar] Deb4me aplicado. Respaldo: %s\n' "$BACKUP_DIR"
    printf '[replicar] Cierra sesión y vuelve a entrar. Primera vez: bienvenida --force · atajos · sudo stk\n'
else
    printf '[replicar] Simulación terminada. No se ha modificado el host.\n'
fi
