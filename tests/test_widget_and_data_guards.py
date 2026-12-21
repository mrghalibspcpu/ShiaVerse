"""The 1.35 guards that keep the plate and the library honest.

Two promises that a later edit could quietly undo:

* the widget's Islamic calendar is the app's calendar (same table, same days);
* the marjas' fatwa books live in the download manifest, not in the APK bundle;
* the plate never reads a Flutter preference with a fixed type, and never sends
  the launcher an action it may refuse (1.35.1's blank widget, in one place).
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))

import check_hijri_parity  # noqa: E402
import verify_apk_data  # noqa: E402


class HijriParityTest(unittest.TestCase):
    def test_kotlin_table_is_the_dart_table(self):
        self.assertEqual(check_hijri_parity.dart_table(), check_hijri_parity.kotlin_table())

    def test_table_covers_the_documented_years(self):
        table = check_hijri_parity.dart_table()
        # 1430 through 1480 AH plus the sentinel that starts 1481.
        self.assertEqual(len(table), 51 * 12 + 1)
        self.assertTrue(all(left < right for left, right in zip(table, table[1:])))

    def test_script_reports_success(self):
        self.assertEqual(check_hijri_parity.main(), 0)


class WidgetPreferenceTest(unittest.TestCase):
    """`shared_preferences` writes Dart ints as Java longs; `getInt` throws."""

    PROVIDER = ROOT / 'app/android/app/src/main/kotlin/com/shiaai/app/MomentWidgetProvider.kt'

    def source(self):
        return self.PROVIDER.read_text(encoding='utf-8')

    def test_every_flutter_preference_goes_through_a_tolerant_reader(self):
        source = self.source()
        self.assertIn('private fun intPreference(', source)
        self.assertIn('private fun longPreference(', source)
        self.assertIn('private fun stringPreference(', source)
        # The only direct reads left are inside the three helpers themselves.
        self.assertEqual(source.count('shared.getInt('), 2, 'raw int read of a Flutter preference')
        self.assertEqual(source.count('shared.getLong('), 2, 'raw long read of a Flutter preference')
        self.assertEqual(source.count('shared.getString('), 3, 'raw string read of a Flutter preference')

    def test_the_plate_falls_back_instead_of_going_blank(self):
        source = self.source()
        self.assertIn('private fun paintEmergency(', source)
        self.assertIn('paintOne(context, manager, id, stable)', source)
        self.assertIn('runCatching { hijriLabel(shared) }', source)

    def test_no_remotable_action_that_launchers_may_refuse(self):
        self.assertNotIn('"setMaxLines"', self.source())


class FatwaDeliveryTest(unittest.TestCase):
    def test_manifest_lists_the_marja_books(self):
        names = {entry['name'] for entry in verify_apk_data.fatwa_packages()}
        self.assertIn('najafi_urdu_fatawa.sqlite', names)
        self.assertIn('sistani_urdu_fatawa.sqlite', names)

    def test_every_fatwa_book_is_pinned(self):
        for entry in verify_apk_data.fatwa_packages():
            self.assertEqual(len(entry['sha256']), 64, entry['name'])
            self.assertGreater(int(entry['size_bytes']), 0, entry['name'])

    def test_no_fatwa_book_sits_in_the_bundle(self):
        self.assertEqual(verify_apk_data.check_bundle(), [])


if __name__ == '__main__':
    unittest.main()
