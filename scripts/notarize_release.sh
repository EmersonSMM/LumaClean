#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
: "${CODE_SIGN_IDENTITY:?Configura una identidad Developer ID Application}"
: "${NOTARY_PROFILE:?Configura un perfil de notarytool en el llavero}"
case "$CODE_SIGN_IDENTITY" in
    "Developer ID Application:"*) ;;
    *) echo "La distribución requiere Developer ID Application, no una firma ad-hoc o de desarrollo." >&2; exit 1 ;;
esac
./build_lumaclean.sh
mkdir -p build
/usr/bin/ditto -c -k --keepParent LumaClean.app build/LumaClean-notary.zip
xcrun notarytool submit build/LumaClean-notary.zip --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple LumaClean.app
xcrun stapler validate LumaClean.app
spctl --assess --type execute --verbose=2 LumaClean.app
./create_dmg.sh
codesign --force --sign "$CODE_SIGN_IDENTITY" --timestamp build/LumaClean.dmg
xcrun notarytool submit build/LumaClean.dmg --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple build/LumaClean.dmg
xcrun stapler validate build/LumaClean.dmg
cp build/LumaClean.dmg LumaClean.dmg
shasum -a 256 build/LumaClean.dmg > build/LumaClean.dmg.sha256
