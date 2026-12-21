#!/bin/bash
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESULT=0
"$SCRIPT_DIR/install.sh" || RESULT=$?
if [ "$RESULT" -ne 0 ]; then echo "No se completó la instalación (código $RESULT). Revisa el mensaje anterior."; fi
if [ "$RESULT" = 0 ]; then echo "Instalación completada."; fi
read -r -p "Presiona Enter para cerrar esta ventana..." || true
exit "$RESULT"
