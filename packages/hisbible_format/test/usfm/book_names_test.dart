import 'dart:convert';
import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/src/usfm/book_names.dart';
import 'package:test/test.dart';

// Енох: у каждого издания свой счёт глав, ссылка по названию повела бы
// не туда.
const _enoch = 810;

UsfmSource _file(String name, String text) =>
    (name: name, bytes: utf8.encode(text));

ModuleMeta _meta(String language) => ModuleMeta(
  type: ModuleType.bible,
  abbreviation: 'TST',
  name: 'Test',
  language: language,
  direction: WritingDirection.ltr,
);

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('book_names_test');
  });

  tearDown(() {
    dir.deleteSync(recursive: true);
  });

  // Описание главы 3 псалма после записи модуля языка [language].
  String description(
    String language,
    String text, {
    String extra = '',
    String code = 'PSA',
  }) {
    final books = readUsfmBooks([
      _file('a.usfm', '\\id $code\n\\c 3\n\\cd $text\n\\q1\n\\v 1 a\n'),
      if (extra.isNotEmpty) _file('b.usfm', extra),
    ]);
    final path = '${dir.path}/$language.hb';
    writeUsfmModule(path, _meta(language), books);
    final module = BibleModule.open(path);
    try {
      return module.headings(BookCatalog.numberOfCode(code)!, 3).single.text;
    } finally {
      module.close();
    }
  }

  group('tables', () {
    test('english table names every book of the catalog', () {
      final table = bookNamesOf('en')!;
      for (final book in BookCatalog.all) {
        final names = table[book.number];
        if (book.number == _enoch) {
          expect(names, isNull);
          continue;
        }
        expect(names, isNotNull, reason: book.enLong);
        expect(names, contains(book.enShort));
        expect(names, contains(book.enLong));
      }
    });

    test('russian table keeps the catalog names except the ambiguous', () {
      final table = bookNamesOf('ru')!;
      // 1–2 Samuel и книги Ездры: у них свои имена в справочнике
      // двусмысленны (1 Esdras и 2 Esdras названий не имеют вовсе).
      const ambiguous = {90, 100, 150, 165, 468};
      for (final book in BookCatalog.all) {
        final names = table[book.number];
        if (book.number == 90 || book.number == 100) {
          // Полное «1-я Царств» — счёт Септуагинты, сокращение «1 Цар» нет.
          expect(names, contains(book.ruLong));
          expect(names, isNot(contains(book.ruShort)));
          continue;
        }
        if (book.number == _enoch) {
          expect(names, isNull);
          continue;
        }
        if (ambiguous.contains(book.number)) {
          expect(names?.contains(book.ruShort) ?? false, isFalse);
          continue;
        }
        expect(names, isNotNull, reason: book.enLong);
        expect(names, contains(book.ruShort));
        expect(names, contains(book.ruLong));
      }
      expect(table[90], containsAll(['1 Сам', '1-я Самуила']));
      expect(table[150], containsAll(['Ездра', 'Езд']));
    });

    test('no name belongs to two books', () {
      for (final language in ['en', 'ru']) {
        final flat = <String, int>{};
        for (final MapEntry(key: number, value: names) in bookNamesOf(
          language,
        )!.entries) {
          for (final name in names) {
            expect(flat.containsKey(name), isFalse, reason: '$language: $name');
            flat[name] = number;
          }
        }
        // RefBooks сводит регистр, точку и пробелы: имя двух книг в нём
        // осталось бы за первой.
        final books = RefBooks({}, fallback: flat);
        for (final MapEntry(key: name, value: number) in flat.entries) {
          expect(books.book(name), number, reason: '$language: $name');
        }
      }
    });

    test('ambiguous russian names stay out', () {
      final all = {for (final names in bookNamesOf('ru')!.values) ...names};
      for (final name in [
        '1 Цар',
        '2 Цар',
        '1 Езд',
        '2 Езд',
        '3 Езд',
        '1 Ездры',
        '2 Ездры',
        '3 Ездры',
      ]) {
        expect(all, isNot(contains(name)), reason: name);
      }
    });

    test('a language without a table has none', () {
      expect(bookNamesOf('fr'), isNull);
      expect(bookNamesOf('en-GB'), isNotNull);
    });
  });

  group('RefBooks with names of other books', () {
    test('a name of the module wins over the table', () {
      final books = RefBooks({'Ex': 10}, fallback: {'Ex': 20, 'Exod': 20});
      expect(books.book('Ex'), 10);
      expect(books.book('Exod'), 20);
    });

    test('a name without a space is found with it, and the reverse', () {
      final books = RefBooks({}, fallback: {'2Sam': 100, '1 Kgs': 110});
      expect(books.book('2 Sam'), 100);
      expect(books.book('2Sam'), 100);
      expect(books.book('1Kgs'), 110);
      expect(books.book('1 Kgs'), 110);
      expect(books.matchAt('(2 Sam 15:1)', 1), (book: 100, end: 6));
    });
  });

  group('places in books that the module lacks', () {
    test('english names become links, the scheme is checked', () {
      final text = description(
        'en',
        '(2 Sam 15:1-30; 1 King 3:1; Is 40:3; 2 Sam 99:1; II Kings 2:1)',
      );
      expect(text, contains('<x r="2SA.15.1-2SA.15.30">2 Sam 15:1-30</x>'));
      expect(text, contains('<x r="1KI.3.1">1 King 3:1</x>'));
      expect(text, contains('<x r="ISA.40.3">Is 40:3</x>'));
      expect(text, contains('<x r="2KI.2.1">II Kings 2:1</x>'));
      // Главы 99 у 2 Царств в схеме нет.
      expect(text, contains('; 2 Sam 99:1;'));
      expect(text, isNot(contains('r="2SA.99')));
    });

    test('a name of the module wins over the table', () {
      // У книги Бытие модуля — своё имя «Ex»; Исход таблицы его не берёт.
      final text = description(
        'en',
        '(Ex 1:1; Exod 1:1)',
        extra: '\\id GEN\n\\toc3 Ex\n\\c 1\n\\p\n\\v 1 a\n',
      );
      expect(text, contains('<x r="GEN.1.1">Ex 1:1</x>'));
      expect(text, contains('<x r="EXO.1.1">Exod 1:1</x>'));
    });

    test('a book of the module gets no names from the table', () {
      // У Ионы в модуле свои имена; «Jnh» — имя Ионы в таблице, его у
      // книги модуля нет, и таблица ему его не добавляет.
      final text = description(
        'en',
        '(Jh 1:1; Jnh 1:1)',
        extra:
            '\\id JON\n\\h Prophet\n\\toc2 Jonas\n\\toc3 Jh\n'
            '\\c 1\n\\p\n\\v 1 a\n',
      );
      expect(text, contains('<x r="JON.1.1">Jh 1:1</x>'));
      expect(text, contains('; Jnh 1:1)'));
    });

    test('a language subtag is cut: en-GB uses the english table', () {
      expect(
        description('en-GB', '(Isa 40:3)'),
        contains('<x r="ISA.40.3">Isa 40:3</x>'),
      );
    });

    test('russian: ambiguous names stay text, the others are links', () {
      final text = description(
        'ru',
        '(1 Цар 1:1; 3 Цар 2:1; 1 Сам 1:1; 1 Царей 3:1)',
      );
      expect(text, contains('(1 Цар 1:1; '));
      expect(text, contains('<x r="1KI.2.1">3 Цар 2:1</x>'));
      expect(text, contains('<x r="1SA.1.1">1 Сам 1:1</x>'));
      expect(text, contains('<x r="1KI.3.1">1 Царей 3:1</x>'));
      expect(text, isNot(contains('r="1SA.1.1">1 Цар ')));
    });

    test('russian places in a missing book go by the synodal numbering', () {
      const psalms = 230;
      final v = Versification.standard;
      VerseRef canon(int chapter, int verse) =>
          v.toCanonical(VerseRef(psalms, chapter, verse), VerseScheme.rso);
      String ref(VerseRef r) => 'PSA.${r.chapter}.${r.verse}';
      // Синодальный Пс 22:1 — «Господь пастырь мой», 23:1 по eng.
      expect(ref(canon(22, 1)), 'PSA.23.1');
      expect(ref(canon(109, 1)), 'PSA.110.1');
      final text = description('ru', '(Пс 22:1; Пс 109:1)', code: 'GEN');
      expect(text, contains('<x r="PSA.23.1">Пс 22:1</x>'));
      expect(text, contains('<x r="PSA.110.1">Пс 109:1</x>'));
    });

    test('a place absent from the numbering of the language is text', () {
      const psalms = 230;
      final v = Versification.standard;
      final rso = v.lastVerses(VerseScheme.rso, psalms);
      final eng = v.lastVerses(VerseScheme.eng, psalms);
      // Глава, где по eng стихов больше, чем по Синодальному: лишний
      // стих по нумерации языка не место, хотя по eng он есть.
      final fewer = rso.keys.firstWhere((c) => eng[c]! > rso[c]!);
      // И где больше по Синодальному: последний стих — ссылка.
      final more = rso.keys.firstWhere((c) => rso[c]! > (eng[c] ?? 0));
      final back = v.fromCanonical(
        v.toCanonical(VerseRef(psalms, more, rso[more]!), VerseScheme.rso),
        VerseScheme.eng,
      );
      final text = description(
        'ru',
        '(Пс $fewer:${rso[fewer]! + 1}; Пс $more:${rso[more]})',
        code: 'GEN',
      );
      expect(text, startsWith('(Пс $fewer:${rso[fewer]! + 1}; '));
      expect(
        text,
        contains('<x r="PSA.${back.chapter}.${back.verse}">Пс $more:'),
      );
    });

    test('english places in a missing book are not translated', () {
      final text = description('en', '(Ps 23:1; Ps 110:1)', code: 'GEN');
      expect(text, contains('<x r="PSA.23.1">Ps 23:1</x>'));
      expect(text, contains('<x r="PSA.110.1">Ps 110:1</x>'));
    });

    test('a language without a table stays as it was', () {
      final text = description('fr', '(2 Sam 15:1-30; Is 40:3)');
      expect(text, '(2 Sam 15:1-30; Is 40:3)');
    });

    test('Judges of Vaticanus are found by name, Enoch is not', () {
      expect(
        description('ru', '(Суд В 4:1; Енох 10:4; 1 Енох 10:4)'),
        '(<x r="H71.4.1">Суд В 4:1</x>; Енох 10:4; 1 Енох 10:4)',
      );
      expect(
        description('en', '(Judg B 4:1; 1 Enoch 10:4; 1En 10:4)'),
        '(<x r="H71.4.1">Judg B 4:1</x>; 1 Enoch 10:4; 1En 10:4)',
      );
    });

    test('short names without a place stay text', () {
      for (final line in [
        '(Is it so? John said 3 times)',
        '(Am I right, Job 3 days)',
        '(Mark my words)',
        '(John said: see Is it)',
      ]) {
        expect(description('en', line), line);
      }
    });

    test('in a footnote of the preface too', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id GLO\n\\h Glossary\n\\p See \\xt Is 40:3\\xt*; '
              '\\xt Is it\\xt*; \\xt John said\\xt*.\n',
        ),
        _file('b.usfm', '\\id MRK\n\\h Mark\n\\c 1\n\\p\n\\v 1 One.\n'),
      ]);
      final path = '${dir.path}/preface.hb';
      final stats = XtStats();
      writeUsfmModule(path, _meta('en'), books, prefaceXt: stats);

      expect((stats.linked, stats.unresolved), (1, 2));
    });
  });
}
