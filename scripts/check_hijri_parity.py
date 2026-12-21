#!/usr/bin/env python3
"""The launcher plate's Islamic calendar must be the app's own calendar.

`app/lib/astro/hijri_calendar.dart` holds the Umm al-Qura month starts that the
rest of the app uses; `HijriCalendar.kt` holds a copy for the widget's process,
which cannot ask Flutter anything. A copy that drifts would put one date on the
home screen and another inside the app — the sort of difference nobody notices
until it is embarrassing.

The list in the Kotlin file is generated from the Dart one. This script fails the
build if the two ever disagree, and names the first index where they do.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DART = ROOT / 'app/lib/astro/hijri_calendar.dart'
KOTLIN = ROOT / 'app/android/app/src/main/kotlin/com/shiaai/app/HijriCalendar.kt'


def dart_table() -> list[int]:
    source = DART.read_text(encoding='utf-8')
    match = re.search(r'_kUmmAlQuraMonthStarts\s*=\s*<int>\[(.*?)\n\];', source, re.S)
    if not match:
        raise SystemExit(f'{DART}: could not find _kUmmAlQuraMonthStarts')
    body = re.sub(r'//.*', '', match.group(1))
    return [int(value) for value in re.findall(r'\d+', body)]


def kotlin_table() -> list[int]:
    source = KOTLIN.read_text(encoding='utf-8')
    match = re.search(r'MONTH_STARTS\s*=\s*intArrayOf\((.*?)\n\s*\)', source, re.S)
    if not match:
        raise SystemExit(f'{KOTLIN}: could not find MONTH_STARTS')
    body = re.sub(r'//.*', '', match.group(1))
    return [int(value) for value in re.findall(r'\d+', body)]


def main() -> int:
    dart = dart_table()
    kotlin = kotlin_table()
    if len(dart) != len(kotlin):
        print(
            f'FAIL: {len(dart)} month starts in Dart but {len(kotlin)} in Kotlin',
            file=sys.stderr,
        )
        return 1
    for index, (left, right) in enumerate(zip(dart, kotlin)):
        if left != right:
            year = 1430 + index // 12
            month = index % 12 + 1
            print(
                f'FAIL: month {month} of {year} AH is {left} in Dart and {right} in Kotlin',
                file=sys.stderr,
            )
            return 1
    print(f'Umm al-Qura table matches: {len(dart)} month starts, 1430-1480 AH')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
