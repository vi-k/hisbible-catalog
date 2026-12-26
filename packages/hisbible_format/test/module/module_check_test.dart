import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/src/module/module_check.dart';
import 'package:hisbible_format/src/module/schema.dart';
import 'package:hisbible_format/testing.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('hisbible_format_check_');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  String fixture(String name) {
    final path = '${dir.path}/$name';
    writeBibleFixture(
      path,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
    );

    return path;
  }

  ModuleProblem? openProblem(String path) {
    try {
      BibleModule.open(path).close();

      return null;
    } on ModuleOpenException catch (e) {
      return e.problem;
    }
  }

  test('accepts a written bible', () {
    final path = fixture('good.hb');
    expect(checkModuleFile(path), isNull);
    expect(openProblem(path), isNull);
    final meta = readModuleMeta(path);
    expect(meta.type, ModuleType.bible);
    expect(meta.language, 'ru');
  });

  test('a module with intros passes the check', () {
    final path = '${dir.path}/intros.hb';
    writeBibleFixture(
      path,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
      intros: const [(10, IntroKind.paragraph, 'Вступление')],
    );
    expect(checkModuleFile(path), isNull);
    expect(openProblem(path), isNull);

    // Незнакомый вид части вступления при чтении пропускается.
    sqlite3.open(path)
      ..execute("INSERT INTO intros VALUES ('GEN', 1, 'epigraph', 'Э')")
      ..execute("INSERT INTO intros VALUES ('GEN', 2, 'title', 'Т')")
      ..close();
    final module = BibleModule.open(path);
    addTearDown(module.close);
    expect(module.intros(10), const [
      Intro(0, IntroKind.paragraph, 'Вступление'),
      Intro(2, IntroKind.title, 'Т'),
    ]);

    // Таблица `intros` без столбца — негодный файл.
    final broken = '${dir.path}/broken-intros.hb';
    writeBibleFixture(
      broken,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
    );
    sqlite3.open(broken)
      ..execute('CREATE TABLE intros (book TEXT, position INTEGER)')
      ..close();
    expect(checkModuleFile(broken), const MissingColumn('intros', 'kind'));
  });

  test('a module with verse labels passes the check', () {
    final path = '${dir.path}/labels.hb';
    writeBibleFixture(
      path,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
      verseLabels: const [(10, 1, 1, 'а')],
    );
    expect(checkModuleFile(path), isNull);
    expect(openProblem(path), isNull);

    // Таблица `verse_labels` без столбца — негодный файл.
    final broken = '${dir.path}/broken-labels.hb';
    writeBibleFixture(
      broken,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
    );
    sqlite3.open(broken)
      ..execute(
        'CREATE TABLE verse_labels '
        '(book TEXT, chapter INTEGER, verse INTEGER, part TEXT)',
      )
      ..close();
    expect(
      checkModuleFile(broken),
      const MissingColumn('verse_labels', 'label'),
    );
  });

  test('a module with verse numbers passes the check', () {
    final path = '${dir.path}/numbers.hb';
    writeBibleFixture(
      path,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
      verseNumbers: const [(10, 1, 1, '1а')],
    );
    expect(checkModuleFile(path), isNull);
    expect(openProblem(path), isNull);

    // Таблица `verse_numbers` без столбца — негодный файл.
    final broken = '${dir.path}/broken-numbers.hb';
    writeBibleFixture(
      broken,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
    );
    sqlite3.open(broken)
      ..execute(
        'CREATE TABLE verse_numbers '
        '(book TEXT, chapter INTEGER, verse INTEGER, part TEXT)',
      )
      ..close();
    expect(
      checkModuleFile(broken),
      const MissingColumn('verse_numbers', 'number'),
    );
  });

  test('a chapter_schemes table without a column breaks the file', () {
    final broken = '${dir.path}/broken-chapter-schemes.hb';
    writeBibleFixture(
      broken,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {(10, 1, 1): 'В начале'},
    );
    sqlite3.open(broken)
      ..execute('CREATE TABLE chapter_schemes (book TEXT, chapter INTEGER)')
      ..close();
    expect(
      checkModuleFile(broken),
      const MissingColumn('chapter_schemes', 'scheme'),
    );
  });

  test('rejects foreign and newer files', () {
    final text = '${dir.path}/text.hb';
    File(text).writeAsStringSync('not a database at all, just some text\n');
    expect(checkModuleFile(text), const NotSqlite());
    expect(openProblem(text), const NotSqlite());

    final empty = '${dir.path}/empty.hb';
    sqlite3.open(empty).close();
    expect(checkModuleFile(empty), const NotHisbibleModule());

    // Чужой модуль SQLite со своими таблицами, без подписи формата.
    final foreign = '${dir.path}/foreign.hb';
    sqlite3.open(foreign)
      ..execute('CREATE TABLE info (name TEXT, value TEXT)')
      ..execute('CREATE TABLE books (book_number NUMERIC, short_name TEXT)')
      ..execute(
        'CREATE TABLE verses (book_number NUMERIC, chapter NUMERIC, '
        'verse NUMERIC, text TEXT)',
      )
      ..execute("INSERT INTO verses VALUES (10, 1, 1, 'x')")
      ..close();
    expect(checkModuleFile(foreign), const NotHisbibleModule());
    expect(openProblem(foreign), const NotHisbibleModule());
    expect(
      () => readModuleMeta(foreign),
      throwsA(
        isA<ModuleOpenException>().having(
          (e) => e.problem,
          'problem',
          const NotHisbibleModule(),
        ),
      ),
    );

    final newer = fixture('newer.hb');
    sqlite3.open(newer)
      ..execute('PRAGMA user_version = ${formatVersion + 1}')
      ..close();
    expect(checkModuleFile(newer), const NewerFormat(formatVersion + 1));
    expect(openProblem(newer), const NewerFormat(formatVersion + 1));

    final nameless = fixture('nameless.hb');
    sqlite3.open(nameless)
      ..execute("DELETE FROM meta WHERE key = 'name'")
      ..close();
    expect(checkModuleFile(nameless), const MissingMeta('name'));
    expect(openProblem(nameless), const MissingMeta('name'));

    final verseless = '${dir.path}/verseless.hb';
    writeBibleFixture(
      verseless,
      books: const [FixtureBook(10, 'Быт')],
      verses: const {},
    );
    expect(checkModuleFile(verseless), const EmptyModule());
    expect(openProblem(verseless), const EmptyModule());

    final tableless = fixture('tableless.hb');
    sqlite3.open(tableless)
      ..execute('DROP TABLE headings')
      ..close();
    expect(checkModuleFile(tableless), const MissingTable('headings'));
  });

  test('a crafted book code is a problem, not an exception', () {
    final path = fixture('crafted.hb');
    sqlite3.open(path)
      ..execute("UPDATE books SET code = 'H99999999999999999999'")
      ..execute("UPDATE verses SET book = 'H99999999999999999999'")
      ..close();

    expect(checkModuleFile(path), const EmptyModule());
    expect(openProblem(path), const EmptyModule());
  });

  test('opens untrusted files with defensive settings', () {
    final path = fixture('good.hb');
    final db = openModuleReadOnly(path);
    addTearDown(db.close);

    expect(db.select('PRAGMA trusted_schema').single.columnAt(0), 0);
    expect(db.select('PRAGMA query_only').single.columnAt(0), 1);
    expect(readCheckedMeta(db).type, ModuleType.bible);
    expect(checkModuleFile(path), isNull);
  });

  test('only tables and their indexes are allowed in a module', () {
    ModuleProblem? problem(String name, List<String> statements) {
      final path = fixture(name);
      final db = sqlite3.open(path);
      statements.forEach(db.execute);
      db.close();
      final problem = checkModuleFile(path);
      expect(openProblem(path), problem, reason: name);
      expect(
        () => readModuleMeta(path),
        throwsA(
          isA<ModuleOpenException>().having(
            (e) => e.problem,
            'problem',
            problem,
          ),
        ),
        reason: name,
      );

      return problem;
    }

    // Представление `meta` с рекурсивным запросом повесило бы чтение `meta`:
    // файл отвергается до него.
    const view =
        'CREATE VIEW meta AS WITH RECURSIVE n(i) AS '
        '(SELECT 1 UNION ALL SELECT i + 1 FROM n) '
        'SELECT key, value FROM meta_rows, n';
    expect(
      problem('view.hb', ['ALTER TABLE meta RENAME TO meta_rows', view]),
      const UnsupportedSchemaObject('view', 'meta'),
    );
    expect(
      problem('trigger.hb', [
        'CREATE TRIGGER grow AFTER INSERT ON verses BEGIN SELECT 1; END',
      ]),
      const UnsupportedSchemaObject('trigger', 'grow'),
    );
    expect(
      problem('virtual.hb', ['CREATE VIRTUAL TABLE box USING rtree(id, a, b)']),
      const UnsupportedSchemaObject('virtual table', 'box'),
    );

    // Своё лишнее — таблица с индексом — модуль не портит.
    final extra = fixture('extra.hb');
    sqlite3.open(extra)
      ..execute('CREATE TABLE notes (id INTEGER PRIMARY KEY, text TEXT)')
      ..execute('CREATE INDEX notes_text ON notes (text)')
      ..close();
    expect(checkModuleFile(extra), isNull);

    // Без подписи формата это просто чужая база.
    final foreign = '${dir.path}/foreign-view.hb';
    sqlite3.open(foreign)
      ..execute('CREATE TABLE t (x)')
      ..execute('CREATE VIEW v AS SELECT x FROM t')
      ..close();
    expect(checkModuleFile(foreign), const NotHisbibleModule());
  });

  test('chapters above $maxChapterNumber and verses above $maxVerseNumber '
      'are a problem', () {
    String bible(String name, Set<(int, int)> places) {
      final path = '${dir.path}/$name';
      final writer = ModuleWriter.create(path, fixtureMeta)
        ..addBook(
          number: 10,
          shortName: 'Быт',
          longName: 'Бытие',
          scheme: VerseScheme.eng,
        );
      for (final (chapter, verse) in places) {
        writer.addVerse(10, chapter, verse, 'Стих');
      }
      writer.finish();

      return path;
    }

    final edge = bible('edge.hb', {(1, 1), (maxChapterNumber, maxVerseNumber)});
    expect(checkModuleFile(edge), isNull);

    for (final (name, chapter, verse) in [
      ('chapter', maxChapterNumber + 1, 1),
      ('verse', 1, maxVerseNumber + 1),
      ('huge', 1 << 62, 1 << 62),
    ]) {
      final path = bible('$name.hb', {(1, 1), (chapter, verse)});
      expect(
        checkModuleFile(path),
        VerseOutOfRange('GEN', chapter, verse),
        reason: name,
      );
      expect(openProblem(path), VerseOutOfRange('GEN', chapter, verse));
    }
  });

  group('verse_end', () {
    // Пишет Бытие 1 со стихами [verses]: номер → последний из слитых.
    String bible(String name, Map<int, int?> verses) {
      final path = '${dir.path}/$name';
      final writer = ModuleWriter.create(path, fixtureMeta)
        ..addBook(
          number: 10,
          shortName: 'Быт',
          longName: 'Бытие',
          scheme: VerseScheme.eng,
        );
      for (final MapEntry(key: verse, value: end) in verses.entries) {
        writer.addVerse(10, 1, verse, 'Стих $verse', verseEnd: end);
      }
      writer.finish();

      return path;
    }

    test('more than $maxVerseEndSpan above its verse is a problem', () {
      for (final end in [3 + maxVerseEndSpan + 1, 1 << 31, 1 << 62]) {
        final path = bible('far-$end.hb', {1: null, 2: null, 3: end});

        expect(
          checkModuleFile(path),
          const VerseOutOfRange('GEN', 1, 3),
          reason: '$end',
        );
        expect(openProblem(path), const VerseOutOfRange('GEN', 1, 3));
      }
    });

    test('up to $maxVerseEndSpan above the last verse is read', () {
      final path = bible('near.hb', {1: null, 2: 2 + maxVerseEndSpan});
      expect(checkModuleFile(path), isNull);

      final module = BibleModule.open(path);
      addTearDown(module.close);
      expect(module.chapter(10, 1), const [
        Verse(1, 'Стих 1'),
        Verse(2, 'Стих 2', verseEnd: 2 + maxVerseEndSpan),
      ]);
      expect(module.lastVerses(), {
        10: {1: 2 + maxVerseEndSpan},
      });
    });

    // Файл версии 1 с Бытием 1: номер стиха → последний из слитых.
    String bibleV1(String name, Map<int, int?> verses) {
      final path = '${dir.path}/$name';
      final db = sqlite3.open(path)
        ..execute('PRAGMA application_id = $formatApplicationId')
        ..execute('PRAGMA user_version = 1');
      for (final table in tablesOf(ModuleType.bible, version: 1)) {
        db.execute(table.create);
      }
      final insertMeta = db.prepare('INSERT INTO meta VALUES (?, ?)');
      for (final MapEntry(:key, :value) in fixtureMeta.toValues().entries) {
        insertMeta.execute([key, value]);
      }
      insertMeta.close();
      db.execute(
        "INSERT INTO books VALUES (1, 'GEN', 'Быт', 'Бытие', NULL, 'eng', "
        'NULL)',
      );
      for (final MapEntry(key: verse, value: end) in verses.entries) {
        db.execute('INSERT INTO verses VALUES (?, ?, ?, ?, ?)', [
          'GEN',
          1,
          verse,
          end,
          'Стих $verse',
        ]);
      }
      db.close();

      return path;
    }

    test('in version 1 reaching the next verse reads as one verse', () {
      final path = bibleV1('overlap.hb', {
        1: 3, // заходит на стих 2
        2: 4, // кончается до стиха 5
        5: 2, // меньше своего стиха
        6: 6, // равен своему стиху
        7: 9, // последний в главе
      });
      expect(checkModuleFile(path), isNull);

      final module = BibleModule.open(path);
      addTearDown(module.close);
      expect(module.chapter(10, 1), const [
        Verse(1, 'Стих 1'),
        Verse(2, 'Стих 2', verseEnd: 4),
        Verse(5, 'Стих 5'),
        Verse(6, 'Стих 6'),
        Verse(7, 'Стих 7', verseEnd: 9),
      ]);
      expect(module.lastVerses(), {
        10: {1: 9},
      });
    });

    test('in version 1 an overlapping end does not count as the last', () {
      final path = bibleV1('overlap-last.hb', {1: 150, 2: null});
      expect(checkModuleFile(path), isNull);

      final module = BibleModule.open(path);
      addTearDown(module.close);
      expect(module.chapter(10, 1), const [
        Verse(1, 'Стих 1'),
        Verse(2, 'Стих 2'),
      ]);
      expect(module.lastVerses(), {
        10: {1: 2},
      });
    });

    test('a verse_end that is not an integer is skipped', () {
      final path = bible('text.hb', {1: null, 2: null});
      sqlite3.open(path)
        ..execute("UPDATE verses SET verse_end = 'x' WHERE verse = 1")
        ..execute('UPDATE verses SET verse_end = 1e300 WHERE verse = 2')
        ..close();
      expect(checkModuleFile(path), isNull);

      final module = BibleModule.open(path);
      addTearDown(module.close);
      expect(module.chapter(10, 1), const [
        Verse(1, 'Стих 1'),
        Verse(2, 'Стих 2'),
      ]);
      expect(module.lastVerses(), {
        10: {1: 2},
      });
    });
  });

  group('pieces', () {
    // Пишет Бытие 1 кусками [pieces] в их порядке: (стих, часть, конец,
    // часть конца).
    String bible(String name, List<(int, String, int?, String)> pieces) {
      final path = '${dir.path}/$name';
      final writer = ModuleWriter.create(path, fixtureMeta)
        ..addBook(
          number: 10,
          shortName: 'Быт',
          longName: 'Бытие',
          scheme: VerseScheme.eng,
        );
      for (final (verse, part, end, partEnd) in pieces) {
        writer.addVerse(
          10,
          1,
          verse,
          'Стих $verse$part',
          part: part,
          verseEnd: end,
          partEnd: partEnd,
        );
      }
      writer.finish();

      return path;
    }

    void expectBad(String name, List<(int, String, int?, String)> pieces) {
      final path = bible('$name.hb', pieces);
      expect(checkModuleFile(path), isA<BadPiece>(), reason: name);
      expect(openProblem(path), isA<BadPiece>(), reason: name);
    }

    test('Zechariah 4 order is a module', () {
      final path = bible('zech.hb', [
        (1, '', 5, ''),
        (6, 'a', null, ''),
        (10, 'b', 14, ''),
        (6, 'b', 10, 'a'),
      ]);
      expect(checkModuleFile(path), isNull);
      expect(openProblem(path), isNull);
    });

    test('a whole verse and its lettered addition is a module', () {
      final path = bible('addition.hb', [
        (6, '', null, ''),
        (6, 'a', null, ''),
        (7, '', 9, ''),
        (9, 'a', null, ''),
      ]);
      expect(checkModuleFile(path), isNull);
    });

    test('a range may end before a lettered piece of its last verse', () {
      final path = bible('before-letter.hb', [
        (1, '', 6, ''),
        (6, 'b', 10, 'a'),
      ]);
      expect(checkModuleFile(path), isNull);
    });

    test('overlapping pieces are not a module', () {
      expectBad('whole', [(1, '', 7, ''), (6, '', null, '')]);
      expectBad('same-end', [(1, '', 6, 'b'), (6, 'b', null, '')]);
      expectBad('inside', [(1, '', 5, ''), (3, '', null, '')]);
      expectBad('shared-start-letter', [(6, 'a', 8, ''), (7, '', null, '')]);
    });

    test('BadPiece names the piece that spoils the chapter', () {
      final path = bible('named.hb', [
        (1, '', null, ''),
        (2, '', 7, ''),
        (6, '', null, ''),
      ]);
      expect(checkModuleFile(path), const BadPiece('GEN', 1, 2));
    });

    test('a part that is not one letter is not a module', () {
      expectBad('long', [(1, 'ab', null, '')]);
      expectBad('digit', [(1, '1', null, '')]);
      expectBad('upper', [(1, 'A', null, '')]);
      expectBad('long-end', [(1, '', 3, 'ab')]);
      expectBad('upper-end', [(1, '', 3, 'B')]);
      final cyrillic = bible('cyrillic.hb', [(1, 'а', 3, 'б')]);
      expect(checkModuleFile(cyrillic), isNull);
    });

    test('a part_end without verse_end is not a module', () {
      expectBad('lonely-end', [(1, 'a', null, 'b')]);
    });

    test('an end that is not after the start is not a module', () {
      expectBad('below', [(5, '', 3, '')]);
      expectBad('equal', [(5, '', 5, '')]);
      expectBad('equal-letters', [(5, 'b', 5, 'a')]);
      expectBad('same-letter', [(5, 'b', 5, 'b')]);
      expectBad('letters-in-one-verse', [(5, 'a', 5, 'b')]);
    });
  });

  test('meta keys follow the format', () {
    const meta = ModuleMeta(
      type: ModuleType.crossReferences,
      abbreviation: 'OB',
      name: 'Open Bible',
      language: 'en',
      direction: WritingDirection.rtl,
      numbering: 'eng',
      extra: {'future_key': 'v'},
    );
    expect(meta.toValues(), {
      'type': 'crossreferences',
      'abbreviation': 'OB',
      'name': 'Open Bible',
      'language': 'en',
      'direction': 'rtl',
      'license': 'unknown',
      'numbering': 'eng',
      'future_key': 'v',
    });
    expect(ModuleMeta.fromValues(meta.toValues()), meta);
    expect(meta.copyWith(abbreviation: 'OB2').abbreviation, 'OB2');
    expect(meta.copyWith(abbreviation: 'OB2').name, 'Open Bible');
    expect(
      () => ModuleMeta.fromValues(Map.of(meta.toValues())..remove('direction')),
      throwsA(
        isA<ModuleOpenException>().having(
          (e) => e.problem,
          'problem',
          const MissingMeta('direction'),
        ),
      ),
    );
  });

  test('blank optional meta values are absent', () {
    const meta = ModuleMeta(
      type: ModuleType.bible,
      abbreviation: 'A',
      name: 'N',
      language: 'en',
      direction: WritingDirection.ltr,
      script: '',
      copyright: '  ',
      description: 'Text',
    );
    expect(meta.toValues(), {
      'type': 'bible',
      'abbreviation': 'A',
      'name': 'N',
      'language': 'en',
      'direction': 'ltr',
      'license': 'unknown',
      'description': 'Text',
    });
    final read = ModuleMeta.fromValues({
      ...meta.toValues(),
      'script': '',
      'source': ' ',
      'numbering': '',
    });
    expect(read.script, isNull);
    expect(read.source, isNull);
    expect(read.numbering, isNull);
    expect(read.description, 'Text');
    expect(read, meta);
  });
}
