import 'package:flutter_test/flutter_test.dart';
import 'package:shiaverse/services/app_updates.dart';

const String _digest = 'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Map<String, Object> asset(
  String name,
  String version, {
  String? url,
  String? digest,
  int size = 40000000,
}) => {
  'name': name,
  'browser_download_url': url ??
      'https://github.com/mrghalibspcpu/ShiaVerse/releases/download/app-v$version/$name',
  'digest': digest ?? _digest,
  'size': size,
};

Map<String, Object> release(String version, {String? url, String? digest, bool draft = false}) => {
  'tag_name': 'app-v$version',
  'draft': draft,
  'assets': <Map<String, Object>>[
    asset('ShiaVerse-$version.apk', version, url: url, digest: digest, size: 85000000),
  ],
};

/// A full release: the universal APK plus one file per CPU.
Map<String, Object> perAbiRelease(String version) => {
  'tag_name': 'app-v$version',
  'draft': false,
  'assets': <Map<String, Object>>[
    asset('ShiaVerse-$version.apk', version),
    for (final abi in kUpdateAbis) asset('ShiaVerse-$version-$abi.apk', version),
  ],
};

void main() {
  test('selects the highest newer version, not a data tag or draft', () {
    final update = selectAppUpdate([
      release('1.32.9'),
      release('1.33.0'),
      release('2.0.0', draft: true),
      {'tag_name': 'databases-v2', 'assets': []},
    ], '1.32.2');
    expect(update?.version, '1.33.0');
    expect(selectAppUpdate([release('1.32.2')], '1.32.2'), isNull);
  });

  test('rejects unrelated or unverified downloads', () {
    expect(selectAppUpdate([release('1.33.0', url: 'https://evil.invalid/fake.apk')], '1.32.2'), isNull);
    expect(selectAppUpdate([release('1.33.0', digest: 'sha256:bad')], '1.32.2'), isNull);
    expect(selectAppUpdate([release('1.33.0')], 'not-a-version'), isNull);
  });

  test('a phone downloads its own CPU file, not the universal APK', () {
    final update = selectAppUpdate([perAbiRelease('1.34.0')], '1.33.7', abis: ['arm64-v8a', 'armeabi-v7a']);
    expect(update?.url.endsWith('/ShiaVerse-1.34.0-arm64-v8a.apk'), isTrue);
    expect(update?.size, 40000000);
  });

  test('the CPU list is honoured in the phone’s own order', () {
    final update = selectAppUpdate([perAbiRelease('1.34.0')], '1.33.7', abis: ['x86_64']);
    expect(update?.url.endsWith('/ShiaVerse-1.34.0-x86_64.apk'), isTrue);
  });

  test('without a known CPU, or with a broken split, the universal APK is used', () {
    final noAbi = selectAppUpdate([perAbiRelease('1.34.0')], '1.33.7');
    expect(noAbi?.url.endsWith('/ShiaVerse-1.34.0.apk'), isTrue);

    final unknownAbi = selectAppUpdate([perAbiRelease('1.34.0')], '1.33.7', abis: ['mips']);
    expect(unknownAbi?.url.endsWith('/ShiaVerse-1.34.0.apk'), isTrue);

    // A split whose link points somewhere else is not a candidate at all.
    final tampered = perAbiRelease('1.34.0');
    (tampered['assets'] as List)[1] = asset(
      'ShiaVerse-1.34.0-arm64-v8a.apk',
      '1.34.0',
      url: 'https://evil.invalid/ShiaVerse-1.34.0-arm64-v8a.apk',
    );
    final fallback = selectAppUpdate([tampered], '1.33.7', abis: ['arm64-v8a']);
    expect(fallback?.url.endsWith('/ShiaVerse-1.34.0.apk'), isTrue);
  });
}
