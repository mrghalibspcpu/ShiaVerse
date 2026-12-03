import 'package:flutter_test/flutter_test.dart';
import 'package:shiaverse/services/app_updates.dart';

Map<String, Object> release(String version, {String? url, String? digest, bool draft = false}) => {
  'tag_name': 'app-v$version', 'draft': draft,
  'assets': [{
    'name': 'ShiaVerse-$version.apk',
    'browser_download_url': url ?? 'https://github.com/mrghalibspcpu/ShiaVerse/releases/download/app-v$version/ShiaVerse-$version.apk',
    'digest': digest ?? 'sha256:${'a' * 64}', 'size': 85000000,
  }],
};

void main() {
  test('selects the highest newer version, not a data tag or draft', () {
    final update = selectAppUpdate([
      release('1.32.9'), release('1.33.0'), release('2.0.0', draft: true),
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
}
