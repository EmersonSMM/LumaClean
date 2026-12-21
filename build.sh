#!/bin/bash
set -e

echo "==> Compilando BuhoClonerCore..."
mkdir -p build /tmp/clang-cache
swiftc -target arm64-apple-macos14.0 \
  -module-cache-path /tmp/clang-cache \
  -parse-as-library \
  -emit-module -module-name BuhoClonerCore \
  -emit-library \
  Sources/BuhoClonerCore/Common/Models.swift \
  Sources/BuhoClonerCore/Junk/JunkCleaner.swift \
  Sources/BuhoClonerCore/Uninstaller/AppUninstaller.swift \
  Sources/BuhoClonerCore/LargeFiles/LargeFilesFinder.swift \
  Sources/BuhoClonerCore/Duplicates/DuplicateFinder.swift \
  Sources/BuhoClonerCore/Startup/StartupManager.swift \
  Sources/BuhoClonerCore/Toolkit/SystemToolkit.swift \
  -o build/libBuhoClonerCore.dylib

echo "==> Compilando BuhoClonerApp..."
swiftc -target arm64-apple-macos14.0 \
  -module-cache-path /tmp/clang-cache \
  -parse-as-library \
  -I build -L build -lBuhoClonerCore \
  -Xlinker -rpath -Xlinker @executable_path \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  Sources/BuhoClonerApp/ViewModels/AppViewModel.swift \
  Sources/BuhoClonerApp/Views/SidebarView.swift \
  Sources/BuhoClonerApp/Views/FlashCleanView.swift \
  Sources/BuhoClonerApp/Views/UninstallerView.swift \
  Sources/BuhoClonerApp/Views/LargeFilesView.swift \
  Sources/BuhoClonerApp/Views/DuplicatesView.swift \
  Sources/BuhoClonerApp/Views/StartupView.swift \
  Sources/BuhoClonerApp/Views/ToolkitView.swift \
  Sources/BuhoClonerApp/Main.swift \
  -o build/BuhoCloner

echo "==> Empaquetando BuhoCloner.app..."
chmod +x package_app.sh
./package_app.sh

echo "==> ¡Compilación y empaquetado finalizados con éxito!"
