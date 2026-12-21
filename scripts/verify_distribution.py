#!/usr/bin/env python3
"""Verificación de distribución con montaje solo lectura y destino temporal."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parent.parent
os.chdir(root)
image = Path(sys.argv[1] if len(sys.argv) > 1 else 'build/LumaClean.dmg').resolve()
def run(*args, **kwargs):
    return subprocess.run([str(arg) for arg in args], check=True, **kwargs)
run('hdiutil', 'verify', image)
with tempfile.TemporaryDirectory(prefix='LumaDMG-', dir='/tmp') as directory:
    test_root = Path(directory)
    mount = test_root / 'Mounted'
    mount.mkdir()
    run('hdiutil', 'attach', image, '-readonly', '-nobrowse', '-mountpoint', mount)
    try:
        app = mount / 'LumaClean.app'
        run('codesign', '--verify', '--deep', '--strict', app)
        assert (mount / 'Applications').is_symlink()
        assert os.readlink(mount / 'Applications') == '/Applications'
        for name in ('install.sh', 'Instalar_LumaClean.command'):
            assert os.access(mount / name, os.X_OK)
            run('bash', '-n', mount / name)
        for name in ('Contents/MacOS/LumaClean', 'Contents/Frameworks/libLumaCleanCore.dylib', 'Contents/Info.plist'):
            run('cmp', root / 'LumaClean.app' / name, app / name)
        environment = dict(os.environ, LUMACLEAN_DATA_DIRECTORY=str(test_root / 'smoke-data'))
        run(app / 'Contents/MacOS/LumaClean', '--verify-bundle', env=environment, timeout=20)
        run(mount / 'install.sh', '--destination', test_root / 'Installed', '--no-open')
        run('codesign', '--verify', '--deep', '--strict', test_root / 'Installed/LumaClean.app')
    finally:
        run('hdiutil', 'detach', mount)
print('DMG verificado: bundle idéntico, enlace Applications, instalador completo y arranque de diagnóstico correctos.')
