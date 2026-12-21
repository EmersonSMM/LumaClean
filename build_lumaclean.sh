#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

echo "=================================================="
echo "          Compilando LumaClean (V1 Clean-Room)     "
echo "=================================================="

BUILD_ARCH="${BUILD_ARCH:-$(uname -m)}"
case "$BUILD_ARCH" in arm64|x86_64) ;; *) echo "Arquitectura no soportada: $BUILD_ARCH" >&2; exit 1 ;; esac
mkdir -p build /tmp/clang-cache

echo "==> 1. Compilando LumaCleanCore (Framework Dinámico)..."
swiftc -target "${BUILD_ARCH}-apple-macos14.0" \
  -module-cache-path /tmp/clang-cache \
  -parse-as-library \
  -emit-module -module-name LumaCleanCore \
  -emit-library \
  Sources/LumaCleanCore/Security/SecurityGuard.swift \
  Sources/LumaCleanCore/Security/FileOperations.swift \
  Sources/LumaCleanCore/Security/DeletionScope.swift \
  Sources/LumaCleanCore/Common/ScanDiagnostics.swift \
  Sources/LumaCleanCore/Common/FastScanner.swift \
  Sources/LumaCleanCore/Storage/SettingsManager.swift \
  Sources/LumaCleanCore/Storage/AuditLogger.swift \
  Sources/LumaCleanCore/Common/Localization.swift \
  Sources/LumaCleanCore/Junk/SmartScanEngine.swift \
  Sources/LumaCleanCore/Uninstaller/UninstallerEngine.swift \
  Sources/LumaCleanCore/LargeFiles/LargeFilesEngine.swift \
  Sources/LumaCleanCore/Duplicates/DuplicateEngine.swift \
  Sources/LumaCleanCore/Startup/StartupEngine.swift \
  Sources/LumaCleanCore/Startup/ServiceController.swift \
  Sources/LumaCleanCore/Startup/AdministratorService.swift \
  Sources/LumaCleanCore/DiskAnalyzer/DiskAnalyzerEngine.swift \
  Sources/LumaCleanCore/Privacy/PrivacyEngine.swift \
  Sources/LumaCleanCore/Shredder/FileShredderEngine.swift \
  Sources/LumaCleanCore/System/SystemMetrics.swift \
  Sources/LumaCleanCore/System/DiskAccessProbe.swift \
  Sources/LumaCleanCore/System/RAMOptimizerEngine.swift \
  Sources/LumaCleanCore/System/HardwareMetricsEngine.swift \
  Sources/LumaCleanCore/System/LoginItemService.swift \
  Sources/LumaCleanCore/System/CleanScheduleService.swift \
  Sources/LumaCleanCore/System/AlertEpisodeGate.swift \
  Sources/LumaCleanCore/System/PermissionCenter.swift \
  -o build/libLumaCleanCore.dylib

echo "==> 2. Ejecutando Suite de Pruebas Unitarias e Invariantes..."
swiftc -target "${BUILD_ARCH}-apple-macos14.0" \
  -module-cache-path /tmp/clang-cache \
  -parse-as-library \
  -I build -L build -lLumaCleanCore \
  -Xlinker -rpath -Xlinker build \
  Tests/LumaCleanTests/TestRunner.swift \
  Tests/LumaCleanTests/RegressionTests.swift \
  Tests/LumaCleanTests/ServiceControllerTests.swift \
  Tests/LumaCleanTests/DataLossTests.swift \
  -o build/run_tests
TEST_DATA_DIR=$(mktemp -d)
trap 'rm -rf "$TEST_DATA_DIR"' EXIT
LUMACLEAN_DATA_DIRECTORY="$TEST_DATA_DIR" ./build/run_tests

if [ "${1:-}" = "--test-only" ]; then exit 0; fi

echo "==> 3. Compilando LumaCleanApp (SwiftUI)..."
swiftc -target "${BUILD_ARCH}-apple-macos14.0" \
  -module-cache-path /tmp/clang-cache \
  -parse-as-library \
  -I build -L build -lLumaCleanCore \
  -Xlinker -rpath -Xlinker @executable_path \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  Sources/LumaCleanApp/Theme/AppTheme.swift \
  Sources/LumaCleanApp/Theme/Components.swift \
  Sources/LumaCleanApp/ViewModels/LumaCleanViewModel.swift \
  Sources/LumaCleanApp/ViewModels/NotificationService.swift \
  Sources/LumaCleanApp/Views/FDAOnboardingBanner.swift \
  Sources/LumaCleanApp/Views/SidebarView.swift \
  Sources/LumaCleanApp/Views/DashboardView.swift \
  Sources/LumaCleanApp/Views/FlashCleanView.swift \
  Sources/LumaCleanApp/Views/UninstallerView.swift \
  Sources/LumaCleanApp/Views/LargeFilesView.swift \
  Sources/LumaCleanApp/Views/DuplicatesView.swift \
  Sources/LumaCleanApp/Views/StartupView.swift \
  Sources/LumaCleanApp/Views/DiskAnalyzerView.swift \
  Sources/LumaCleanApp/Views/PrivacyView.swift \
  Sources/LumaCleanApp/Views/ShredderView.swift \
  Sources/LumaCleanApp/Views/ToolkitView.swift \
  Sources/LumaCleanApp/Views/HistoryView.swift \
  Sources/LumaCleanApp/Views/SettingsView.swift \
  Sources/LumaCleanApp/Views/RAMProcessModalView.swift \
  Sources/LumaCleanApp/Views/RAMReportModalView.swift \
  Sources/LumaCleanApp/Views/OnboardingModalView.swift \
  Sources/LumaCleanApp/Views/EmptyTrashModalView.swift \
  Sources/LumaCleanApp/Views/MenuBarPanelView.swift \
  Sources/LumaCleanApp/Main.swift \
  -o build/LumaClean

echo "==> 4. Empaquetando y Firmando LumaClean.app..."
chmod +x package_lumaclean.sh create_dmg.sh
./package_lumaclean.sh
python3 scripts/verify_bundle.py LumaClean.app

echo "=================================================="
echo "   🎉 ¡LumaClean.app y Core compilados con éxito! "
echo "=================================================="
