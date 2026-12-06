import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiaverse/data_packages.dart';
import 'package:shiaverse/models.dart';

/// The upgraded **اثنا عشری انسائکلوپیڈیا** (Urdu WikiShia edition, 3,894
/// articles, CC BY-SA 4.0) and retirement of the old 574-article Wikipedia DB.
void main() {
  final manifestFile = File('assets/database-manifest.json');
  final packedFile = File('../assets/athna_ashri_encyclopedia.db.gz');
  final retiredPackedFile = File('../assets/athna_ashari_encyclopedia.db.gz');

  test('the encyclopaedia is a normal library book', () {
    final book = BookDefinition.byKey('athna_ashari_encyclopedia');
    expect(book, isNotNull);
    expect(book!.titleUrdu, 'اثنا عشری انسائکلوپیڈیا');
    expect(book.fileName, 'athna_ashri_encyclopedia.db');
    expect(book.source, CorpusSource.encyclopedia);
    expect(book.source.label, 'انسائکلوپیڈیا');
    // It must not leak into the hadith shelf.
    expect(BookDefinition.hadithBooks.map((book) => book.key),
        isNot(contains('athna_ashari_encyclopedia')));
    expect(BookDefinition.newBooks.map((book) => book.key),
        <String>['athna_ashari_encyclopedia']);
    expect(BookDefinition.all.where((book) => book.key == 'athna_ashari_encyclopedia'),
        hasLength(1));
    expect(BookDefinition.bookFor(CorpusSource.encyclopedia)!.key,
        'athna_ashari_encyclopedia');
  });

  test('the retired Wikipedia encyclopedia archive is gone from the repo and manifest', () {
    expect(retiredPackedFile.existsSync(), isFalse,
        reason: 'old athna_ashari_encyclopedia.db.gz must be removed');
    expect(BookDefinition.byKey('shia_wiki'), isNull);
    expect(BookDefinition.newBooks.map((book) => book.key), isNot(contains('shia_wiki')));
    expect(CorpusSource.values.map((source) => source.wire), isNot(contains('wiki')));
    final manifest = manifestFile.readAsStringSync();
    expect(manifest.contains('shia_urdu_wikipedia'), isFalse);
    expect(manifest.contains('athna_ashari_encyclopedia.db'), isFalse);
    expect(manifest.contains('"wiki"'), isFalse);
  });

  test('the manifest publishes the WikiShia reader edition with a real digest', () {
    final catalog = DataCatalog.parse(manifestFile.readAsStringSync());
    final package = catalog.byKey('athna_ashari_encyclopedia');
    expect(package, isNotNull);
    expect(package!.fileName, 'athna_ashri_encyclopedia.db');
    expect(package.titleUrdu, 'اثنا عشری انسائکلوپیڈیا');
    expect(package.source, 'encyclopedia');
    expect(package.sha256, hasLength(64));
    expect(package.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
    // 3,894 Urdu WikiShia articles across ten groups is 89,419,776 bytes.
    expect(package.sizeBytes, greaterThan(80 * 1024 * 1024));
    expect(package.isDownloadable, isTrue);
    expect(catalog.extension, '.gz');
    expect(File('assets/database-manifest.json').readAsStringSync(),
        File('../assets/database-manifest.json').readAsStringSync());
  });

  test('the committed .gz expands to exactly the published WikiShia edition', () {
    expect(packedFile.existsSync(), isTrue,
        reason: 'assets/athna_ashri_encyclopedia.db.gz must be committed');
    final manifest = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
    final entry = (manifest['databases'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((item) => item['key'] == 'athna_ashari_encyclopedia');
    final records = entry['records'] as Map<String, dynamic>;
    expect(records['articles'], 3894);
    expect(records['sections'], 27751);
    expect(records['topics'], 29);
    expect(records['topic_articles'], 2261);
    expect(records['aliases'], 14617);
    expect(records['imams'], 12);
    final bytes = gzip.decode(packedFile.readAsBytesSync());
    expect(bytes.length, entry['size_bytes']);
    expect(utf8.decode(bytes.sublist(0, 15)), 'SQLite format 3');
    expect(sha256.convert(bytes).toString(), entry['sha256']);
  });
}
