#!/bin/bash
set -e

APP_NAME="BuhoCloner"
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
cp "build/libBuhoClonerCore.dylib" "${FRAMEWORKS_DIR}/"

echo "==> Creando Info.plist..."
cat << 'EOF' > "${CONTENTS_DIR}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>BuhoCloner</string>
    <key>CFBundleIdentifier</key>
    <string>com.antigravity.BuhoCloner</string>
    <key>CFBundleName</key>
    <string>BuhoCloner</string>
    <key>CFBundleDisplayName</key>
    <string>BuhoCloner</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> Firmando ad-hoc con codesign..."
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "==> ¡Bundle generado exitosamente en ${APP_BUNDLE}!"
