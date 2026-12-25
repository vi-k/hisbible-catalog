import 'dart:io';

import 'package:archive/archive.dart';
import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'author_fixture.dart';

void main() {
  late Directory root;
  final now = DateTime.utc(2026, 12, 24);

  setUp(() {
    root = Directory.systemTemp.createTempSync('author_build_test');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  String out() => p.join(root.path, 'out', 'module.hb');

  AuthorSource source([Map<String, Object?>? json]) =>
      readAuthorSource(writeAuthor(root, json ?? authorJson()));

  AuthorOutcome build(List<int> zip, {Map<String, Object?>? json}) =>
      buildAuthor(
        source(json),
        AuthorArchive.read(zip),
        out(),
        version: '2026-12-24',
        now: now,
      );

  Matcher refuses(Object? reason) => throwsA(
    isA<FormatException>().having((e) => e.message, 'message', reason),
  );

  void expectNoFiles() {
    expect(File(out()).existsSync(), isFalse);
    expect(File('${out()}.part').existsSync(), isFalse);
  }

  test('builds a bible with everything of the archive', () {
    final outcome = build(authorZip());

    expect(outcome.verses, 4);
    expect(outcome.parts, 2);
    expect(outcome.headings, 3);
    expect(outcome.footnotes, 2);
    expect(outcome.strong, 13);
    expect(outcome.books, (ot: 1, nt: 0, dc: 1));
    expect(outcome.letters, {'GEN': 62, 'H341': 10});

    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    final meta = bible.meta;
    expect(meta.abbreviation, 'Автор LXX');
    expect(meta.name, 'Перевод с греческого');
    expect(meta.citation, 'пер. А. А. Автора');
    expect(meta.description, 'Описание перевода');
    expect(meta.license, 'CC-BY-NC-4.0');
    expect(meta.copyright, '(c) Автор');
    expect(meta.source, 'author:$authorId');
    expect(meta.sourceUrl, 'https://example.org/author/');
    expect(meta.version, '2026-12-24');
    expect(meta.created, '2026-12-24');
    expect(meta.catalogId, authorId);
    expect(meta.chapterWord, 'Глава');
    expect(meta.chapterWordPsalms, 'Псалом');

    // Порядок книг — `sorting_order`, а не порядок строк.
    expect([for (final book in bible.books) book.code], ['GEN', 'H341']);
    expect(bible.book(10)!.shortName, 'Быт');
    expect(bible.book(10)!.longName, 'Бытие');
    expect(bible.book(10)!.scheme, VerseScheme.rsc);
    expect(
      [for (final verse in bible.chapter(10, 1)) (verse.label, verse.text)],
      [
        (
          '1',
          '<w s="G746">Сперва</w> <w s="G4160">зажгли</w> '
              '<w s="G5457">све́т</w><f id="1" c="1"/>.',
        ),
        ('2', '<w s="G3624">Дом</w> <w s="G2476">стоит</w>.'),
        ('2a', '<w s="G2779">Сад</w> цветёт<f id="2" c="1"/>,'),
        ('2c', 'а <w s="G4215">река</w> <w s="G4482">течёт</w>.'),
      ],
    );
    expect(bible.headings(10, 1), const [
      Heading(1, 0, HeadingKind.section, 1, 'Начало'),
      Heading(2, 0, HeadingKind.section, 1, 'О саде', part: 'a'),
    ]);
    expect(bible.footnotes(10, 1), const [
      Footnote(1, 10, 1, 1, FootnoteKind.note, '1', '«свет» — или: «огонь»'),
      Footnote(2, 10, 1, 2, FootnoteKind.note, '1', '«цветёт» — или: «растёт»'),
    ]);
  });

  test('chapter schemes reach the module', () {
    final json = authorJson();
    ((json['books']! as Map)['GEN'] as Map)['chapters'] = {'2': 'org'};
    build(authorZip(), json: json);

    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.book(10)!.chapterSchemes, {2: VerseScheme.org});
  });

  test('footnotes with the same mark in one verse keep their order', () {
    build(
      authorZip(
        verses: [
          ...defaultVerses.where((v) => v.$1 != 341),
          (341, 1, 1, 'Царь<f>[1]</f>. (1a) Пришёл<f>[1]</f>.'),
        ],
        notes: const [
          ...defaultNotes,
          (341, 1, 1, '[1]', 'первая'),
          (341, 1, 1, '[1]', 'вторая'),
        ],
      ),
    );

    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    final notes = {for (final n in bible.footnotes(341, 1)) n.id: n.text};
    final ids = [
      for (final verse in bible.chapter(341, 1))
        parseMarkup(verse.text).whereType<FootnoteRef>().single.id,
    ];
    expect([for (final id in ids) notes[id]], ['первая', 'вторая']);
  });

  List<AuthorVerse> verses(AuthorPlace place, String text) => [
    for (final (book, chapter, verse, old) in defaultVerses)
      (book, chapter, verse, (book, chapter, verse) == place ? text : old),
  ];

  test('line breaks around a verse, a footnote and a heading go away', () {
    build(
      authorZip(
        verses: verses((10, 2, 1), '${defaultVerses[3].$4}\r'),
        notes: [defaultNotes.first, (10, 1, 2, '[1]', '\n«а» — или: «б»\r\n')],
        stories: const [(10, 1, 1, 'Начало\r'), (341, 1, 1, 'Царь')],
      ),
    );

    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(
      plainText(parseMarkup(bible.chapter(10, 2).single.text)),
      'Это — конец, глава вторая.',
    );
    expect(bible.footnotes(10, 1).last.text, '«а» — или: «б»');
    expect(bible.headings(10, 1).first.text, 'Начало');
  });

  test('a next line before a verse does not move its marks', () {
    final outcome = build(
      authorZip(verses: verses((10, 1, 1), '\u0085${defaultVerses.first.$4}')),
    );

    expect(outcome.strong, 13);
  });

  test('line breaks around a heading inside a verse go away', () {
    final text = defaultVerses[1].$4;
    build(
      authorZip(
        verses: verses((
          10,
          1,
          2,
        ), text.replaceFirst('<h>О саде</h>', '<h>\nО саде\r</h>')),
      ),
    );

    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.headings(10, 1).last.text, 'О саде');
  });

  final archives = <String, (List<int> Function(), String)>{
    'an archive that is not a zip': (() => [1, 2, 3], 'archive'),
    'an archive without footnotes': (
      () => authorZip(without: {'LXX.commentaries.SQLite3'}),
      'LXX.SQLite3',
    ),
    'an archive with one more file': (
      () => authorZip(
        extra: {
          'readme.txt': [1],
        },
      ),
      'readme.txt',
    ),
    'an archive with the same file twice': (
      () => joinZips([
        authorZip(),
        authorZip(without: {'LXX.commentaries.SQLite3'}),
      ]),
      'LXX.SQLite3, LXX.SQLite3',
    ),
    'an archive with a wrong checksum': (
      () => withWrongChecksum(authorZip()),
      'LXX.SQLite3 is damaged',
    ),
    'a file that is not a database': (
      () => authorZip(
        without: {'LXX.SQLite3'},
        extra: {'LXX.SQLite3': List.filled(5000, 65)},
      ),
      'does not read',
    ),
    'a missing table': (
      () => authorZip(textSql: ['DROP TABLE stories']),
      'no table stories',
    ),
    'a view for a table': (
      () => authorZip(
        textSql: [
          'ALTER TABLE verses RENAME TO real_verses',
          'CREATE VIEW verses AS SELECT * FROM real_verses',
        ],
      ),
      'no table verses',
    ),
    'a verse twice': (
      () => authorZip(verses: [...defaultVerses, defaultVerses.first]),
      'GEN 1:1 is there twice',
    ),
    'a number that is not an integer': (
      () => authorZip(textSql: ['UPDATE verses SET verse = 1.5']),
      'verse is not a number',
    ),
    'a text that is NULL': (
      () => authorZip(textSql: ['UPDATE verses SET text = NULL']),
      'text is not text',
    ),
    'a footnote to several verses': (
      () =>
          authorZip(notesSql: ['UPDATE commentaries SET verse_number_to = 3']),
      'a footnote to several verses',
    ),
    'another prefix of Strong numbers': (
      () => authorZip(info: {...defaultInfo, 'strong_numbers_prefix': 'H'}),
      'strong_numbers_prefix',
    ),
    'a history without dates': (
      () => authorZip(info: {...defaultInfo, 'history_of_changes': 'нет'}),
      'history_of_changes',
    ),
  };
  for (final MapEntry(key: name, value: (zip, reason)) in archives.entries) {
    test('refuses to read $name', () {
      expect(() => AuthorArchive.read(zip()), refuses(contains(reason)));
    });
  }

  // Отпечаток архива держит защиту от прежних версий: тест, который берёт
  // «тот же» архив дважды, не должен зависеть от часов.
  test('the archive of the tests is the same whenever it is made', () {
    final files = ZipDecoder().decodeBytes(authorZip());

    expect(
      {for (final file in files) file.lastModDateTime},
      {DateTime.utc(2026, 12, 23)},
    );
  });

  test('reads the hash of the archive and the last date of its history', () {
    final archive = AuthorArchive.read(authorZip());

    expect(archive.sha256, hasLength(64));
    expect(archive.revised, '2026-12-23');
  });

  final contents = <String, (List<int> Function(), String)>{
    'a book out of the settings': (
      () => authorZip(
        verses: [...defaultVerses, (20, 1, 1, 'Имена.')],
        books: [...defaultBooks, (20, 'Исх', 'Исход', 20)],
      ),
      'EXO: the book is not in the settings',
    ),
    'verses of a book that is not listed': (
      () => authorZip(verses: [...defaultVerses, (20, 1, 1, 'Имена.')]),
      'EXO: verses of an unlisted book',
    ),
    'a missing book': (
      () => authorZip(
        verses: [
          for (final verse in defaultVerses)
            if (verse.$1 != 341) verse,
        ],
        stories: const [(10, 1, 1, 'Начало')],
      ),
      'H341: the book is missing',
    ),
    'a book without a name': (
      () => authorZip(
        books: const [(10, 'Быт', ' ', 10), (341, 'ДанLXX', 'Даниила', 341)],
      ),
      'GEN: the book has no name',
    ),
    'a verse 0': (
      () => authorZip(verses: [...defaultVerses, (10, 2, 0, 'Надписание.')]),
      'GEN 2:0: no such place',
    ),
    'unknown markup': (
      () => authorZip(verses: verses((10, 2, 1), 'Это <i>конец</i>')),
      'GEN 2:1: unknown markup',
    ),
    'a footnote that is not in the list': (
      () => authorZip(notes: [defaultNotes.first]),
      'GEN 1:2: footnote [1] in the text, none in the list',
    ),
    'a footnote with another mark': (
      () => authorZip(notes: [defaultNotes.first, (10, 1, 2, '[2]', 'другая')]),
      'GEN 1:2: footnote [1] in the text, [2] in the list',
    ),
    'a footnote that is not in the text': (
      () => authorZip(notes: [...defaultNotes, (10, 1, 2, '[2]', 'лишняя')]),
      'GEN 1:2: 2 footnotes in the list, 1 in the text',
    ),
    'a footnote to an empty verse': (
      () => authorZip(notes: [...defaultNotes, (10, 1, 3, '[1]', 'лишняя')]),
      'GEN 1:3: a footnote to no text',
    ),
    'an empty footnote': (
      () => authorZip(notes: [defaultNotes.first, (10, 1, 2, '[1]', ' ')]),
      'GEN 1:2: footnote [1]: no text',
    ),
    'markup in a footnote': (
      () => authorZip(
        notes: [defaultNotes.first, (10, 1, 2, '[1]', '<b>или</b>')],
      ),
      'GEN 1:2: footnote [1]: unknown markup',
    ),
    'a line break inside a footnote': (
      () =>
          authorZip(notes: [defaultNotes.first, (10, 1, 2, '[1]', 'или\rили')]),
      'GEN 1:2: footnote [1]: unknown markup',
    ),
    'an empty heading': (
      () => authorZip(stories: const [(10, 1, 1, '')]),
      'GEN 1:1: heading: no text',
    ),
    'a line break inside a heading': (
      () => authorZip(stories: const [(10, 1, 1, 'На\rчало')]),
      'GEN 1:1: heading: unknown markup',
    ),
    'a line break inside a heading of a part': (
      () => authorZip(
        verses: verses((10, 1, 2), 'Дом. <h>О\rсаде</h>(2a) Сад<f>[1]</f>.'),
      ),
      'GEN 1:2a: heading: unknown markup',
    ),
    'a line separator inside a heading of a part': (
      () => authorZip(
        verses: verses((
          10,
          1,
          2,
        ), 'Дом. <h>О\u2028саде</h>(2a) Сад<f>[1]</f>.'),
      ),
      'GEN 1:2a: heading: unknown markup',
    ),
    'a heading over an empty verse': (
      () => authorZip(stories: const [(10, 1, 3, 'Пусто')]),
      'GEN 1:3: a heading over no text',
    ),
    'a book that lost a tenth of its letters': (
      () => authorZip(verses: verses((10, 2, 1), 'Это —<S>1510</S> всё')),
      'GEN: 49 letters, 62 before',
    ),
  };
  for (final MapEntry(key: name, value: (zip, reason)) in contents.entries) {
    test('refuses to build $name', () {
      expect(() => build(zip()), refuses(contains(reason)));
      expectNoFiles();
    });
  }

  final losses = <String, (List<int> Function(), String)>{
    'footnotes': (
      () => authorZip(
        verses: [
          for (final (book, chapter, verse, text) in defaultVerses)
            (book, chapter, verse, text.replaceAll('<f>[1]</f>', '')),
        ],
        notes: const [],
      ),
      '0 footnotes in the translation, 2 before',
    ),
    'strong': (
      () => authorZip(
        verses: [
          for (final (book, chapter, verse, text) in defaultVerses)
            (book, chapter, verse, text.replaceAll(RegExp('<S>.*?</S>'), '')),
        ],
      ),
      '0 strong in the translation, 11 before',
    ),
    'headings': (
      () => authorZip(stories: const []),
      '1 headings in the translation, 3 before',
    ),
    'parts': (
      () => authorZip(
        verses: [
          for (final (book, chapter, verse, text) in defaultVerses)
            (
              book,
              chapter,
              verse,
              text.replaceAll(RegExp(r'<h>.*?</h>|\(2.\) '), ''),
            ),
        ],
      ),
      '0 parts in the translation, 2 before',
    ),
  };
  for (final MapEntry(key: name, value: (zip, reason)) in losses.entries) {
    test('refuses a translation that lost its $name', () {
      expect(() => build(zip()), refuses(contains(reason)));
      expectNoFiles();
    });
  }

  test('refuses a translation that lost letters in no single book', () {
    final json = authorJson();
    ((json['books']! as Map)['GEN'] as Map)['letters'] = 64;

    expect(
      () => build(authorZip(), json: json),
      refuses('72 letters in the translation, 74 before'),
    );
    expectNoFiles();
  });

  test('takes two verses of one place of the common count', () {
    // Исход 22 у `rsc` начинается стихом, который `lxx` считает 21:37:
    // приложение открывает тот из двух, который выбрали.
    final json = authorJson();
    json['counts'] = {for (final name in authorCountNames) name: 0};
    json['books'] = {
      'EXO': {
        'scheme': 'lxx',
        'chapters': {'22': 'rsc'},
        'letters': 1,
      },
    };
    final zip = authorZip(
      verses: const [(20, 21, 37, 'Конец.'), (20, 22, 1, 'Начало.')],
      notes: const [],
      stories: const [],
      books: const [(20, 'Исх', 'Исход', 20)],
    );

    expect(build(zip, json: json).verses, 2);
  });

  test('takes both verses of a chapter in the Greek order', () {
    // Исх 36:8 и 39:12 — Исх 39:1 общего счёта. Счёт выдают последние стихи
    // Исх 36–39 и Нав 24.
    final json = authorJson();
    json['counts'] = {for (final name in authorCountNames) name: 0};
    json['books'] = {
      'EXO': {'scheme': 'lxx', 'letters': 1},
      'JOS': {'scheme': 'lxx', 'letters': 1},
    };
    final zip = authorZip(
      verses: [
        for (final (book, chapter, last) in const [
          (20, 36, 38),
          (20, 37, 21),
          (20, 38, 27),
          (20, 39, 23),
          (60, 24, 34),
        ])
          for (var verse = 1; verse <= last; verse++)
            (book, chapter, verse, 'Стих.'),
      ],
      notes: const [],
      stories: const [],
      books: const [(20, 'Исх', 'Исход', 20), (60, 'Нав', 'Навин', 60)],
    );

    expect(build(zip, json: json).verses, 143);
  });

  test('refuses schemes under which a verse opens elsewhere', () {
    // Глава 13 у `rso` — Сусанна, а Даниил `org` её не держит: приложение
    // искало бы книгу Сусанны, которой нет.
    final json = authorJson();
    json['counts'] = {for (final name in authorCountNames) name: 0};
    json['books'] = {
      'DAN': {
        'scheme': 'org',
        'chapters': {'13': 'rso'},
        'letters': 1,
      },
    };

    expect(
      () => build(
        authorZip(
          verses: const [(340, 12, 1, 'Конец.'), (340, 13, 1, 'Начало.')],
          notes: const [],
          stories: const [],
          books: const [(340, 'Дан', 'Даниил', 340)],
        ),
        json: json,
      ),
      refuses(contains('the app would open')),
    );
    expectNoFiles();
  });

  test('refuses a chapter scheme that does not reach the module', () {
    final json = authorJson();
    ((json['books']! as Map)['GEN'] as Map)['chapters'] = {'5': 'org'};

    expect(
      () => build(authorZip(), json: json),
      refuses('GEN 5: scheme org is not in the module'),
    );
    expectNoFiles();
  });

  test('names the first reasons and counts the rest', () {
    final many = [
      ...defaultVerses,
      for (var v = 2; v <= 31; v++) (10, 2, v, 'стих <i>$v</i>'),
    ];

    expect(
      () => build(authorZip(verses: many)),
      refuses(
        allOf(
          contains('GEN 2:21'),
          isNot(contains('2:22')),
          contains('10 more'),
        ),
      ),
    );
  });

  test('a dash takes the numbers over a comma and a footnote', () {
    for (final (text, markup) in const [
      ('Это —<S>1510</S>,<S>1511</S> конец', '<w s="G1510 G1511">—</w>,'),
      (
        'Это —<f>[1]</f>,<S>1510</S><S>1511</S> конец',
        '<w s="G1510 G1511">—</w><f id="3" c="1"/>,',
      ),
    ]) {
      final note = text.contains('<f>');
      final json = authorJson();
      (json['counts']! as Map)['footnotes'] = note ? 3 : 2;
      ((json['books']! as Map)['GEN'] as Map)['letters'] = 50;
      build(
        authorZip(
          verses: [
            for (final verse in defaultVerses)
              if (verse.$2 == 2) (10, 2, 1, text) else verse,
          ],
          notes: [...defaultNotes, if (note) (10, 2, 1, '[1]', 'есть')],
        ),
        json: json,
      );

      final bible = BibleModule.open(out());
      expect(bible.chapter(10, 2).single.text, 'Это $markup конец');
      bible.close();
    }
  });

  // Порча записанного модуля: команда SQL и причина отказа.
  const damages = {
    'a lost word': (
      "UPDATE verses SET text = replace(text, ' глава', '')",
      'GEN 2:1: the text differs',
    ),
    'a line break after a verse': (
      'UPDATE verses SET text = text || char(13) WHERE chapter = 2',
      'GEN 2:1: the text differs',
    ),
    'a line separator after a verse': (
      'UPDATE verses SET text = text || char(8232) WHERE chapter = 2',
      'GEN 2:1: the text differs',
    ),
    'another Strong number': (
      "UPDATE verses SET text = replace(text, 'G4215', 'G4216')",
      'GEN 1:2c: Strong numbers differ',
    ),
    'swapped Strong numbers': (
      "UPDATE verses SET text = replace(text, 'G5056 G5055', 'G5055 G5056')",
      'GEN 2:1: Strong numbers differ',
    ),
    'a lost footnote mark': (
      '''UPDATE verses SET text = replace(text, '<f id="2" c="1"/>', '')''',
      'GEN 1:2a: footnote marks differ',
    ),
    'a footnote mark at another word': (
      "UPDATE verses SET text = replace(replace(text, '<f id=\"1\" c=\"1\"/>', "
          "''), 'зажгли</w>', 'зажгли</w><f id=\"1\" c=\"1\"/>')",
      'GEN 1:1: footnote marks differ',
    ),
    'a Strong number of two words': (
      '''UPDATE verses SET text = replace(text, 'а <w s="G4215">река', '<w s="G4215">а река')''',
      'GEN 1:2c: Strong numbers differ',
    ),
    'a Strong number of a part of a word': (
      '''UPDATE verses SET text = replace(text, '<w s="G4215">река', 'ре<w s="G4215">ка')''',
      'GEN 1:2c: Strong numbers differ',
    ),
    'a cut footnote': (
      "UPDATE footnotes SET text = '«свет»' WHERE id = 1",
      'GEN 1:1: footnote [1] differs',
    ),
    'a footnote of another verse': (
      'UPDATE footnotes SET verse = 1 WHERE id = 2',
      'GEN 1:2a: footnote [1] differs',
    ),
    'a cut heading': (
      "UPDATE headings SET text = 'О' WHERE part = 'a'",
      'GEN 1:2a: heading "О саде" differs',
    ),
    'a lost heading': (
      "DELETE FROM headings WHERE book = 'H341'",
      'H341 1:1: heading "Царь" differs',
    ),
    'a lost part': (
      "DELETE FROM verses WHERE part = 'c'",
      'GEN 1:2c: nothing in the module',
    ),
    'one more verse': (
      "INSERT INTO verses SELECT book, chapter, 9, 9, '', NULL, '', text "
          "FROM verses WHERE book = 'H341'",
      'H341 1: more in the module',
    ),
    'a scheme of a chapter that nobody ordered': (
      'CREATE TABLE chapter_schemes (book TEXT, chapter INTEGER, scheme TEXT); '
          "INSERT INTO chapter_schemes VALUES ('GEN', 2, 'org')",
      'GEN 2: scheme org is not in the settings',
    ),
    'another scheme': (
      "UPDATE books SET scheme = 'org' WHERE code = 'GEN'",
      'GEN: scheme rsc is not in the module',
    ),
    'a lost book': (
      "DELETE FROM verses WHERE book = 'H341'",
      'other books than the archive',
    ),
  };
  for (final MapEntry(key: name, value: (sql, reason)) in damages.entries) {
    test('the check of the written module sees $name', () {
      final archive = AuthorArchive.read(authorZip());
      final settings = source();
      buildAuthor(settings, archive, out(), version: '2026-12-24', now: now);
      sqlite3.open(out())
        ..execute(sql)
        ..close();

      expect(
        () => checkAuthorModule(settings, archive, out()),
        refuses(contains(reason)),
      );
    });
  }

  group('interlinear', () {
    AuthorOutcome build({
      List<AuthorVerse> verses = interlinearVerses,
      Map<String, Object?>? json,
    }) {
      final settings = source(json ?? interlinearJson());

      return buildAuthor(
        settings,
        AuthorArchive.read(
          interlinearZip(verses: verses),
          strongPrefix: settings.strongPrefix,
          interlinear: settings.interlinear,
        ),
        out(),
        version: '2026-12-24',
        now: now,
      );
    }

    test('words keep their translations and only the NT its numbers', () {
      final outcome = build();

      expect(outcome.glosses, 5);
      expect(outcome.strong, 2);
      expect(outcome.parts, 1);
      expect(outcome.letters, {'GEN': 19, 'MAT': 10});
      expect(outcome.summary, contains('glosses 5'));
      expect(readModuleFormat(out()), formatVersion);
      final bible = BibleModule.open(out());
      addTearDown(bible.close);
      expect(bible.meta.script, 'Grek');
      expect(bible.meta.extraScripts, ['Ethi']);
      expect(
        [for (final verse in bible.chapter(10, 1)) (verse.label, verse.text)],
        [
          ('1', '<g t="дом">ὁ οἶκος</g> <g t="велик">μέγας,</g>'),
          ('2', '<g t="сад">κῆπος</g>'),
          ('2a', '<g t="мир">ሰላም</g>'),
        ],
      );
      expect(
        bible.chapter(470, 1).single.text,
        '<g t="река"><w s="G4215">ποταμὸς</w></g> <w s="G5602">ὧδε</w>',
      );
    });

    test('a text without footnotes is refused elsewhere', () {
      expect(
        () => AuthorArchive.read(interlinearZip()),
        refuses(contains('must have a .SQLite3 and a .commentaries')),
      );
    });

    test('the prefix of the archive is the one of the settings', () {
      final none = {...defaultInfo}..remove('strong_numbers_prefix');
      AuthorArchive read(Map<String, String> info, String prefix) =>
          AuthorArchive.read(
            interlinearZip(info: info),
            strongPrefix: prefix,
            interlinear: true,
          );

      expect(read(none, 'H').verses, hasLength(4));
      expect(
        () => read(none, 'G'),
        refuses('strong_numbers_prefix is null, not G'),
      );
      expect(
        () => read(defaultInfo, 'H'),
        refuses('strong_numbers_prefix is G, not H'),
      );
    });

    List<AuthorVerse> first(String text) => [
      (10, 1, 1, text),
      ...interlinearVerses.skip(1),
    ];

    test('refuses letters of a script the settings do not name', () {
      expect(
        () => build(verses: first('ὁ οἶκος <n>дом</n> house, <n>велик</n>')),
        refuses(contains('GEN 1:1: letters of Latn')),
      );
      expect(
        () => build(verses: first('ὁ οἶκος <n>dом</n> μέγας, <n>велик</n>')),
        refuses(contains('GEN 1:1: letters of Latn')),
      );
      expectNoFiles();
    });

    test('refuses an extra script the text does not have', () {
      final json = interlinearJson()..['extraScripts'] = ['Ethi', 'Copt'];

      expect(
        () => build(json: json),
        refuses('extraScripts: no letters of Copt in the text'),
      );
    });

    test('refuses a text that lost its translations', () {
      expect(
        () => build(verses: first('ὁ οἶκος μέγας, <n>велик</n>')),
        refuses('4 glosses in the translation, 5 before'),
      );
    });

    // Порча записанного подстрочника: команды SQL и причина отказа.
    const damages = {
      'another translation': (
        "UPDATE verses SET text = replace(text, 'сад', 'дом')",
        'GEN 1:2: translations of words differ',
      ),
      'a translation under other words': (
        '''UPDATE verses SET text = replace(text, ' οἶκος</g> <g t="велик">', '</g> <g t="велик">οἶκος ')''',
        'GEN 1:1: translations of words differ',
      ),
      'a Strong number of another word': (
        '''UPDATE verses SET text = '<g t="река"><w s="G4215 G5602">ποταμὸς</w></g> ὧδε' WHERE book = 'MAT\'''',
        'MAT 1:1: Strong numbers differ',
      ),
      'the format of a plain text': (
        'PRAGMA user_version = 2',
        'format 2 in the module, not 3',
      ),
    };
    for (final MapEntry(key: name, value: (sql, reason)) in damages.entries) {
      test('the check of the written module sees $name', () {
        build();
        sqlite3.open(out())
          ..execute(sql)
          ..close();

        expect(
          () => checkAuthorModule(
            source(interlinearJson()),
            AuthorArchive.read(interlinearZip(), interlinear: true),
            out(),
          ),
          refuses(reason),
        );
      });
    }

    test('line breaks around a translation go away', () {
      build(verses: first('ὁ οἶκος <n>\nдом (1а)\r</n> μέγας, <n>велик</n>\r'));

      final bible = BibleModule.open(out());
      addTearDown(bible.close);
      expect(
        bible.chapter(10, 1).first.text,
        '<g t="дом (1а)">ὁ οἶκος</g> <g t="велик">μέγας,</g>',
      );
    });

    test('a label inside a translation is text', () {
      build(verses: first('ὁ οἶκος <n>дом (1а)</n> μέγας, <n>велик</n>'));

      final bible = BibleModule.open(out());
      addTearDown(bible.close);
      expect(
        bible.chapter(10, 1).first.text,
        '<g t="дом (1а)">ὁ οἶκος</g> <g t="велик">μέγας,</g>',
      );
    });

    test('notes stand at the words of the archive', () {
      final json = interlinearJson();
      (json['counts']! as Map)['footnotes'] = 3;
      final settings = source(json);
      buildAuthor(
        settings,
        AuthorArchive.read(
          authorZip(
            verses: first(
              'ὁ <f>[1]</f> οἶκος <n>дом</n> <f>[2]</f> μέγας, <n>велик</n> '
              '<f>[3]</f>',
            ),
            notes: const [
              (10, 1, 1, '[1]', 'раз'),
              (10, 1, 1, '[2]', 'два'),
              (10, 1, 1, '[3]', 'три'),
            ],
            stories: const [(10, 1, 1, 'Начало')],
            books: const [(10, 'Быт', 'Бытие', 10), (470, 'Мф', 'Матфей', 470)],
          ),
          interlinear: true,
        ),
        out(),
        version: '2026-12-24',
        now: now,
      );

      final bible = BibleModule.open(out());
      addTearDown(bible.close);
      expect(
        bible.chapter(10, 1).first.text,
        '<g t="дом">ὁ οἶκος</g><f id="1" c="1"/><f id="2" c="2"/> '
        '<g t="велик">μέγας,</g><f id="3" c="3"/>',
      );
    });

    test('Hebrew words get Hebrew numbers', () {
      final json = interlinearJson()
        ..['script'] = 'Hebr'
        ..['direction'] = 'rtl'
        ..['strongPrefix'] = 'H'
        ..['strongBooks'] = 'all'
        ..remove('extraScripts')
        ..['counts'] = {
          'headings': 1,
          'parts': 0,
          'footnotes': 0,
          'strong': 2,
          'glosses': 2,
        }
        ..['books'] = {
          'GEN': {'scheme': 'org', 'letters': 5},
        };
      final settings = source(json);
      buildAuthor(
        settings,
        AuthorArchive.read(
          authorZip(
            verses: const [
              (
                10,
                1,
                1,
                'כָּל־<S>3605</S><n>весь</n>בַּיִת׃<S>1004</S><n>дом</n>',
              ),
            ],
            notes: const [],
            stories: const [(10, 1, 1, 'Начало')],
            books: const [(10, 'Быт', 'Бытие', 10)],
            info: {...defaultInfo, 'strong_numbers_prefix': 'H'},
            without: const {'LXX.commentaries.SQLite3'},
          ),
          strongPrefix: settings.strongPrefix,
          interlinear: true,
        ),
        out(),
        version: '2026-12-24',
        now: now,
      );

      final bible = BibleModule.open(out());
      addTearDown(bible.close);
      expect(
        bible.chapter(10, 1).single.text,
        // Пробела между группами нет и в архиве.
        // ignore: missing_whitespace_between_adjacent_strings
        '<g t="весь"><w s="H3605">כָּל</w>־</g>'
        '<g t="дом"><w s="H1004">בַּיִת</w>׃</g>',
      );
    });
  });
}
