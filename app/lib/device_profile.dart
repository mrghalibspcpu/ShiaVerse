import 'package:flutter/widgets.dart';

/// The shape of the screen the app is running on, measured once.
///
/// Two decisions depend on it:
///
/// * **Portrait.** The app is a phone-shaped reading app; the main activity is
///   declared `portrait` and Flutter also locks the orientation, so this is
///   only a description of the result.
/// * **Tablet type size.** A 10-inch tablet at the same font size as a phone
///   makes the matn and the translation of a book look small from reading
///   distance. Only the readers (matn, translation, notes) grow on a tablet,
///   and the reader's own «حروف کا سائز» slider still multiplies on top, so a
///   reader who wants the old size can always turn it down.
///
/// A "tablet" is the usual Android breakpoint: the shortest side of the window
/// is at least 600 logical pixels.
class DeviceProfile {
  const DeviceProfile._();

  /// Shortest window side at or above which the device reads as a tablet.
  static const double tabletBreakpoint = 600;

  /// How much the reader's text grows on a tablet.
  static const double tabletTextBoost = 1.18;

  static bool _tablet = false;
  static double _boost = 1;

  /// True when the window is tablet-sized (shortest side >= 600 dp).
  static bool get isTablet => _tablet;

  /// Multiplier applied to the readers' text on a tablet; 1.0 on a phone.
  static double get textBoost => _boost;

  /// Measures the window the engine reports. Called once from `main()` before
  /// the first frame, so every reader opens at the right size immediately.
  static void measure() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return;
    apply(view.physicalSize / view.devicePixelRatio);
  }

  /// The pure part, so the layout tests can describe a phone or a tablet
  /// without a real window.
  static void apply(Size windowSize) {
    if (!windowSize.isFinite || windowSize.isEmpty) return;
    _tablet = windowSize.shortestSide >= tabletBreakpoint;
    _boost = _tablet ? tabletTextBoost : 1;
  }

  /// Puts the process back to the phone defaults (used by tests).
  @visibleForTesting
  static void reset() {
    _tablet = false;
    _boost = 1;
  }
}
