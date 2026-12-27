import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/testing.dart';
import 'package:test/test.dart';

// Чтение книг [books]: код → строка.
Numbering _reading(Map<String, Object?> books) =>
    Numbering.fromJson(books, 'test');

// Перемены от [from] к [to] строками отчёта.
List<String> _changes(Map<String, Object?> from, Map<String, Object?> to) =>
    describeChanges(numberingChanges(_reading(from), _reading(to)));

const _sameLengths =
    'the same number of verses: the rules changed or another chapter tells '
    'the edition';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('numbering_test');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  // Модуль, где у книги [book] главы [chapters]: глава → последний стих.
  Numbering module(
    Map<int, Map<int, int>> books, {
    Map<int, VerseScheme> schemes = const {},
    Map<int, Map<int, VerseScheme>> chapterSchemes = const {},
    Map<(int, int, int), String> verses = const {},
  }) {
    final path = '${dir.path}/module.hb';
    writeBibleFixture(
      path,
      books: [for (final book in books.keys) FixtureBook(book, '$book')],
      schemes: schemes,
      chapterSchemes: chapterSchemes,
      verses: {
        for (final MapEntry(key: book, value: chapters) in books.entries)
          for (final MapEntry(key: chapter, value: last) in chapters.entries)
            for (var verse = 1; verse <= last; verse++)
              (book, chapter, verse): verses[(book, chapter, verse)] ?? 'стих',
      },
    );

    return Numbering.ofFile(path);
  }

  test('reads a module and writes a line per book', () {
    final reading = module(
      // Даниил без главы 4; Товит, где файл назвал схему главы 1.
      {
        340: {1: 21, 2: 49, 3: 30, 5: 30, 6: 29},
        170: {1: 22, 2: 14, 10: 14},
      },
      schemes: {340: VerseScheme.eng, 170: VerseScheme.vul},
      chapterSchemes: {
        170: {1: VerseScheme.org, 10: VerseScheme.eng},
      },
    );

    expect(reading.toJson(), {
      // Еврейский счёт глав 5 и 6 поставили правила чтения.
      'DAN': 'eng 21 49 30 - 30=org 29=org',
      // Файл назвал `eng`, а правило читает главу иначе.
      'TOB': 'vul 22:org 14 - - - - - - - 14:eng=greekalt',
    });
  });

  test('a chapter that is not in the text keeps its scheme', () {
    final reading = module(
      {
        340: {1: 21, 6: 29},
      },
      schemes: {340: VerseScheme.eng},
    );

    // Без схемы пропавшей главы 5:31 общего счёта не нашёл бы 6:1.
    expect(reading.toJson()['DAN'], 'eng 21 - - - -=org 29=org');
  });

  test('the first verses of the odes tell their numbering', () {
    final reading = module(
      {
        245: {1: 19, 5: 20},
      },
      verses: {for (var verse = 1; verse < 9; verse++) (245, 5, verse): ''},
    );
    final fromOne = module({
      245: {1: 19, 5: 12},
    });

    expect(reading.toJson()['H245'], endsWith(' 19@1 - - - 20@9'));
    expect(fromOne.toJson()['H245'], contains(' 12=lxx@1'));
    for (final odes in [reading, fromOne]) {
      expect(odes.reread().toJson(), odes.toJson());
    }
  });

  test('the place of the Prayer of Manasseh', () {
    final inside = module({
      140: {36: 35},
    });
    final own = module({
      140: {36: 23},
      145: {1: 15},
    });
    final without = module({
      140: {36: 23},
    });

    expect(inside.toJson()['manasseh'], 'chronicles36');
    expect(own.toJson(), isNot(contains('manasseh')));
    expect(inside.reread().toJson(), inside.toJson());
    expect(describeChanges(numberingChanges(inside, own)), [
      'the Prayer of Manasseh moved: 2CH 36:24 → a book of its own',
    ]);
    // Молитвы не было вовсе или она ушла — не перемена.
    expect(numberingChanges(without, inside), isEmpty);
    expect(numberingChanges(inside, without), isEmpty);
  });

  test('a line reads back; a broken one says what and where', () {
    const books = {
      'DAN': 'rso 21 49 100=vul - 30=org -=lxx',
      'TOB': 'lxx 22:org 14:eng=greekalt',
      'H245': 'eng 19@1 12=lxx@1',
      'manasseh': 'chronicles37',
    };
    expect(_reading(books).toJson(), books);

    void refused(Map<String, Object?> json, String why) => expect(
      () => _reading(json),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', why)),
    );
    refused({'DAN': 'eng 21 x'}, 'test, DAN: "x" is not a chapter');
    refused({'DAN': 'abc 21'}, 'test, DAN: "abc" is not a verse scheme');
    refused({'DAN': 'eng 21=abc'}, 'test, DAN: "abc" is not a verse scheme');
    refused({'DAN': 5}, 'test, DAN: not a string');
    refused({'Dan': 'eng 21'}, 'test, Dan: not a book');
    refused({'manasseh': 'x'}, 'test, manasseh: "x" is not a home');
  });

  group('changes', () {
    test('new books and chapters and other lengths are not changes', () {
      expect(
        _changes(
          {'GEN': 'eng 31 25', 'RUT': 'eng 22'},
          {'GEN': 'eng 30 25 24', 'EXO': 'org 22 25'},
        ),
        isEmpty,
      );
    });

    test('schemes of one count are not a change', () {
      // Бытие 1 еврейский счёт считает так же, а 32 — на стих раньше.
      expect(_changes({'GEN': 'eng 31'}, {'GEN': 'org 31'}), isEmpty);
      final genesis = 'eng ${'- ' * 30}55 32';
      expect(_changes({'GEN': genesis}, {'GEN': '$genesis=org'}), [
        'GEN 32: eng → org ($_sameLengths)',
      ]);
    });

    test('the way back from the common count matters too', () {
      // У обеих схем место стихов в общем счёте одно, а обратно из него
      // они ведут на разные стихи.
      final table = Versification.standard;
      final chapter = 'eng ${'- ' * 19}42';
      bool sameCanon(VerseScheme a, VerseScheme b) => [
        for (var verse = 1; verse <= 42; verse++) VerseRef(90, 20, verse),
      ].every((ref) => table.toCanonical(ref, a) == table.toCanonical(ref, b));
      expect(sameCanon(VerseScheme.eng, VerseScheme.rso), isTrue);
      expect(_changes({'1SA': chapter}, {'1SA': '$chapter=rso'}), hasLength(1));
    });

    test('chapters with the same change go together', () {
      final from = 'eng ${List.filled(12, 9).join(' ')}';
      final to = 'org ${List.filled(12, 10).join(' ')}';

      // Псалмы 1, 2 и 10 без надписания считаются одинаково.
      final lengths = [
        for (final chapter in [3, 4, 5, 6, 7, 8, 9, 11, 12]) '$chapter: 9 → 10',
      ].join(', ');
      expect(_changes({'PSA': from}, {'PSA': to}), [
        'PSA 3–9, 11–12: eng → org ($lengths verses)',
      ]);
    });

    test('the chapter with another length is named in a long group', () {
      final from = 'eng ${List.filled(12, 9).join(' ')}';
      final to = 'org ${List.filled(11, 9).join(' ')} 8';

      const lengths = '12: 9 → 8 verses, the same number in the others';
      expect(_changes({'PSA': from}, {'PSA': to}), [
        'PSA 3–9, 11–12: eng → org ($lengths)',
      ]);
    });

    test('the chapter that tells the edition is named with its lengths', () {
      final genesis = 'eng ${'- ' * 30}55 32';
      List<String> lines(Map<String, String> from, Map<String, String> to) =>
          describeNumbering(_reading(from), _reading(to));

      // Счёт Руфи прежний, а стихов в ней другое число.
      expect(
        lines(
          {'GEN': genesis, 'RUT': 'eng 22 23'},
          {'GEN': '$genesis=org', 'RUT': 'eng 22 22'},
        ),
        [
          'GEN 32: eng → org ($_sameLengths)',
          'the same numbering, another number of verses: RUT 2: 23 → 22',
        ],
      );
      // Счёт нигде не сменился: сообщать не о чем.
      expect(lines({'RUT': 'eng 22 23'}, {'RUT': 'eng 22 22'}), isEmpty);
    });
  });

  test('the fingerprint is of both readings', () {
    final a = _reading({'GEN': 'eng 31'});
    final b = _reading({'GEN': 'org 31'});

    expect(numberingFingerprint(a, b), matches(r'^[0-9a-f]{8}$'));
    expect(numberingFingerprint(a, b), numberingFingerprint(a, b));
    expect({
      numberingFingerprint(a, b),
      numberingFingerprint(b, a),
      numberingFingerprint(a, a),
      numberingFingerprint(null, b),
    }, hasLength(4));
  });

  test('the files read back', () {
    final reading = _reading({'GEN': 'eng 31 25'});
    final lock = numberingLockToJson({
      'b': NumberingRecord('2026-01-01.2', reading),
      'a': NumberingRecord('2026-01-02', reading),
    });
    final held = numberingHeldToJson({
      'a': HeldNumbering(fingerprint: '12345678', numbering: reading).allow(),
    });

    expect(lock.indexOf('"a"'), lessThan(lock.indexOf('"b"')));
    expect(lock, contains('      "GEN": "eng 31 25"\n'));
    expect(numberingLockToJson(parseNumberingLock(lock)), lock);
    expect(parseNumberingHeld(held)['a']!.allowed, isTrue);
    expect(numberingHeldToJson(parseNumberingHeld(held)), held);
    expect(() => parseNumberingLock('[]'), throwsFormatException);
    expect(() => parseNumberingLock('{"a": 1}'), throwsFormatException);
    expect(() => parseNumberingHeld('{"a": {}}'), throwsFormatException);
    expect(() => parseNumberingHeld('x'), throwsFormatException);
  });
}
