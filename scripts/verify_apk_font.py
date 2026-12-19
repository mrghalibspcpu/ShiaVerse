#!/usr/bin/env python3
"""Verify that each release APK retains exactly one unmodified Hashmi font."""
import hashlib
import sys
import zipfile
from pathlib import Path

font = Path('app/android/app/src/main/res/font/hashmi_nastaleeq.ttf').read_bytes()
expected = hashlib.sha256(font).hexdigest()
for path in map(Path, sys.argv[1:]):
    with zipfile.ZipFile(path) as apk:
        fonts = [i for i in apk.infolist() if 'hashmi' in i.filename.lower() and i.filename.lower().endswith(('.ttf', '.otf'))]
        if len(fonts) != 1:
            raise SystemExit(f'{path}: expected exactly one Hashmi font, found {[i.filename for i in fonts]}')
        item = fonts[0]
        actual = hashlib.sha256(apk.read(item)).hexdigest()
        if actual != expected:
            raise SystemExit(f'{path}: Hashmi font differs from original')
        print(f'{path}: one original font {item.filename}, {item.file_size} bytes ({item.compress_size} in APK)')
if len(sys.argv) < 2:
    raise SystemExit('Usage: verify_apk_font.py APK [APK ...]')
