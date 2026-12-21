#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESTINATION="/Applications"
SOURCE="$SCRIPT_DIR/LumaClean.app"
OPEN_APP=1
while [ "$#" -gt 0 ]; do
    case "$1" in
        --destination) DESTINATION="${2:?Falta destino}"; shift 2 ;;
        --source) SOURCE="${2:?Falta origen}"; shift 2 ;;
        --no-open) OPEN_APP=0; shift ;;
        *) echo "Argumento desconocido: $1" >&2; exit 2 ;;
    esac
done
[ -d "$SOURCE" ] || { echo "Falta LumaClean.app junto al instalador." >&2; exit 1; }
codesign --verify --deep --strict "$SOURCE"
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$SOURCE/Contents/Info.plist")
[ "$BUNDLE_ID" = "com.antigravity.LumaClean" ] || { echo "Identificador de aplicación inesperado." >&2; exit 1; }
if [ "$OPEN_APP" = 1 ]; then
    RUNNING_COPIES=$("$SOURCE/Contents/MacOS/LumaClean" --running-copies)
    if [ -n "$RUNNING_COPIES" ]; then
        echo "No se inició la actualización: hay otra copia de LumaClean abierta:" >&2
        echo "$RUNNING_COPIES" >&2
        echo "Usa LumaClean > Salir por completo (Cmd+Q), también en la copia del proyecto, y vuelve a ejecutar el instalador." >&2
        exit 1
    fi
fi
mkdir -p "$DESTINATION"
DESTINATION="$(cd "$DESTINATION" && pwd -P)"
TARGET="$DESTINATION/LumaClean.app"
[ ! -L "$TARGET" ] || { echo "El destino no puede ser un enlace simbólico." >&2; exit 1; }
if [ -f "$TARGET/Contents/MacOS/LumaClean" ] && /usr/sbin/lsof -t "$TARGET/Contents/MacOS/LumaClean" >/dev/null 2>&1; then
    echo "Cierra la copia instalada de LumaClean antes de actualizarla." >&2; exit 1
fi
STAGING=$(mktemp -d "$DESTINATION/.LumaClean-install.XXXXXX")
BACKUP="$STAGING/previous.app"
REPLACING=0
NEW_INSTALLED=0
COMMITTED=0
cleanup() {
    if [ "$REPLACING" = 1 ] && [ "$COMMITTED" = 0 ]; then
        if [ "$NEW_INSTALLED" = 1 ]; then mv "$TARGET" "$STAGING/failed.app"; fi
        if [ -d "$BACKUP" ]; then mv "$BACKUP" "$TARGET"; fi
    fi
    if [ "$COMMITTED" = 1 ] || [ "$REPLACING" = 0 ]; then rm -rf "$STAGING"; fi
}
trap cleanup EXIT
/usr/bin/ditto "$SOURCE" "$STAGING/LumaClean.app"
codesign --verify --deep --strict "$STAGING/LumaClean.app"
if [ -e "$TARGET" ]; then mv "$TARGET" "$BACKUP"; REPLACING=1; fi
mv "$STAGING/LumaClean.app" "$TARGET"
NEW_INSTALLED=1
REPLACING=1
codesign --verify --deep --strict "$TARGET"
COMMITTED=1
echo "Instalado y verificado: $TARGET"
echo "Los permisos se conceden desde Ajustes de macOS. Gatekeeper y la cuarentena se conservan."
if [ "$OPEN_APP" = 1 ]; then
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$TARGET"
    if ! open "$TARGET"; then
        echo "La copia se instaló, pero macOS no pudo abrirla. Revisa Privacidad y seguridad sin desactivar Gatekeeper." >&2
        exit 1
    fi
    VERIFIED_RUNNING=0
    for attempt in 1 2 3 4 5; do
        RUNNING_COPIES=$("$TARGET/Contents/MacOS/LumaClean" --running-copies)
        if printf '%s\n' "$RUNNING_COPIES" | /usr/bin/grep -Fxq "$TARGET"; then VERIFIED_RUNNING=1; break; fi
        sleep 1
    done
    if [ "$VERIFIED_RUNNING" != 1 ]; then
        echo "La copia está instalada, pero no se confirmó su arranque en $TARGET. Revisa cualquier aviso de macOS o de otra copia abierta." >&2
        exit 1
    fi
    echo "App abierta desde: $TARGET"
    echo "Acceso total al disco: añade esta copia exacta en Ajustes y vuelve a abrirla si macOS lo pide."
else
    echo "Apertura omitida por --no-open; no se ha comprobado una instancia en ejecución."
fi
