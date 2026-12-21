#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
./build_lumaclean.sh --test-only
if [ -d "$(xcode-select -p)/Platforms/MacOSX.platform/Developer/Library/Frameworks/XCTest.framework" ]; then
    swift test
else
    echo "Runner portátil completado. XCTest requiere Xcode completo; no está instalado."
fi
