#!/usr/bin/env python3
import os
from pathlib import Path
import subprocess
import sys
import tempfile

app = Path(sys.argv[1] if len(sys.argv) > 1 else 'LumaClean.app').resolve()
subprocess.run(['codesign', '--verify', '--deep', '--strict', str(app)], check=True)
with tempfile.TemporaryDirectory(prefix='LumaBundle-', dir='/tmp') as directory:
    subprocess.run([str(app / 'Contents/MacOS/LumaClean'), '--verify-bundle'],
                   env=dict(os.environ, LUMACLEAN_DATA_DIRECTORY=directory), check=True, timeout=20)
