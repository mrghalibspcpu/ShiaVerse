# ShiaVerse 1.32.2

* Sada-e-Quran uses the full safe area without the Flutter app bar or radial
  menu. Android back stops audio and invalidates pending requests before leaving;
  the rest of the app is portrait, while this page allows sensor rotation.
* Release builds obfuscate Dart symbols. This makes reverse engineering harder,
  not impossible: Android APKs (including bundled HTML, assets and native code)
  cannot be made uninspectable, especially with the source repository public.
* An Android startup check reads versioned GitHub releases and offers a newer
  universal APK. The Android DownloadManager continues the download in the
  background. Size, SHA-256, package ID, signing certificate and version code are
  checked before offering installation; failed or offline checks do not block
  the app. An update-ready notification opens the app. When notifications are
  unavailable, reopening the app shows the same install prompt.
* Android's package installer and unknown-sources permission require explicit
  user confirmation. An app cannot silently install and automatically reopen
  itself on ordinary Android devices; after confirming installation the user can
  tap Open. The existing installation must have the same signing certificate.
* Xplore Xtra shows only working features and the hadith count is 11.
