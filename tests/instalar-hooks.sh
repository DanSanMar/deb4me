#!/usr/bin/env bash
# instalar-hooks.sh — activa (o desactiva) los hooks de git que bloquean subir
# contraseñas, tokens y datos personales al repositorio.
#
# Uso:
#   ./tests/instalar-hooks.sh              Activa los hooks en este clon (local a .git/config)
#   ./tests/instalar-hooks.sh --desactivar Desactiva core.hooksPath (vuelve a .git/hooks)
#   ./tests/instalar-hooks.sh --estado     Muestra si están activos en este clon
#
# No toca .git/hooks ni hooks globales de otros proyectos: solo fija `core.hooksPath`
# en la configuración LOCAL de este repositorio. En cada `git clone` nuevo hay que
# volver a ejecutarlo (git no copia configuración ni hooks al clonar, por seguridad).

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"

HOOKS_DIR="tests/hooks"
ACTUAL="$(git config --local --get core.hooksPath 2>/dev/null || true)"

chmod 755 tests/datos-sensibles.py tests/hooks/pre-commit tests/hooks/pre-push

case "${1:-}" in
    -h|--help)
        sed -n '2,15p' "$0"
        exit 0
        ;;
    --estado)
        if [ "$ACTUAL" = "$HOOKS_DIR" ]; then
            echo "Hooks de datos sensibles: ACTIVOS ($HOOKS_DIR, core.hooksPath local)."
        elif [ -n "$ACTUAL" ]; then
            echo "Hooks de datos sensibles: INACTIVOS (core.hooksPath apunta a '$ACTUAL')."
        else
            echo "Hooks de datos sensibles: INACTIVOS (core.hooksPath sin configurar)."
        fi
        exit 0
        ;;
    --desactivar)
        if [ "$ACTUAL" = "$HOOKS_DIR" ]; then
            git config --local --unset core.hooksPath
            echo "Hooks desactivados en este clon (core.hooksPath eliminado de .git/config)."
        else
            echo "No se toca nada: core.hooksPath no apunta a $HOOKS_DIR (valor actual: '${ACTUAL:-ninguno}')."
        fi
        exit 0
        ;;
    "")
        if [ -n "$ACTUAL" ] && [ "$ACTUAL" != "$HOOKS_DIR" ]; then
            echo "Error: core.hooksPath ya apunta a '$ACTUAL'." >&2
            echo "No lo sobrescribo para no desactivar tus hooks actuales." >&2
            echo "Si quieres cambiarlo igualmente: git config --local core.hooksPath $HOOKS_DIR" >&2
            exit 1
        fi
        git config --local core.hooksPath "$HOOKS_DIR"
        echo "Hooks de protección ACTIVADOS en este clon (core.hooksPath = $HOOKS_DIR)."
        echo "  - pre-commit: revisa lo que entra en cada commit."
        echo "  - pre-push:   revisa todos los commits que se van a subir."
        echo "Excepciones locales privadas (no se suben): tests/.datos-sensibles.local"
        echo "Para omitir un hook puntualmente: git commit --no-verify / git push --no-verify"
        ;;
    *)
        echo "Opción desconocida: $1 (usa --help)" >&2
        exit 1
        ;;
esac
