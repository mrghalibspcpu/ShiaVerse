import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiaverse/widgets/reader_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Arabic visibility is stored separately per book', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{'reader_script': 'urdu'});
    final first = await ReaderPreferences.load(bookKey: 'hakam');
    final second = await ReaderPreferences.load(bookKey: 'kafi');
    // An older global setting must not turn every book Urdu-only on upgrade.
    expect(first.script, 'both');
    expect(second.script, 'both');
    final hidden = first.toggleArabic();
    await hidden.saveScript(hidden.script);
    expect((await ReaderPreferences.load(bookKey: 'hakam')).script, 'urdu');
    expect((await ReaderPreferences.load(bookKey: 'kafi')).script, 'both');
    expect((await ReaderPreferences.load()).script, 'urdu');
    await second.copyWith(script: 'arabic').saveScript('arabic');
    expect((await ReaderPreferences.load(bookKey: 'hakam')).script, 'urdu');
    expect((await ReaderPreferences.load(bookKey: 'kafi')).script, 'arabic');
  });
}
