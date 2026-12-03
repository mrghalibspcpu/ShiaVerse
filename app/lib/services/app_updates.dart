import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// Only versioned APKs from the app's own GitHub releases are eligible.
class AppUpdateRelease {
  const AppUpdateRelease({required this.version, required this.url, required this.sha256, required this.size});
  final String version;
  final String url;
  final String sha256;
  final int size;
}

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

/// Pure parsing/selection logic; no arbitrary remote links are accepted.
AppUpdateRelease? selectAppUpdate(Object? response, String currentVersion) {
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
    final expectedName = 'ShiaVerse-$version.apk';
    final expectedUrl = 'https://github.com/mrghalibspcpu/ShiaVerse/releases/download/app-v$version/$expectedName';
    for (final asset in assets) {
      if (asset is! Map || asset['name'] != expectedName || asset['browser_download_url'] != expectedUrl) continue;
      final digest = asset['digest'];
      final size = asset['size'];
      if (digest is! String || !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest) ||
          size is! int || size <= 0 || size > 300000000) continue;
      best = AppUpdateRelease(version: version, url: expectedUrl, sha256: digest.substring(7), size: size);
      break;
    }
  }
  return best;
}

class AppUpdates {
  static const _channel = MethodChannel('com.shiaai.app/update');
  static bool get supported => Platform.isAndroid;

  Future<AppUpdateRelease?> check() async {
    final installed = await _channel.invokeMethod<String>('version');
    if (installed == null) return null;
    final response = await http.get(Uri.https('api.github.com', '/repos/mrghalibspcpu/ShiaVerse/releases', {'per_page': '100'}),
      headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw const FormatException('Update service unavailable');
    return selectAppUpdate(jsonDecode(response.body), installed);
  }

  Future<String> status() async => await _channel.invokeMethod<String>('status') ?? 'none';
  Future<String> install() async => await _channel.invokeMethod<String>('install') ?? 'failed';
  Future<void> start(AppUpdateRelease release) => _channel.invokeMethod<void>('start', {
    'version': release.version, 'url': release.url, 'sha256': release.sha256, 'size': release.size,
  });
}
