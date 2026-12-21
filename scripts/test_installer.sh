#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
TEST_ROOT=$(mktemp -d /tmp/LumaInstall.XXXXXX)
trap 'rm -rf "$TEST_ROOT"' EXIT
SOURCE="$TEST_ROOT/Source With Spaces/LumaClean.app"
DEST="$TEST_ROOT/Applications With Spaces"
mkdir -p "$(dirname "$SOURCE")" "$DEST" "$TEST_ROOT/bin"
DEST="$(cd "$DEST" && pwd -P)"
ditto LumaClean.app "$SOURCE"
xattr -w com.apple.quarantine '0081;00000000;LumaCleanFixture;' "$SOURCE"
./install.sh --source "$SOURCE" --destination "$DEST" --no-open
codesign --verify --deep --strict "$DEST/LumaClean.app"
SOURCE_QUARANTINE=$(xattr -p com.apple.quarantine "$SOURCE")
TARGET_QUARANTINE=$(xattr -p com.apple.quarantine "$DEST/LumaClean.app")
[ "${SOURCE_QUARANTINE%%;*}" = "${TARGET_QUARANTINE%%;*}" ]
echo fixture > "$DEST/LumaClean.app/Contents/Resources/previous-marker.txt"
codesign --force --sign - "$DEST/LumaClean.app"
# Simular fallo de verificación final mediante un ejecutable de prueba, sin hooks en el instalador.
cat > "$TEST_ROOT/bin/codesign" <<'WRAPPER'
#!/bin/bash
if [ "${*: -1}" = "$INSTALL_TEST_FAILURE_TARGET" ]; then exit 42; fi
exec /usr/bin/codesign "$@"
WRAPPER
chmod +x "$TEST_ROOT/bin/codesign"
if PATH="$TEST_ROOT/bin:$PATH" INSTALL_TEST_FAILURE_TARGET="$DEST/LumaClean.app" ./install.sh --source "$SOURCE" --destination "$DEST" --no-open; then
    echo "FALLO: se ignoró la verificación final" >&2; exit 1
fi
[ -f "$DEST/LumaClean.app/Contents/Resources/previous-marker.txt" ]
codesign --verify --deep --strict "$DEST/LumaClean.app"
# Si falla mover la versión anterior, debe permanecer en el destino.
cat > "$TEST_ROOT/bin/mv" <<'WRAPPER'
#!/bin/bash
if [ "$1" = "$INSTALL_TEST_FAILURE_TARGET" ]; then exit 42; fi
exec /bin/mv "$@"
WRAPPER
chmod +x "$TEST_ROOT/bin/mv"
if PATH="$TEST_ROOT/bin:$PATH" INSTALL_TEST_FAILURE_TARGET="$DEST/LumaClean.app" ./install.sh --source "$SOURCE" --destination "$DEST" --no-open; then
    echo "FALLO: se ignoró el fallo al reservar la versión anterior" >&2; exit 1
fi
[ -f "$DEST/LumaClean.app/Contents/Resources/previous-marker.txt" ]
printf '\0' >> "$SOURCE/Contents/MacOS/LumaClean"
if ./install.sh --source "$SOURCE" --destination "$DEST" --no-open; then
    echo "FALLO: se aceptó un bundle alterado" >&2; exit 1
fi
[ -f "$DEST/LumaClean.app/Contents/Resources/previous-marker.txt" ]
codesign --verify --deep --strict "$DEST/LumaClean.app"
echo "Instalador: copia válida, cuarentena preservada, rollback y rechazo de bundle alterado verificados."
