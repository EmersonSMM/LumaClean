#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

APP_NAME="LumaClean"
APP_BUNDLE="${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
FRAMEWORKS_DIR="${CONTENTS_DIR}/Frameworks"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "==> Limpiando bundle anterior..."
rm -rf "${APP_BUNDLE}"

echo "==> Creando estructura del bundle macOS..."
mkdir -p "${MACOS_DIR}"
mkdir -p "${FRAMEWORKS_DIR}"
mkdir -p "${RESOURCES_DIR}"

echo "==> Copiando binarios y dylibs..."
cp "build/${APP_NAME}" "${MACOS_DIR}/"
cp "build/libLumaCleanCore.dylib" "${FRAMEWORKS_DIR}/"

echo "==> Copiando iconos oficiales (AppIcon.icns y MenuIcon)..."
if [ -f "AppIcon.icns" ]; then
    cp "AppIcon.icns" "${RESOURCES_DIR}/"
fi
if [ -f "MenuIcon.png" ]; then
    cp "MenuIcon.png" "${RESOURCES_DIR}/"
    cp "MenuIcon@2x.png" "${RESOURCES_DIR}/"
fi

echo "==> Ajustando rutas dinámicas con install_name_tool..."
install_name_tool -change "build/libLumaCleanCore.dylib" "@executable_path/../Frameworks/libLumaCleanCore.dylib" "${MACOS_DIR}/${APP_NAME}"
install_name_tool -id "@rpath/libLumaCleanCore.dylib" "${FRAMEWORKS_DIR}/libLumaCleanCore.dylib"

echo "==> Creando Info.plist con configuración de Icono y Permisos..."
cat << 'EOF' > "${CONTENTS_DIR}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>LumaClean</string>
    <key>CFBundleIdentifier</key>
    <string>com.antigravity.LumaClean</string>
    <key>CFBundleURLTypes</key>
    <array><dict><key>CFBundleURLName</key><string>com.antigravity.LumaClean.review</string>
    <key>CFBundleURLSchemes</key><array><string>lumaclean</string></array></dict></array>
    <key>CFBundleName</key>
    <string>LumaClean</string>
    <key>CFBundleDisplayName</key>
    <string>LumaClean</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.2.0</string>
    <key>CFBundleVersion</key>
    <string>4</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSDesktopFolderUsageDescription</key>
    <string>LumaClean necesita analizar los archivos del Escritorio que selecciones para buscar duplicados y archivos grandes.</string>
    <key>NSDocumentsFolderUsageDescription</key>
    <string>LumaClean necesita analizar los documentos que selecciones para mostrar su uso de espacio y duplicados.</string>
    <key>NSDownloadsFolderUsageDescription</key>
    <string>LumaClean analiza Descargas para mostrar archivos grandes y duplicados que puedes revisar antes de eliminar.</string>
    <key>NSRemovableVolumesUsageDescription</key>
    <string>LumaClean analiza las unidades externas que selecciones para mostrar su uso de espacio.</string>
    <key>NSNetworkVolumesUsageDescription</key>
    <string>LumaClean analiza los volúmenes de red que selecciones para mostrar su uso de espacio.</string>
    <key>NSAppDataUsageDescription</key>
    <string>LumaClean requiere acceso para analizar y optimizar de forma segura elementos residuales, cachés y memoria del sistema.</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>LumaClean requiere permiso de Eventos del Sistema para gestionar elementos de inicio de forma segura.</string>
    <key>NSPhotoLibraryUsageDescription</key>
    <string>LumaClean analiza duplicados localmente sin enviar datos fuera de tu equipo.</string>
    <key>NSSystemAdministrationUsageDescription</key>
    <string>LumaClean requiere acceso para limpiar archivos residuales del sistema.</string>
</dict>
</plist>
EOF

SIGNING_IDENTITY="${CODE_SIGN_IDENTITY:--}"
# Library Validation necesita Team ID para cargar la dylib interna.
sign_component() {
    if [ "$SIGNING_IDENTITY" = "-" ]; then
        codesign --force --sign - "$1"
    else
        codesign --force --sign "$SIGNING_IDENTITY" --options runtime --timestamp "$1"
    fi
}
sign_component "${FRAMEWORKS_DIR}/libLumaCleanCore.dylib"
sign_component "${APP_BUNDLE}"
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
codesign -d -r- "${APP_BUNDLE}"
echo "==> Bundle generado: ${APP_BUNDLE}"
