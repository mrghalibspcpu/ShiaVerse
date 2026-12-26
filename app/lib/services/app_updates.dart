import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../store_edition.dart';

/// Only versioned APKs from the app's own GitHub releases are eligible.
class AppUpdateRelease {
  const AppUpdateRelease({
    required this.version,
    required this.url,
    required this.sha256,
    required this.size,
  });

  final String version;
  final String url;
  final String sha256;
  final int size;
}

/// The per-CPU files the release publishes, best first. Almost every phone is
/// `arm64-v8a`; downloading that split instead of the universal APK is about a
/// third fewer bytes (79 MB against 116 MB for 1.34.0), which is the
/// difference between a quick update and a slow one on a mobile connection.
const List<String> kUpdateAbis = <String>['arm64-v8a', 'armeabi-v7a', 'x86_64'];

List<int>? _version(String value) {
  if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(value)) return null;
  return value.split('.').map(int.parse).toList();
}

bool _newer(String candidate, String current) {
  final a = _version(candidate);
  final b = _version(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// The release asset this phone should download: the split for its own CPU
/// when the release carries one, the universal APK otherwise. Returns null
/// when the asset is not the exact file the app expects, so an unrelated link
/// can never be downloaded.
AppUpdateRelease? _assetRelease(
  List<dynamic> assets,
  String version,
  String? abi,
) {
  final byName = <String, Map<dynamic, dynamic>>{};
  for (final asset in assets) {
    if (asset is Map) {
      final name = asset['name'];
      if (name is String) byName[name] = asset;
    }
  }
  final names = <String>[
    if (abi != null && kUpdateAbis.contains(abi)) 'ShiaVerse-$version-$abi.apk',
    'ShiaVerse-$version.apk',
  ];
  for (final name in names) {
    final asset = byName[name];
    if (asset == null) continue;
    final expectedUrl =
        'https://github.com/mrghalibspcpu/ShiaVerse/releases/download/app-v$version/$name';
    if (asset['browser_download_url'] != expectedUrl) continue;
    final digest = asset['digest'];
    final size = asset['size'];
    if (digest is! String ||
        !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest) ||
        size is! int ||
        size <= 0 ||
        size > 300000000) {
      continue;
    }
    return AppUpdateRelease(
      version: version,
      url: expectedUrl,
      sha256: digest.substring(7),
      size: size,
    );
  }
  return null;
}

/// Pure parsing/selection logic; no arbitrary remote links are accepted.
///
/// [abis] is the phone's own CPU list (`Build.SUPPORTED_ABIS`), so the update
/// is the small per-CPU file when there is one. Omitted, the universal APK is
/// used — which is what the tests and any older caller get.
AppUpdateRelease? selectAppUpdate(
  Object? response,
  String currentVersion, {
  List<String> abis = const <String>[],
}) {
  if (response is! List) return null;
  AppUpdateRelease? best;
  for (final entry in response) {
    if (entry is! Map || entry['draft'] == true) continue;
    final tag = entry['tag_name'];
    if (tag is! String || !tag.startsWith('app-v')) continue;
    final version = tag.substring(5);
    if (!_newer(version, currentVersion)) continue;
    if (best != null && !_newer(version, best.version)) continue;
    final assets = entry['assets'];
    if (assets is! List) continue;
    // The phone's own order is its priority order; the first architecture the
    // release actually publishes wins.
    String? abi;
    for (final candidate in abis) {
      if (kUpdateAbis.contains(candidate)) {
        abi = candidate;
        break;
      }
    }
    final release = _assetRelease(assets, version, abi);
    if (release != null) best = release;
  }
  return best;
}

class AppUpdates {
  static const MethodChannel _channel = MethodChannel('com.shiaai.app/update');
  static bool get supported => Platform.isAndroid;

  Future<AppUpdateRelease?> check() async {
    // The Play edition has no self-updater at all: Google Play delivers its
    // updates, and a second update channel would breach Play policy.
    if (kPlayStoreEdition) return null;
    final installed = await _channel.invokeMethod<String>('version');
    if (installed == null) return null;
    final abis = await _channel.invokeListMethod<String>('abis') ?? const <String>[];
    final response = await http
        .get(
          Uri.https('api.github.com', '/repos/mrghalibspcpu/ShiaVerse/releases', {
            'per_page': '100',
          }),
          headers: {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw const FormatException('Update service unavailable');
    return selectAppUpdate(jsonDecode(response.body), installed, abis: abis);
  }

  Future<String> status() async {
    if (kPlayStoreEdition) return 'none';
    return await _channel.invokeMethod<String>('status') ?? 'none';
  }

  Future<String> install() async {
    if (kPlayStoreEdition) return 'unsupported';
    return await _channel.invokeMethod<String>('install') ?? 'failed';
  }

  /// The installed version exactly as Android reports it, e.g. `1.34.0 (10058)`.
  /// The About card reads this instead of a constant written into the code, so
  /// it can never disagree with the APK that is actually installed.
  Future<String?> versionInfo() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('versionInfo');
    } catch (_) {
      return null;
    }
  }

  Future<void> start(AppUpdateRelease release) async {
    if (kPlayStoreEdition) return;
    await _channel.invokeMethod<void>('start', {
      'version': release.version,
      'url': release.url,
      'sha256': release.sha256,
      'size': release.size,
    });
  }
}
