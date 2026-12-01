import 'dart:convert';
import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/src/usfm/book_names.dart';
import 'package:test/test.dart';

UsfmSource _file(String name, String text) =>
    (name: name, bytes: utf8.encode(text));

ModuleMeta _meta(String language) => ModuleMeta(
  type: ModuleType.bible,
  abbreviation: 'TST',
  name: 'Test',
  language: language,
  direction: WritingDirection.ltr,
);

// Как RefBooks сводит имя: без регистра и точки, без пробелов — кроме
// имён с римской цифрой.
String _fold(String name) {
  final lower = name.toLowerCase().replaceAll(RegExp(r'\.$'), '');

  return RegExp('^(?:i{1,3}|iv) ').hasMatch(lower)
      ? lower
      : lower.replaceAll(RegExp(r'\s+'), '');
}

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
    String psalmToc = '',
  }) {
    final books = readUsfmBooks([
      _file('a.usfm', '\\id PSA\n$psalmToc\\c 3\n\\cd $text\n\\q1\n\\v 1 a\n'),
      if (extra.isNotEmpty) _file('b.usfm', extra),
    ]);
    final path = '${dir.path}/$language.hb';
    writeUsfmModule(path, _meta(language), books);
    final module = BibleModule.open(path);
    try {
      return module.headings(BookCatalog.numberOfCode('PSA')!, 3).single.text;
    } finally {
      module.close();
    }
  }

  group('tables', () {
    test('english table names every book of the catalog', () {
      final table = bookNamesOf('en')!;
      for (final book in BookCatalog.all) {
        final names = table[book.number];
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
        final owner = <String, int>{};
        for (final MapEntry(key: number, value: names) in bookNamesOf(
          language,
        )!.entries) {
          for (final name in names) {
            final folded = _fold(name);
            expect(
              owner.putIfAbsent(folded, () => number),
              number,
              reason: '$language: $name',
            );
          }
        }
      }
    });

    test('ambiguous russian names stay out', () {
      final all = {
        for (final names in bookNamesOf('ru')!.values)
          for (final name in names) _fold(name),
      };
      for (final name in [
        '1 Цар',
        '2 Цар',
        '1 Царств',
        '2 Царств',
        '1-я Царств',
        '2-я Царств',
        '1 Езд',
        '2 Езд',
        '3 Езд',
        '1 Ездры',
        '2 Ездры',
        '3 Ездры',
      ]) {
        expect(all, isNot(contains(_fold(name))), reason: name);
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
      // Книга модуля Иона названа «Is»: Исаия таблицы это имя не берёт,
      // а другое имя книги модуля таблица не добавляет.
      final text = description(
        'en',
        '(Is 1:1; Isa 1:1)',
        extra: '\\id JON\n\\toc3 Is\n\\c 1\n\\p\n\\v 1 a\n',
      );
      expect(text, contains('<x r="JON.1.1">Is 1:1</x>'));
      expect(text, contains('<x r="ISA.1.1">Isa 1:1</x>'));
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

    test('a language without a table stays as it was', () {
      final text = description('fr', '(2 Sam 15:1-30; Is 40:3)');
      expect(text, '(2 Sam 15:1-30; Is 40:3)');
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
