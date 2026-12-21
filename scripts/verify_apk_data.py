#!/usr/bin/env python3
"""Two halves of one promise about the دینی مسائل books.

The promised thing is this: the fatawa the app reads are **not inside the APK**.
They are fetched by the reader, one book at a time, from the release the project
publishes — the Urdu text is the project's own rendering of the marja's published
rulings, the app is free and carries no advertising, and nothing is redistributed
inside a package that anyone could unpack and sell.

Two things can quietly break that promise, so both are checked here:

* a fatwa database finding its way back into `app/assets/databases/` and thus
  into the APK bundle, and
* the download manifest losing a fatwa entry (or its pinned digest), which would
  leave the app with a book it can neither bundle nor fetch.
"""
from __future__ import annotations

import json
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / 'app/assets/database-manifest.json'
BUNDLED = ROOT / 'app/assets/databases'

FATWA_SUFFIXES = ('.sqlite', '.sqlite3', '.db', '.db.gz')


def fatwa_packages() -> list[dict]:
    manifest = json.loads(MANIFEST.read_text(encoding='utf-8'))
    return [entry for entry in manifest['databases'] if entry.get('source') == 'fatwa']


def check_manifest() -> list[str]:
    packages = fatwa_packages()
    problems: list[str] = []
    if len(packages) < 2:
        problems.append(f'expected the marja fatwa books in the manifest, found {len(packages)}')
    for entry in packages:
        if len(entry.get('sha256', '')) != 64:
            problems.append(f"{entry.get('name')}: manifest has no pinned sha256")
        if int(entry.get('size_bytes') or 0) <= 0:
            problems.append(f"{entry.get('name')}: manifest has no size")
    print(f'manifest: {len(packages)} fatwa books listed as downloads: '
          f"{', '.join(entry['name'] for entry in packages)}")
    return problems


def check_bundle() -> list[str]:
    problems: list[str] = []
    names = {entry['name'] for entry in fatwa_packages()}
    if BUNDLED.is_dir():
        for path in sorted(BUNDLED.iterdir()):
            if not path.is_file():
                continue
            if path.name in names or path.name in {f'{name}.gz' for name in names}:
                problems.append(f'{path.name} is a fatwa book sitting in the APK bundle')
    print(f'bundle: {len(list(BUNDLED.glob("*"))) if BUNDLED.is_dir() else 0} files in '
          'app/assets/databases, none of them a fatwa book'
          if not problems else 'bundle: fatwa book found in the bundle')
    return problems


def check_apk(apk_path: Path) -> list[str]:
    problems: list[str] = []
    names = {entry['name'] for entry in fatwa_packages()}
    with zipfile.ZipFile(apk_path) as apk:
        packed = [
            item.filename for item in apk.infolist()
            if any(item.filename.endswith(name) for name in names)
            or re.search(r'(najafi|sistani|khamenei)_urdu_fatawa', item.filename)
        ]
    if packed:
        problems.append(f'{apk_path}: fatwa books are packed in the APK: {packed}')
    else:
        print(f'{apk_path}: no fatwa book inside the APK')
    return problems


def main(argv: list[str]) -> int:
    problems = check_manifest() + check_bundle()
    for argument in argv[1:]:
        problems += check_apk(Path(argument))
    for problem in problems:
        print(f'FAIL: {problem}', file=sys.stderr)
    return 1 if problems else 0


if __name__ == '__main__':
    raise SystemExit(main(sys.argv))
