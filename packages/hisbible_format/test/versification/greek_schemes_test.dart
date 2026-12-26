import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/testing.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

// Схемы греческого порядка глав живут только в памяти: файл их не знает.
void main() {
  test('only the six SIL schemes have a name in files', () {
    expect(VerseScheme.values.where((s) => s.inFiles), [
      VerseScheme.eng,
      VerseScheme.org,
      VerseScheme.rso,
      VerseScheme.rsc,
      VerseScheme.lxx,
      VerseScheme.vul,
    ]);
    for (final scheme in VerseScheme.values) {
      expect(
        schemeOfValue(scheme.name),
        scheme.inFiles ? scheme : null,
        reason: scheme.name,
      );
    }
  });

  group('module', () {
    late Directory dir;
    late String path;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('hisbible_greek_schemes_');
      path = '${dir.path}/TST.hb';
    });

    tearDown(() => dir.deleteSync(recursive: true));

    void write({
      VerseScheme scheme = VerseScheme.eng,
      Map<int, VerseScheme> chapters = const {},
    }) => writeBibleFixture(
      path,
      books: const [FixtureBook(20, 'Ex')],
      verses: const {(20, 1, 1): 'a', (20, 2, 1): 'b'},
      schemes: {20: scheme},
      chapterSchemes: {20: chapters},
    );

    test('the writer refuses them for a book and for a chapter', () {
      for (final scheme in VerseScheme.values.where(
        (scheme) => !scheme.inFiles,
      )) {
        expect(() => write(scheme: scheme), throwsArgumentError);
        expect(() => write(chapters: {2: scheme}), throwsArgumentError);
      }
    });

    test('a file with such a name reads as with an unknown one', () {
      write(chapters: {2: VerseScheme.rso});
      sqlite3.open(path)
        ..execute("UPDATE books SET scheme = 'greek'")
        ..execute("UPDATE chapter_schemes SET scheme = 'greekalt'")
        ..close();
      final bible = BibleModule.open(path);
      addTearDown(bible.close);
      expect(bible.book(20)!.scheme, VerseScheme.eng);
      expect(bible.book(20)!.chapterSchemes, isEmpty);
    });
  });
}
