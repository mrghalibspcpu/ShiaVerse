/// Which store the running build came from.
///
/// ShiaVerse ships in two editions from one codebase:
///
/// * the **direct-download edition** (`apkpure` Android flavor, the default
///   when no `--dart-define` is passed) — everything the published 1.35.3 APK
///   had: Sada-e-Quran recitation, دینی مسائل (fatawa), and the GitHub
///   auto-updater. This is the edition APKPure hosts and existing installs
///   update to.
/// * the **Google Play edition** (`playstore` Android flavor, built with
///   `--dart-define=PLAY_STORE=true`) — the same library without the parts
///   Google Play does not allow: no recitation/audio page, no fatawa
///   downloads, no self-updater, and only the ordinary permissions prayer
///   reminders actually need.
///
/// The flag is a compile-time constant on purpose: in a Play build every
/// guarded branch folds away, so the removed features are not merely hidden
/// but absent. Pure Dart (no Flutter import) so every layer — models, the
/// data catalog, the repository — can read it the same way.
const bool kPlayStoreEdition = bool.fromEnvironment(
  'PLAY_STORE',
  defaultValue: false,
);
