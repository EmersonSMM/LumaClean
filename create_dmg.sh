#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
mkdir -p build
python3 scripts/verify_bundle.py LumaClean.app
DMG_TEMP=$(mktemp -d "$PWD/build/dmg-stage.XXXXXX")
DMG_CANDIDATE="$PWD/build/LumaClean.candidate.dmg"
trap 'rm -rf "$DMG_TEMP"; rm -f "$DMG_CANDIDATE"' EXIT
/usr/bin/ditto LumaClean.app "$DMG_TEMP/LumaClean.app"
ln -s /Applications "$DMG_TEMP/Applications"
cp install.sh Instalar_LumaClean.command "$DMG_TEMP/"
cat > "$DMG_TEMP/LEEME.txt" <<'TEXT'
LumaClean — instalación
Arrastra LumaClean.app a Applications o ejecuta Instalar_LumaClean.command.
Cierra la copia instalada antes de actualizar. El instalador verifica la firma y conserva Gatekeeper.
Esta compilación local no está notarizada, salvo que se haya ejecutado el proceso de release de Developer ID.
Acceso total al disco y Notificaciones se habilitan desde macOS; no se conceden automáticamente.
La limpieza programada realiza escaneos para revisión y solicita confirmación antes de borrar.
TEXT
hdiutil create -volname LumaClean -srcfolder "$DMG_TEMP" -ov -format UDZO "$DMG_CANDIDATE"
hdiutil verify "$DMG_CANDIDATE"
mv -f "$DMG_CANDIDATE" build/LumaClean.dmg
cp build/LumaClean.dmg LumaClean.dmg
shasum -a 256 build/LumaClean.dmg > build/LumaClean.dmg.sha256
echo "Generados build/LumaClean.dmg y LumaClean.dmg"
