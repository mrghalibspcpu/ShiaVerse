#!/usr/bin/env python3
"""Verify the fonts each release APK carries.

Two rules, both learned from real regressions:

* The Urdu Nastaleeq face is packed **exactly once**, as the Android resource
  the Flutter side, the Quran WebView and the launcher widget all read. A
  second copy as a Flutter asset doubled the APK for nothing.
* The Arabic matn face is the owner's Hashmi Qalmi Arabic — packed once as a
  Flutter asset — and the retired AlQalam Quran Majeed face is gone entirely.
"""
import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
URDU = ROOT / 'app/android/app/src/main/res/font/hashmi_nastaleeq.ttf'
ARABIC = ROOT / 'app/assets/fonts/HashmiQalmiArabic-Regular.ttf'
RETIRED = ('AlQalam', 'alqalam')


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def check(apk_path: Path) -> None:
    urdu = URDU.read_bytes()
    urdu_sha = digest(urdu)
    arabic_sha = digest(ARABIC.read_bytes()) if ARABIC.is_file() else None

    with zipfile.ZipFile(apk_path) as apk:
        entries = apk.infolist()
        # Android's resource packager may shorten resource paths, so match the
        # Urdu font by size and content, not by a resource's original filename.
        fonts = [
            item for item in entries
            if item.file_size == len(urdu) and digest(apk.read(item)) == urdu_sha
        ]
        if len(fonts) != 1:
            raise SystemExit(
                f'{apk_path}: expected exactly one original Hashmi font, '
                f'found {[i.filename for i in fonts]}'
            )
        print(f'{apk_path}: one original Urdu font {fonts[0].filename}, '
              f'{fonts[0].file_size} bytes ({fonts[0].compress_size} in APK)')

        if arabic_sha:
            arabic = [
                item for item in entries
                if item.file_size == ARABIC.stat().st_size and digest(apk.read(item)) == arabic_sha
            ]
            if len(arabic) != 1:
                raise SystemExit(
                    f'{apk_path}: expected exactly one Hashmi Qalmi Arabic font, '
                    f'found {[i.filename for i in arabic]}'
                )
            print(f'{apk_path}: one Hashmi Qalmi Arabic font {arabic[0].filename}, '
                  f'{arabic[0].file_size} bytes ({arabic[0].compress_size} in APK)')

        retired = [
            item.filename for item in entries
            if any(marker.lower() in item.filename.lower() for marker in RETIRED)
        ]
        if retired:
            raise SystemExit(f'{apk_path}: retired Arabic font still packed: {retired}')


def main(argv: list[str]) -> int:
    paths = [Path(arg) for arg in argv[1:]]
    if not paths:
        print('Usage: verify_apk_font.py APK [APK ...]', file=sys.stderr)
        return 2
    for path in paths:
        check(path)
    return 0


if __name__ == '__main__':
    raise SystemExit(main(sys.argv))
