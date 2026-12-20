import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiaverse/device_profile.dart';
import 'package:shiaverse/widgets/reader_kit.dart';

/// 1.34: only a tablet grows the readers' text. A phone must stay exactly as
/// it was, and the reader's own «حروف کا سائز» choice still multiplies on top.
void main() {
  tearDown(DeviceProfile.reset);

  test('a phone keeps the reader text at the chosen size', () {
    DeviceProfile.apply(const Size(360, 800));
    expect(DeviceProfile.isTablet, isFalse);
    expect(DeviceProfile.textBoost, 1);
    const preferences = ReaderPreferences(fontScale: 1.0);
    expect(preferences.effectiveScale, 1.0);
    const larger = ReaderPreferences(fontScale: 1.3);
    expect(larger.effectiveScale, closeTo(1.3, 1e-9));
  });

  test('a tablet portrait window boosts the matn and the translation', () {
    DeviceProfile.apply(const Size(800, 1280));
    expect(DeviceProfile.isTablet, isTrue);
    expect(DeviceProfile.textBoost, greaterThan(1.1));
    const preferences = ReaderPreferences(fontScale: 1.0);
    expect(preferences.effectiveScale, closeTo(DeviceProfile.tabletTextBoost, 1e-9));
    // The saved preference itself is untouched, so the slider in the settings
    // still shows what the reader picked.
    expect(preferences.fontScale, 1.0);
  });

  test('the boost is bounded, so a large choice cannot overflow a page', () {
    DeviceProfile.apply(const Size(1024, 1366));
    const preferences = ReaderPreferences(fontScale: 1.6);
    expect(preferences.effectiveScale, lessThanOrEqualTo(2.2));
    expect(preferences.effectiveScale, greaterThan(1.6));
  });

  test('a short-side rule decides tablet or phone, not the orientation', () {
    DeviceProfile.apply(const Size(1280, 800));
    expect(DeviceProfile.isTablet, isTrue, reason: 'rotation must not demote a tablet');
    DeviceProfile.apply(const Size(432, 480));
    expect(DeviceProfile.isTablet, isFalse);
  });
}
