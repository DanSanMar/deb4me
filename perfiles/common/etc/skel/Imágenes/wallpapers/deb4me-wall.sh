#!/usr/bin/env bash
# deb4me-wall.sh — lanzador del gestor de fondos `wallpaper` (Deb4me)
# Antes fallaba porque dependía de feh/chafa; ahora reutiliza el gestor
# integrado, que funciona con feh/xwallpaper/nitrogen o directamente con X11.
set -euo pipefail

if command -v wallpaper >/dev/null 2>&1; then
    exec wallpaper "$@"
fi
exec "$HOME/.local/bin/wallpaper" "$@"
