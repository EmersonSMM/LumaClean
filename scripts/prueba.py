#!/usr/bin/env python3
"""Arma y abre 'LumaClean Prueba' sin Xcode: identificador propio, datos aparte y modo simulación.

Solo para probar. Trabaja sobre una copia del código; no modifica Sources ni la app instalada.
"""
import json, os, pathlib, plistlib, re, shutil, subprocess

# LUMACLEAN_REAL=1: compila la app real (mismo identificador, sin datos aparte) en build/real/LumaClean.app, sin abrirla.
REAL = os.environ.get('LUMACLEAN_REAL') == '1'

repo = pathlib.Path(__file__).resolve().parent.parent
out = repo / 'build' / ('real' if REAL else 'prueba')
code = out / 'codigo'
app = out / ('LumaClean.app' if REAL else 'LumaClean Prueba.app')
data = out / 'datos'
run = lambda *a: subprocess.run([str(x) for x in a], check=True, cwd=repo)

shutil.rmtree(code, ignore_errors=True)
shutil.rmtree(app, ignore_errors=True)
shutil.copytree(repo / 'Sources/LumaCleanApp', code)
for f in code.rglob('*.swift'):
    f.write_text(f.read_text().replace('@State ', '@LocalState '))
# El menú «Nuevo» de SwiftUI falla en esta combinación de compilador y sistema; la copia de prueba lo omite.
main = code / 'Main.swift'
text = main.read_text()
assert text.count('.windowToolbarStyle(.unified)') == 1
main.write_text(text.replace('.windowToolbarStyle(.unified)', '.windowToolbarStyle(.unified)\n        .commands { CommandGroup(replacing: .newItem) { } }'))
import os
if os.environ.get('SIN_ISINSERTED'):
    text = main.read_text()
    assert text.count('MenuBarExtra(isInserted: $viewModel.showMenuBarIcon)') == 1
    main.write_text(text.replace('MenuBarExtra(isInserted: $viewModel.showMenuBarIcon)', 'MenuBarExtra'))
(code / 'Shim.swift').write_text('''import SwiftUI
import Combine

/// Caja observable sin @Published (sus rutas de clave genéricas fallan con este compilador).
final class LocalStateBox<Value>: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    var value: Value { willSet { objectWillChange.send() } }
    init(_ value: Value) { self.value = value }
}

/// Sustituto de @State (su macro solo viene con Xcode).
@propertyWrapper struct LocalState<Value>: DynamicProperty {
    @StateObject private var box: LocalStateBox<Value>
    init(wrappedValue: Value) { _box = StateObject(wrappedValue: LocalStateBox(wrappedValue)) }
    var wrappedValue: Value {
        get { box.value }
        nonmutating set { box.value = newValue }
    }
    var projectedValue: Binding<Value> {
        let box = self.box
        return Binding(get: { box.value }, set: { box.value = $0 })
    }
}
''')
macos, frameworks, resources = (app / 'Contents' / n for n in ('MacOS', 'Frameworks', 'Resources'))
for d in (macos, frameworks, resources) + (() if REAL else (data,)):
    d.mkdir(parents=True, exist_ok=True)

core = re.findall(r'^\s+(Sources/LumaCleanCore/\S+\.swift)', (repo / 'build_lumaclean.sh').read_text(), re.M)
common = ['swiftc', '-target', 'arm64-apple-macos14.0', '-module-cache-path', out / 'cache', '-parse-as-library']
dylib = frameworks / 'libLumaCleanCore.dylib'
run(*common, '-emit-module', '-emit-module-path', out / 'LumaCleanCore.swiftmodule', '-module-name', 'LumaCleanCore',
    '-emit-library', '-Xlinker', '-install_name', '-Xlinker', '@rpath/libLumaCleanCore.dylib', *core, '-o', dylib)
run(*common, '-I', out, '-L', frameworks, '-lLumaCleanCore',
    '-Xlinker', '-rpath', '-Xlinker', '@executable_path/../Frameworks',
    *sorted(code.rglob('*.swift')), '-o', macos / 'LumaClean')

for name in ('AppIcon.icns', 'MenuIcon.png', 'MenuIcon@2x.png'):
    if (repo / name).exists():
        shutil.copy(repo / name, resources / name)
text = (repo / 'package_lumaclean.sh').read_text()
info = plistlib.loads(text[text.index('<?xml'):text.index('</plist>') + 8].encode())
if not REAL:
    info.pop('CFBundleURLTypes', None)
    info['CFBundleIdentifier'] = 'com.antigravity.LumaClean.prueba'
    info['CFBundleName'] = info['CFBundleDisplayName'] = 'LumaClean Prueba'
(app / 'Contents/Info.plist').write_bytes(plistlib.dumps(info))
run('codesign', '--force', '--sign', '-', dylib)
run('codesign', '--force', '--sign', '-', app)

settings = data / 'settings.json'
if REAL:
    print('Compilada:', app)
    raise SystemExit
if not settings.exists():
    settings.write_text(json.dumps({'dryRunMode': True, 'useTrash': True, 'whitelist': [], 'isFirstLaunch': True}))
# Sin estado de ventanas guardado: una posición antigua puede dejar la ventana fuera de pantalla.
subprocess.run(['defaults', 'delete', 'com.antigravity.LumaClean.prueba'], stderr=subprocess.DEVNULL)
shutil.rmtree(pathlib.Path.home() / 'Library/Saved Application State/com.antigravity.LumaClean.prueba.savedState', ignore_errors=True)
run('open', '-n', '--env', f'LUMACLEAN_DATA_DIRECTORY={data}', app)
print('Abierta:', app)
