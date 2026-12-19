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
        # Android's resource packager may shorten resource paths, so match the
        # font by size and content, not by a resource's original filename.
        fonts = [i for i in apk.infolist()
                 if i.file_size == len(font) and hashlib.sha256(apk.read(i)).hexdigest() == expected]
        if len(fonts) != 1:
            raise SystemExit(f'{path}: expected exactly one original Hashmi font, found {[i.filename for i in fonts]}')
        item = fonts[0]
        print(f'{path}: one original font {item.filename}, {item.file_size} bytes ({item.compress_size} in APK)')
if len(sys.argv) < 2:
    raise SystemExit('Usage: verify_apk_font.py APK [APK ...]')
