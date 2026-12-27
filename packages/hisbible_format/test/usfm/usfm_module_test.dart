import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

UsfmSource _file(String name, String text) =>
    (name: name, bytes: utf8.encode(text));

String _book(String code, {String verse = 'In the beginning.'}) =>
    '\\id $code\n\\h $code\n\\c 1\n\\p\n\\v 1 $verse\n';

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
    dir = Directory.systemTemp.createTempSync('usfm_module_test');
  });

  tearDown(() {
    dir.deleteSync(recursive: true);
  });

  test('reads books in name order and skips what is not a bible book', () {
    final books = readUsfmBooks([
      _file('b.usfm', _book('EXO')),
      _file('a.usfm', _book('GEN')),
      _file('c.usfm', _book('GLO')),
      _file('d.usfm', '\\c 1\n\\p\n\\v 1 No id.\n'),
      _file('e.usfm', _book('ZZZ')),
    ]);

    expect(books.books.map((book) => book.number), [10, 20]);
    expect(
      books.warnings,
      containsAll([
        'GLO: no text in c.usfm, skipped',
        'ZZZ: not in the book catalog, skipped',
      ]),
    );
    expect(books.warnings, contains(r'd.usfm: no \id, skipped'));
  });

  test('decodes utf-8 with a bom and utf-16 both ways', () {
    const text = '\\id GEN\n\\c 1\n\\p\n\\v 1 Начало.\n';
    final utf16 = text.codeUnits;
    final le = Uint8List(utf16.length * 2);
    final be = Uint8List(utf16.length * 2);
    for (var i = 0; i < utf16.length; i++) {
      le[i * 2] = utf16[i] & 0xFF;
      le[i * 2 + 1] = utf16[i] >> 8;
      be[i * 2] = utf16[i] >> 8;
      be[i * 2 + 1] = utf16[i] & 0xFF;
    }
    final variants = <List<int>>[
      [0xEF, 0xBB, 0xBF, ...utf8.encode(text)],
      [0xFF, 0xFE, ...le],
      [0xFE, 0xFF, ...be],
    ];

    for (final bytes in variants) {
      final book = parseUsfm(decodeUsfm(bytes));
      expect(book.code, 'GEN');
      expect(plainText(book.verses.first.nodes), 'Начало.');
    }
  });

  test('progress goes up to one', () {
    final reads = <double>[];
    final books = readUsfmBooks([
      _file('a.usfm', _book('GEN')),
      _file('b.usfm', _book('EXO')),
      _file('c.usfm', _book('LEV')),
    ], onProgress: reads.add);
    expect(reads, hasLength(3));
    expect(reads.last, 1);
    for (var i = 1; i < reads.length; i++) {
      expect(reads[i], greaterThan(reads[i - 1]));
    }

    final writes = <double>[];
    writeUsfmModule(
      '${dir.path}/p.hb',
      _meta('und'),
      books,
      onProgress: writes.add,
    );
    expect(writes, hasLength(3));
    expect(writes.last, 1.0);
    for (var i = 1; i < writes.length; i++) {
      expect(writes[i], greaterThan(writes[i - 1]));
    }
  });

  test('writes a module that opens', () {
    final books = readUsfmBooks([
      _file('b.usfm', _book('EXO', verse: 'Names.')),
      _file('a.usfm', _book('GEN')),
    ]);
    final path = '${dir.path}/m.hb';

    writeUsfmModule(path, _meta('und'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.books.map((book) => book.number), [10, 20]);
      expect(module.chapter(10, 1).single.text, 'In the beginning.');
    } finally {
      module.close();
    }
  });

  group('Greek Daniel and Psalm 151', () {
    const greekDaniel =
        '\\id DAG\n\\h Daniel (Greek)\n'
        '\\c 3\n\\p\n\\v 23 Fell down.\n'
        '\\s Song\n\\v 24 They walked\\f + \\ft walked\\f* in the fire.\n'
        '\\v 90 Bless.\n\\v 91 The king.\n'
        '\\c 13\n\\p\n\\v 1 Susanna.\n'
        '\\c 14\n\\p\n\\v 1 Bel.\n';
    final daniel = BookCatalog.numberOfCode('DAN')!;
    final song = BookCatalog.numberOfCode('S3Y')!;
    final susanna = BookCatalog.numberOfCode('SUS')!;
    final bel = BookCatalog.numberOfCode('BEL')!;
    final psalms = BookCatalog.numberOfCode('PSA')!;

    test('DAG without DAN is the Daniel of the module', () {
      final books = readUsfmBooks([_file('a.usfm', greekDaniel)]);

      final book = books.books.single;
      expect(book.number, daniel);
      expect(book.usfm.header, 'Daniel (Greek)');
      expect(book.usfm.verses.map((v) => (v.chapter, v.verse)), [
        (3, 23),
        (3, 24),
        (3, 90),
        (3, 91),
        (13, 1),
        (14, 1),
      ]);
      expect(books.skippedVerses, 0);
      expect(books.movedVerses, 6);
      expect(books.warnings, contains('DAG: read as DAN'));
    });

    test('DAG next to DAN gives only the additions', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id DAN\n\\c 3\n\\p\n\\v 23 Fell down.\n'),
        _file('b.usfm', greekDaniel),
      ]);

      expect(books.books.map((book) => book.number), [
        daniel,
        song,
        susanna,
        bel,
      ]);
      final s3y = books.books[1].usfm;
      expect(s3y.verses.map((v) => (v.chapter, v.verse)), [(1, 1), (1, 67)]);
      expect(s3y.headings.single.verse, 1);
      expect(s3y.notes.single.verse, 1);
      expect(plainText(books.books[2].usfm.verses.single.nodes), 'Susanna.');
      // 3:23 и 3:91 повторяют `DAN`.
      expect(books.skippedVerses, 2);
      expect(books.movedVerses, 0);
      expect(books.warnings, contains('DAG: repeats DAN, verses dropped: 2'));

      final path = '${dir.path}/m.hb';
      writeUsfmModule(path, _meta('en'), books);
      final module = BibleModule.open(path);
      try {
        expect(module.chapter(song, 1).map((v) => v.verse), [1, 67]);
        // Греческий Даниил рядом с еврейским — только у WEB и переводов
        // с него: 30-й стих песни, «Blessed is your glorious and holy
        // name», у них тот же, что у KJV, а не 31-й, как у Вульгаты.
        final scheme = module.schemes.of(song);
        expect(scheme, VerseScheme.org);
        expect(
          Versification.standard.toCanonical(VerseRef(song, 1, 30), scheme),
          VerseRef(song, 1, 30),
        );
        expect(module.chapter(bel, 1).single.text, 'Bel.');
      } finally {
        module.close();
      }
    });

    test('an addition the module has as a book is not taken twice', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id DAN\n\\c 3\n\\p\n\\v 23 Fell down.\n'),
        _file('b.usfm', greekDaniel),
        _file('c.usfm', _book('SUS', verse: 'Own Susanna.')),
      ]);

      final own = books.books.singleWhere((book) => book.number == susanna);
      expect(plainText(own.usfm.verses.single.nodes), 'Own Susanna.');
      expect(
        books.warnings,
        contains('DAG: SUS is already there, chapter 13 skipped'),
      );
    });

    test('PS2 is psalm 151 with its notes after those of the psalter', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id PSA\n\\c 150\n\\p\n\\v 1 Praise\\f + \\ft one\\f*.\n',
        ),
        _file(
          'b.usfm',
          '\\id PS2\n\\c 1\n\\d Title\n\\p\n'
              '\\v 1 I was small\\f + \\ft two\\f*.\n'
              '\\c 151\n\\p\n\\v 1 I was small.\n',
        ),
      ]);

      final psa = books.books.single;
      expect(psa.number, psalms);
      expect(psa.usfm.verses.map((v) => (v.chapter, v.verse)), [
        (150, 1),
        (151, 1),
      ]);
      expect(psa.usfm.notes.map((note) => (note.id, note.chapter)), [
        (1, 150),
        (2, 151),
      ]);
      expect(psa.usfm.verses.last.nodes.whereType<FootnoteRef>().single.id, 2);
      expect(books.skippedVerses, 1);
      expect(books.movedVerses, 1);
      expect(
        books.warnings,
        containsAll(['PS2: read as PSA 151', 'PS2: chapters after 1 skipped']),
      );

      final path = '${dir.path}/m.hb';
      writeUsfmModule(path, _meta('en'), books);
      final module = BibleModule.open(path);
      try {
        expect(module.chapter(psalms, 151).single.text, contains('I was'));
      } finally {
        module.close();
      }
    });

    test('PS2 takes the chapter label to psalm 151', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id PSA\n\\c 150\n\\p\n\\v 1 Praise.\n'),
        _file('b.usfm', '\\id PS2\n\\c 1\n\\cp 151\n\\p\n\\v 1 I was small.\n'),
      ]);
      final path = '${dir.path}/ps2cp.hb';
      writeUsfmModule(path, _meta('en'), books);
      final module = BibleModule.open(path);
      try {
        expect(
          [
            for (final h in module.headings(psalms, 151))
              (h.verse, h.kind, h.text),
          ],
          [(1, HeadingKind.chapter, '151')],
        );
      } finally {
        module.close();
      }
    });

    test('PS2 without the psalter or next to psalm 151 is skipped', () {
      const ps2 = '\\id PS2\n\\c 1\n\\p\n\\v 1 I was small.\n';
      final alone = readUsfmBooks([
        _file('a.usfm', _book('GEN')),
        _file('b.usfm', ps2),
      ]);
      final twice = readUsfmBooks([
        _file('a.usfm', '\\id PSA\n\\c 151\n\\p\n\\v 1 Own.\n'),
        _file('b.usfm', ps2),
      ]);

      expect(alone.books.map((book) => book.number), [10]);
      expect(alone.warnings, contains('PS2: no PSA, skipped'));
      expect((alone.skippedVerses, alone.movedVerses), (1, 0));
      expect(twice.books.single.usfm.verses, hasLength(1));
      expect(
        twice.warnings,
        contains('PS2: PSA 151 is already there, skipped'),
      );
    });
  });

  test('a scheme set by hand beats the detected one', () {
    final books = readUsfmBooks([
      _file('a.usfm', _book('GEN')),
      _file('b.usfm', _book('EXO', verse: 'Names.')),
    ]);
    final path = '${dir.path}/m.hb';

    writeUsfmModule(
      path,
      _meta('und'),
      books,
      schemes: {20: VerseScheme.org, 300: VerseScheme.rso},
    );

    final module = BibleModule.open(path);
    try {
      expect(module.schemes.of(10), VerseScheme.eng);
      expect(module.schemes.of(20), VerseScheme.org);
      // Книги, которой в модуле нет, ручная схема не добавляет.
      expect(module.schemes.schemes.keys, unorderedEquals([10, 20]));
    } finally {
      module.close();
    }
  });

  test('books of the Septuagint are read, coded by number', () {
    final books = readUsfmBooks([
      _file('a.usfm', _book('PSS')),
      _file('b.usfm', _book('ODA')),
      _file('c.usfm', _book('TBS')),
      _file('d.usfm', _book('JDB')),
    ]);
    expect(books.warnings, isEmpty);
    final path = '${dir.path}/second.hb';
    writeUsfmModule(path, _meta('en'), books);

    final module = BibleModule.open(path);
    addTearDown(module.close);
    expect(
      {for (final book in module.books) book.number: book.code},
      {235: 'H235', 245: 'H245', 171: 'H171', 71: 'H71'},
    );
    expect({for (final book in module.books) book.scheme}, {VerseScheme.eng});
    expect(module.chapter(245, 1).single.text, contains('In the beginning.'));
  });

  group('Ode 5 of USFM', () {
    // Модуль с Одой 5, где [verses] — номера стихов песни, а [before] стоит
    // вместо каждого стиха до неё.
    BibleModule moduleOf(List<int> verses, {String? before}) {
      final text = StringBuffer('\\id ODA\n\\h Odes\n\\c 5\n\\p\n');
      if (before != null) {
        for (var verse = 1; verse < verses.first; verse++) {
          text.write('\\v $verse $before\n');
        }
      }
      for (final verse in verses) {
        text.write('\\v $verse Song.\n');
      }
      final path = '${dir.path}/odes.hb';
      writeUsfmModule(
        path,
        _meta('en'),
        readUsfmBooks([_file('a.usfm', '$text')]),
      );
      final module = BibleModule.open(path);
      addTearDown(module.close);

      return module;
    }

    test('counted from one is read so', () {
      final module = moduleOf([
        for (var verse = 1; verse <= 12; verse++) verse,
      ]);
      expect(module.schemes.chapters, {
        245: {5: VerseScheme.lxx},
      });
      expect(module.chapter(245, 5), hasLength(12));
    });

    // Место вместо пустого стиха — ещё не песнь.
    for (final before in ['~', r'\f + \ft No verse.\f*']) {
      test('with "$before" before the song keeps the source numbers', () {
        final module = moduleOf([
          for (var verse = 9; verse <= 20; verse++) verse,
        ], before: before);
        expect(module.chapter(245, 5).first.verse, 1);
        expect(module.schemes.chapters, isEmpty);
      });
    }
  });

  test('chapter schemes set by hand go to the module and check links', () {
    // Осия, где глава 2 по еврейскому счёту — 25 стихов; у `rsc` их 23.
    final hosea = BookCatalog.numberOfCode('HOS')!;
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        [
          '\\id HOS\n\\h Осия\n\\c 1\n\\p',
          for (var v = 1; v <= 9; v++) '\\v $v Т.',
          '\\c 2\n\\p',
          for (var v = 1; v <= 25; v++) '\\v $v Т.',
          '\\c 3\n\\p\n\\v 1 См.\\f + \\ft \\xt Ос 2:25\\xt*\\f*\n',
        ].join('\n'),
      ),
      _file('b.usfm', _book('GEN')),
    ]);
    String note(String path) {
      final module = BibleModule.open(path);
      try {
        return module.footnotes(hosea, 3).single.text;
      } finally {
        module.close();
      }
    }

    final bookOnly = '${dir.path}/book.hb';
    writeUsfmModule(
      bookOnly,
      _meta('ru'),
      books,
      schemes: {hosea: VerseScheme.rsc},
    );
    // По схеме книги стиха 2:25 нет: место остаётся текстом.
    expect(note(bookOnly), 'Ос 2:25');

    final path = '${dir.path}/m.hb';
    writeUsfmModule(
      path,
      _meta('ru'),
      books,
      schemes: {hosea: VerseScheme.rsc},
      chapterSchemes: {
        hosea: {2: VerseScheme.org},
        // Книги, которой в модуле нет, схемы глав не добавляют.
        300: {1: VerseScheme.org},
      },
    );
    expect(note(path), '<x r="HOS.2.25">Ос 2:25</x>');
    final module = BibleModule.open(path);
    try {
      expect(module.schemes.chapters, {
        hosea: const {2: VerseScheme.org},
      });
    } finally {
      module.close();
    }
  });

  test('a Greek translation gets the Septuagint scheme by its language', () {
    // Книга с длинами глав схемы: в каждой главе стихи до последнего.
    String full(String code, VerseScheme scheme) {
      final last = Versification.standard.lastVerses(
        scheme,
        BookCatalog.numberOfCode(code)!,
      );
      return [
        '\\id $code',
        for (final MapEntry(key: c, value: v) in last.entries) ...[
          '\\c $c',
          r'\p',
          for (var i = 1; i <= v; i++) '\\v $i Text.',
        ],
      ].join('\n');
    }

    final books = readUsfmBooks([
      _file('a.usfm', full('PSA', VerseScheme.lxx)),
      _file('b.usfm', full('ROM', VerseScheme.eng)),
    ]);
    final psalms = BookCatalog.numberOfCode('PSA')!;
    final romans = BookCatalog.numberOfCode('ROM')!;
    VerseScheme? schemeOf(String language, int book) {
      final path = '${dir.path}/$language.hb';
      writeUsfmModule(path, _meta(language), books);
      final module = BibleModule.open(path);
      try {
        return module.schemes.of(book);
      } finally {
        module.close();
      }
    }

    expect(schemeOf('grc', psalms), VerseScheme.lxx);
    // Новый Завет у `lxx` тот же, что у `eng`: он остаётся `eng`.
    expect(schemeOf('grc', romans), VerseScheme.eng);
    // Без языка традиции `lxx` не предлагается.
    expect(schemeOf('und', psalms), isNot(VerseScheme.lxx));
  });

  test('ru order follows the russian catalog order', () {
    final books = readUsfmBooks([
      _file('a.usfm', _book('ROM')),
      _file('b.usfm', _book('JAS')),
    ]);
    final path = '${dir.path}/ru.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      final jas = BookCatalog.numberOfCode('JAS');
      final rom = BookCatalog.numberOfCode('ROM');
      expect(module.books.map((book) => book.number), [jas, rom]);
    } finally {
      module.close();
    }
  });

  test('intros and their footnotes are written', () {
    String book(String code) =>
        '\\id $code\n\\imt Title\\f + \\ft intro $code\\f*\n\\ip Body\n'
        '\\c 1\n\\p\n\\v 1 Verse\\f + \\ft verse $code\\f*\n';
    final books = readUsfmBooks([
      _file('a.usfm', book('GEN')),
      _file('b.usfm', book('EXO')),
    ]);
    final path = '${dir.path}/i.hb';

    writeUsfmModule(path, _meta('und'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.intros(10).map((i) => (i.position, i.kind)), [
        (0, IntroKind.title),
        (1, IntroKind.paragraph),
      ]);
      expect(module.intros(10)[1].text, 'Body');
      final ids = <int>{};
      for (final number in [10, 20]) {
        final intro = module.footnotes(number, 0).single;
        expect((intro.chapter, intro.verse), (0, 0));
        expect(intro.text, 'intro ${number == 10 ? 'GEN' : 'EXO'}');
        final verse = module.footnotes(number, 1).single;
        expect(verse.verse, 1);
        ids
          ..add(intro.id)
          ..add(verse.id);
        expect(
          module.intros(number).first.text,
          contains('<f id="${intro.id}"'),
        );
      }
      expect(ids, hasLength(4));
    } finally {
      module.close();
    }
  });

  test('lines of the book title are written before its introduction', () {
    final books = readUsfmBooks([
      _file(
        '01-GEN.usfm',
        '\\id GEN\n\\toc1 Бытие\n\\mt2 Первая книга Моисея\n'
            '\\mt1 Бытие\\f + \\ft сноска\\f*\n\\c 1\n\\p\n\\v 1 В начале\n',
      ),
    ]);
    final path = '${dir.path}/t.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.books.single.title, 'Бытие');
      expect(module.intros(10), const [
        Intro(0, IntroKind.bookSubtitle, 'Первая книга Моисея'),
        Intro(1, IntroKind.bookTitle, 'Бытие<f id="1" c="a"/>'),
      ]);
      expect(module.footnotes(10, 0).single.text, 'сноска');
    } finally {
      module.close();
    }
  });

  test('title lines of the front matter are titles', () {
    final books = readUsfmBooks([
      _file(
        '00-FRT.usfm',
        '\\id FRT\n\\mt2 Первая\n\\mt1 Библия\n\\ip Читатель!\n',
      ),
      _file('01-GEN.usfm', '\\id GEN\n\\c 1\n\\p\n\\v 1 В начале\n'),
    ]);
    expect(books.preface.map((part) => (part.kind, plainText(part.nodes))), [
      (IntroKind.title, 'Первая'),
      (IntroKind.title, 'Библия'),
      (IntroKind.paragraph, 'Читатель!'),
    ]);
  });

  test('the front matter file is the preface of the module', () {
    final books = readUsfmBooks([
      _file(
        '00-FRT.usfm',
        '\\id FRT\n\\imt1 Предисловие\n'
            '\\ip Дорогой\\f + \\ft сноска\\f* читатель!\n',
      ),
      _file('01-GEN.usfm', '\\id GEN\n\\c 1\n\\p\n\\v 1 В начале\n'),
    ]);
    expect(books.books.map((book) => book.number), [10]);
    expect(books.preface.map((part) => part.kind), [
      IntroKind.title,
      IntroKind.paragraph,
    ]);
    expect(books.warnings, isEmpty);
    final path = '${dir.path}/p.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.preface(), const [
        Intro(0, IntroKind.title, 'Предисловие'),
        Intro(1, IntroKind.paragraph, 'Дорогой<f id="1" c="a"/> читатель!'),
      ]);
      expect(module.prefaceFootnotes(), const [
        Footnote(1, 0, 0, 0, FootnoteKind.note, 'a', 'сноска'),
      ]);
      expect(module.intros(10), isEmpty);
      expect(module.footnotes(10, 0), isEmpty);
    } finally {
      module.close();
    }
  });

  test('a periph in the front matter opens an article', () {
    final books = readUsfmBooks([
      _file(
        '00-FRT.usfm',
        '\\id FRT\n\\ip Титул\n'
            '\\periph Слово к читателю\n\\ip Книга\n'
            '\\periph Послесловие|id="afterword"\n\\is Часть I\n\\ip Прошло\n',
      ),
      _file('01-GEN.usfm', '\\id GEN\n\\c 1\n\\p\n\\v 1 В начале\n'),
    ]);
    expect(books.warnings, isEmpty);
    final path = '${dir.path}/p.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.preface(), const [
        Intro(0, IntroKind.paragraph, 'Титул'),
        Intro(1, IntroKind.article, 'Слово к читателю'),
        Intro(2, IntroKind.paragraph, 'Книга'),
        Intro(3, IntroKind.article, 'Послесловие'),
        Intro(4, IntroKind.title, 'Часть I'),
        Intro(5, IntroKind.paragraph, 'Прошло'),
      ]);
    } finally {
      module.close();
    }
  });

  test('notes of books follow the notes of the preface', () {
    final books = readUsfmBooks([
      _file(
        '00-FRT.usfm',
        '\\id FRT\n\\ip А\\f 1 \\ft первая\\f* Б\\f 2 \\ft вторая\\f*\n',
      ),
      _file(
        '01-GEN.usfm',
        '\\id GEN\n\\c 1\n\\p\n\\v 1 В начале\\f + \\ft книги\\f*\n',
      ),
    ]);
    final path = '${dir.path}/p.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.prefaceFootnotes().map((note) => note.id), [1, 2]);
      expect(module.footnotes(10, 1), const [
        Footnote(3, 10, 1, 1, FootnoteKind.note, 'a', 'книги'),
      ]);
      expect(module.chapter(10, 1).single.text, 'В начале<f id="3" c="a"/>');
    } finally {
      module.close();
    }
  });

  test('a link outside a note keeps its place', () {
    final books = readUsfmBooks([
      _file(
        '00-FRT.usfm',
        '\\id FRT\n\\ip См. \\xt Ио 1:1|link-href="JHN 1:1"\\xt* '
            'и \\xt Мк 2|x-other="1"\\xt*.\n',
      ),
      _file('01-GEN.usfm', '\\id GEN\n\\c 1\n\\p\n\\v 1 В начале\n'),
    ]);
    final path = '${dir.path}/p.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.preface(), const [
        Intro(0, IntroKind.paragraph, 'См. <x r="JHN.1.1">Ио 1:1</x> и Мк 2.'),
      ]);
    } finally {
      module.close();
    }
  });

  test('a list item and the author of an article', () {
    final books = readUsfmBooks([
      _file(
        '00-FRT.usfm',
        '\\id FRT\n'
            '\\periph Слово|id="word" x-author="Митрополит Владимир"\n'
            '\\ip Текст\n\\periph Сокращения\n\\ili Быт — Бытие\n'
            '\\ili2 ВЗ — Ветхий Завет\n',
      ),
      _file('01-GEN.usfm', '\\id GEN\n\\c 1\n\\p\n\\v 1 В начале\n'),
    ]);
    expect(books.warnings, isEmpty);
    final path = '${dir.path}/p.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.prefaceArticles(), const [
        PrefaceArticle('Слово', [
          Intro(2, IntroKind.paragraph, 'Текст'),
        ], author: 'Митрополит Владимир'),
        PrefaceArticle('Сокращения', [
          Intro(4, IntroKind.item, 'Быт — Бытие'),
          Intro(5, IntroKind.item, 'ВЗ — Ветхий Завет'),
        ]),
      ]);
    } finally {
      module.close();
    }
  });

  test('a periph in a book is a title of its intro', () {
    final books = readUsfmBooks([
      _file(
        '01-GEN.usfm',
        '\\id GEN\n\\periph Вступление|x-author="Пётр"\n\\ip Книга\n'
            '\\c 1\n\\p\n\\v 1 В начале\n',
      ),
    ]);
    expect(books.warnings, [r'GEN: \periph outside FRT, read as a title: 1']);
    final path = '${dir.path}/p.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.intros(10), const [
        Intro(0, IntroKind.title, 'Вступление'),
        Intro(1, IntroKind.paragraph, 'Книга'),
      ]);
    } finally {
      module.close();
    }
  });

  test('verse labels are written', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id 2CH\n\\c 36\n\\p\n\\v 23 А\n'
            '\\v 24 \\zvl а\\zvl* Б,\n\\v 25 \\zvl\\zvl* В.\n',
      ),
    ]);
    final path = '${dir.path}/l.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.verseLabels(140, 36), const {
        (verse: 24, part: ''): 'а',
        (verse: 25, part: ''): '',
      });
      expect(module.verseLabels(140, 35), isEmpty);
      expect(module.chapter(140, 36)[1].text, 'Б,');
    } finally {
      module.close();
    }
  });

  test('published verse numbers are written', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id MAT\n\\c 1\n\\p\n\\v 1-5 \\vp 1–6а\\vp* А\n'
            '\\v 6-11 \\vp 6б–11\\vp* Б\n\\v 12 В\n',
      ),
    ]);
    final path = '${dir.path}/n.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(module.verseNumbers(470, 1), const {
        (verse: 1, part: ''): '1–6а',
        (verse: 6, part: ''): '6б–11',
      });
      expect(module.chapter(470, 1).map((v) => (v.verse, v.verseEnd)), [
        (1, 5),
        (6, 11),
        (12, null),
      ]);
    } finally {
      module.close();
    }
  });

  test("a footnote in a heading takes the heading's place", () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id 2CH\n\\c 36\n\\p\n\\v 23 А\n'
            '\\s1 Молитва\\f * \\ft П.\\f*\n\\v 24 Б\n',
      ),
    ]);
    final path = '${dir.path}/h.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      final note = module.footnotes(140, 36).single;
      expect((note.chapter, note.verse, note.caller), (36, 24, '*'));
      expect(note.text, 'П.');
      final heading = module.headings(140, 36).single;
      expect(heading.verse, 24);
      expect(heading.text, contains('<f id="${note.id}"'));
    } finally {
      module.close();
    }
  });

  test('places under a heading become links', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id MAT\n\\toc2 Мф\n\\c 3\n\\s1 Иоанн\n\\r (Мф 3:1-2; Ин 9:9)\n'
            '\\p\n\\v 1 а\n\\v 2 б\n',
      ),
    ]);
    final path = '${dir.path}/r.hb';

    writeUsfmModule(path, _meta('ru'), books);

    final module = BibleModule.open(path);
    try {
      expect(
        [for (final h in module.headings(470, 3)) (h.kind, h.level, h.text)],
        [
          (HeadingKind.section, 1, 'Иоанн'),
          (
            HeadingKind.parallel,
            2,
            // Иоанна в модуле нет, но таблица русских названий его знает.
            '(<x r="MAT.3.1-MAT.3.2">Мф 3:1-2</x>; '
                '<x r="JHN.9.9">Ин 9:9</x>)',
          ),
        ],
      );
    } finally {
      module.close();
    }
  });

  test('a chapter description is written with places as links', () {
    final books = readUsfmBooks([
      _file('a.usfm', '\\id 2SA\n\\toc3 2 Sam\n\\c 15\n\\p\n\\v 1 a\n'),
      _file(
        'b.usfm',
        '\\id PSA\n\\toc2 Пс\n\\c 3\n'
            '\\cd \\it Context: fleeing (2 Sam 15:1-30)\\it*\n'
            '\\q1\n\\v 1 Yahweh\n\\c 4\n\\cd (As an insult)\n\\q1\n\\v 1 God\n',
      ),
    ]);
    final path = '${dir.path}/cd.hb';

    writeUsfmModule(path, _meta('en'), books);

    final module = BibleModule.open(path);
    try {
      final psalms = BookCatalog.numberOfCode('PSA')!;
      expect(
        [
          for (final h in module.headings(psalms, 3))
            (h.verse, h.kind, h.level, h.text),
        ],
        [
          (
            1,
            HeadingKind.description,
            1,
            '<em>Context: fleeing '
                '(<x r="2SA.15.1-2SA.15.30">2 Sam 15:1-30</x>)</em>',
          ),
        ],
      );
      expect(
        [for (final h in module.headings(psalms, 4)) (h.kind, h.text)],
        [(HeadingKind.description, '(As an insult)')],
      );
    } finally {
      module.close();
    }
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      expect(
        db.select('SELECT DISTINCT kind FROM headings').single['kind'],
        'description',
      );
    } finally {
      db.close();
    }
  });

  test('a place after prose in a description stays text', () {
    final books = readUsfmBooks([
      _file('a.usfm', '\\id ROM\n\\toc3 Rom\n\\c 8\n\\p\n\\v 19 a\n'),
      _file(
        'b.usfm',
        '\\id PSA\n\\toc2 Ps\n\\c 3\n'
            '\\cd (Consider Rom 8:19-22)\n'
            '\\q1\n\\v 1 God\\f + \\ft \\xt Consider Rom 8:19\\xt*\\f*\n',
      ),
    ]);
    final path = '${dir.path}/prose.hb';

    writeUsfmModule(path, _meta('en'), books);

    final module = BibleModule.open(path);
    try {
      final psalms = BookCatalog.numberOfCode('PSA')!;
      expect(
        [for (final h in module.headings(psalms, 3)) h.text],
        ['(Consider Rom 8:19-22)'],
      );
      expect(module.footnotes(psalms, 3).single.text, 'Consider Rom 8:19');
    } finally {
      module.close();
    }
  });

  test('a chapter label is a heading of its own kind', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id ESG\n\\toc2 Эсф\n\\c 1\n\\cp A\n\\p\n\\v 1 In the days\n',
      ),
    ]);
    final path = '${dir.path}/cp.hb';

    writeUsfmModule(path, _meta('en'), books);

    final module = BibleModule.open(path);
    try {
      final esther = BookCatalog.numberOfCode('ESG')!;
      expect(
        [
          for (final h in module.headings(esther, 1))
            (h.verse, h.kind, h.level, h.text),
        ],
        [(1, HeadingKind.chapter, 1, 'A')],
      );
    } finally {
      module.close();
    }
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      expect(db.select('SELECT kind FROM headings').single['kind'], 'chapter');
    } finally {
      db.close();
    }
  });

  test('an acrostic letter is a heading of its own kind', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id PSA\n\\toc2 Пс\n\\c 119\n\\q1\n\\v 8 Ndidzamvera\n'
            '\\qa Beti\n\\q1\n\\v 9 Kodi\n',
      ),
    ]);
    final path = '${dir.path}/qa.hb';

    writeUsfmModule(path, _meta('ny'), books);

    final module = BibleModule.open(path);
    try {
      final psalms = BookCatalog.numberOfCode('PSA')!;
      expect(
        [
          for (final h in module.headings(psalms, 119))
            (h.verse, h.kind, h.level, h.text),
        ],
        [(9, HeadingKind.acrostic, 1, 'Beti')],
      );
    } finally {
      module.close();
    }
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      expect(db.select('SELECT kind FROM headings').single['kind'], 'acrostic');
    } finally {
      db.close();
    }
  });

  test('Zechariah 4 keeps its pieces', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id ZEC\n\\c 4\n\\p\n\\v 1-5 alpha\n\\v 6a beta\n'
            '\\v 10b-14 gamma\n\\s Heading\n\\p\n'
            '\\v 6b-10a \\vp 6b–10a\\vp* \\zvl b\\zvl* delta\n',
      ),
    ]);
    final path = '${dir.path}/z.hb';

    writeUsfmModule(path, _meta('und'), books);

    expect(books.warnings, isEmpty);
    expect(checkModuleFile(path), isNull);
    final module = BibleModule.open(path);
    try {
      expect(
        [for (final v in module.chapter(450, 4)) (v.label, v.text)],
        [
          ('1–5', 'alpha'),
          ('6a', 'beta'),
          ('10b–14', 'gamma'),
          ('6b–10a', '<p/>delta'),
        ],
      );
      expect(module.headings(450, 4), const [
        Heading(6, 0, HeadingKind.section, 1, 'Heading', part: 'b'),
      ]);
      expect(module.verseNumbers(450, 4), const {
        (verse: 6, part: 'b'): '6b–10a',
      });
      expect(module.verseLabels(450, 4), const {(verse: 6, part: 'b'): 'b'});
    } finally {
      module.close();
    }
  });

  test('a repeated piece is dropped', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id GEN\n\\c 1\n\\p\n\\v 3 alpha\n\\v 4 beta\n\\v 3 gamma\n'
            '\\v 6b delta\n\\s Kept\n\\v 7 zeta\n\\s Lost\n\\v 6b epsilon\n',
      ),
    ]);
    final path = '${dir.path}/r.hb';

    writeUsfmModule(path, _meta('und'), books);

    expect(books.warnings, [
      'GEN 1:3: repeated verse, skipped',
      'GEN 1:6b: repeated verse, skipped',
    ]);
    final module = BibleModule.open(path);
    try {
      expect(
        [for (final v in module.chapter(10, 1)) (v.label, v.text)],
        [('3', 'alpha'), ('4', 'beta'), ('6b', 'delta'), ('7', 'zeta')],
      );
      expect([for (final h in module.headings(10, 1)) h.text], ['Kept']);
    } finally {
      module.close();
    }
  });

  test('an adjacent repeat joins its piece', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id GEN\n\\c 1\n\\p\n\\v 3 alpha\n\\v 3 beta\n'
            '\\v 6b gamma\n\\v 6b-8 delta\n\\v 9 epsilon\n',
      ),
    ]);
    final path = '${dir.path}/j.hb';

    writeUsfmModule(path, _meta('und'), books);

    expect(books.warnings, isEmpty);
    expect(checkModuleFile(path), isNull);
    final module = BibleModule.open(path);
    try {
      expect(
        [for (final v in module.chapter(10, 1)) (v.label, v.text)],
        [('3', 'alpha beta'), ('6b–8', 'gamma delta'), ('9', 'epsilon')],
      );
    } finally {
      module.close();
    }
  });

  test('an end that reaches a later piece is cut', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id GEN\n\\c 1\n\\p\n\\v 1-7 alpha\n\\v 6b beta\n'
            '\\c 2\n\\p\n\\v 6b gamma\n\\v 1-7 delta\n'
            '\\c 3\n\\p\n\\v 1-6b epsilon\n\\v 6b zeta\n',
      ),
    ]);
    final path = '${dir.path}/e.hb';

    writeUsfmModule(path, _meta('und'), books);

    expect(books.warnings, [
      'GEN 1:1-7: reaches verse 6b, written as one verse',
      'GEN 2:1-7: reaches verse 6b, written as one verse',
      'GEN 3:1-6b: reaches verse 6b, written as one verse',
    ]);
    expect(checkModuleFile(path), isNull);
    final module = BibleModule.open(path);
    try {
      expect([for (final v in module.chapter(10, 1)) v.label], ['1', '6b']);
      expect([for (final v in module.chapter(10, 2)) v.label], ['6b', '1']);
      expect([for (final v in module.chapter(10, 3)) v.label], ['1', '6b']);
    } finally {
      module.close();
    }
  });

  test('pieces from USFM pass the module check', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        '\\id GEN\n'
            '\\c 1\n\\p\n\\v 28-29 a\n\\p\n\\v 29a b\n\\v 30 c\n'
            '\\c 2\n\\p\n\\v 29 a\n\\v 29a b\n'
            '\\c 3\n\\p\n\\v 1a a\n\\v 1b b\n\\v 1c c\n\\v 2 d\n'
            '\\c 4\n\\p\n\\v 5 a\n\\v 6a b\n\\v 10b-14 c\n\\v 6b-10a d\n'
            '\\c 5\n\\p\n\\v 1-6а а\n\\v 6б-11 б\n'
            '\\c 6\n\\p\n\\v 1-6 a\n\\v 6b b\n'
            '\\c 7\n\\p\n\\v 16 a\n\\v 13 b\n\\v 14 c\n'
            '\\c 8\n\\p\n\\v 5a-5b a\n\\v 6 b\n'
            '\\c 9\n\\p\n\\v 1 a\n\\v 1A b\n\\v 2 c\n',
      ),
    ]);
    final path = '${dir.path}/c.hb';

    writeUsfmModule(path, _meta('und'), books);

    expect(books.warnings, isEmpty);
    expect(checkModuleFile(path), isNull);
    final module = BibleModule.open(path);
    try {
      expect(
        [
          for (var chapter = 1; chapter <= 9; chapter++)
            [for (final v in module.chapter(10, chapter)) v.label],
        ],
        [
          ['28–29', '29a', '30'],
          ['29', '29a'],
          ['1a', '1b', '1c', '2'],
          ['5', '6a', '10b–14', '6b–10a'],
          ['1–6а', '6б–11'],
          ['1–6', '6b'],
          ['16', '13', '14'],
          ['5a', '6'],
          ['1', '1a', '2'],
        ],
      );
    } finally {
      module.close();
    }
  });

  test('a quote source in a verse links its places', () {
    final books = readUsfmBooks([
      _file(
        '01-MAT.usfm',
        '\\id MAT\n\\toc3 Mat\n\\c 1\n\\p\n'
            '\\v 18 Text. \\rq Luk 1:27\\rq*\n'
            '\\v 23 Word. \\rq Aisaia 7.14; 8.8,10\\rq*\n'
            '\\v 24 Plain \\xt Luk 1:27\\xt* here.\n',
      ),
      _file(
        '02-LUK.usfm',
        '\\id LUK\n\\toc3 Luk\n\\c 1\n\\p\n\\v 27 A virgin.\n',
      ),
    ]);
    final path = '${dir.path}/p.hb';

    writeUsfmModule(path, _meta('en'), books);

    final module = BibleModule.open(path);
    try {
      final verses = {
        for (final verse in module.chapter(470, 1)) verse.verse: verse.text,
      };
      expect(verses[18], 'Text. <rq><x r="LUK.1.27">Luk 1:27</x></rq>');
      expect(verses[23], 'Word. <rq>Aisaia 7.14; 8.8,10</rq>');
      expect(verses[24], 'Plain Luk 1:27 here.');
    } finally {
      module.close();
    }
  });

  test('dropped C1 control characters are a warning of the book', () {
    final books = readUsfmBooks([
      _file(
        'a.usfm',
        _book('GEN', verse: 'It\u2019\u0092s \u201cgood\u201d\u0094\u0094.'),
      ),
      _file('b.usfm', _book('EXO')),
    ]);
    expect(books.warnings, [
      'GEN: control characters dropped: U+0092 1, U+0094 2',
    ]);
  });

  test('dropped C1 control characters of the preface are a warning', () {
    final books = readUsfmBooks([
      _file('00-FRT.usfm', '\\id FRT\n\\ip Reader\u0094!\n'),
      _file('01-GEN.usfm', _book('GEN')),
    ]);
    expect(books.warnings, ['FRT: control characters dropped: U+0094 1']);
  });

  group('books without verses', () {
    // Статьи предисловия: название, за ним простой текст частей.
    List<List<String?>> articles(BibleModule module) => [
      for (final article in module.prefaceArticles())
        [
          article.title,
          for (final part in article.parts) plainText(parseMarkup(part.text)),
        ],
    ];

    // Части предисловия из [readUsfmBooks]: вид и простой текст.
    List<(IntroKind, String)> parts(UsfmBooks books) => [
      for (final part in books.preface) (part.kind, plainText(part.nodes)),
    ];

    T withModule<T>(UsfmBooks books, T Function(BibleModule module) read) {
      final path = '${dir.path}/periph.hb';
      writeUsfmModule(path, _meta('en'), books);
      final module = BibleModule.open(path);
      try {
        return read(module);
      } finally {
        module.close();
      }
    }

    test('periph books become articles after FRT in code order', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id GLO\n\\h Glossary\n\\p \\k Abba\\k* Father.\n'),
        _file('b.usfm', '\\id FRT\n\\periph Preface\n\\ip Front.\n'),
        _file(
          'c.usfm',
          '\\id INT\n\\h Introduction\n\\ip Intro.\n'
              '\\periph Sources\n\\ip Text.\n',
        ),
        _file('d.usfm', _book('MRK')),
      ]);

      expect(
        books.warnings,
        isNot(contains(contains('not in the book catalog'))),
      );
      // Статья с названием книги тоже считается.
      expect(
        books.warnings,
        containsAll([
          'GLO: preface articles from a.usfm: 1',
          'INT: preface articles from c.usfm: 2',
        ]),
      );
      expect(withModule(books, articles), [
        ['Preface', 'Front.'],
        ['Introduction', 'Intro.'],
        ['Sources', 'Text.'],
        ['Glossary', 'Abba Father.'],
      ]);
    });

    test('paragraphs, items and headings of FRT are kept', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id FRT\n\\h Front Matter\n\\mt1 Bible\n'
              '\\pc \\fig |src="logo.jpg"\\fig*\n\\pb\n\\s1 Rights\n'
              '\\pc © 2013\n\\m Free to share:\n\\li1 copy\n\\b\n\\p Notice.\n',
        ),
      ]);

      // Название статьи из `\h` у `FRT` нет: части до `\periph` — статья
      // без названия.
      expect(parts(books), [
        (IntroKind.title, 'Bible'),
        (IntroKind.title, 'Rights'),
        (IntroKind.paragraph, '© 2013'),
        (IntroKind.paragraph, 'Free to share:'),
        (IntroKind.item, 'copy'),
        (IntroKind.paragraph, 'Notice.'),
      ]);
    });

    test('a table of FRT is one part', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id FRT\n\\mt1 ABBREVIATIONS\n'
              '\\tr \\tc1 Heb. \\tc2 Hebrew\n\\tr \\tc1 Gr. \\tc2 Greek\n',
        ),
      ]);

      expect(books.preface.map((part) => part.kind), [
        IntroKind.title,
        IntroKind.paragraph,
      ]);
      expect(books.preface[1].nodes.whereType<TableRow>(), hasLength(2));
      expect(books.preface[1].nodes.whereType<TableCell>(), hasLength(4));
    });

    test('FRT of title lines only is a preface of titles', () {
      // Как титульный лист `engkjvcpb` и «Front Cover» `ulk1902`.
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id FRT\n\\mt3 THE\n\\mt1 HOLY BIBLE\n'
              '\\periph Front Cover\n\\mt1 Bible\n',
        ),
      ]);

      expect(parts(books), [
        (IntroKind.title, 'THE'),
        (IntroKind.title, 'HOLY BIBLE'),
        (IntroKind.article, 'Front Cover'),
        (IntroKind.title, 'Bible'),
      ]);
    });

    test('an empty article of FRT is dropped', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id FRT\n\\periph Title Page\n\\periph Preface\n\\p Text.\n',
        ),
      ]);

      expect(parts(books), [
        (IntroKind.article, 'Preface'),
        (IntroKind.paragraph, 'Text.'),
      ]);
    });

    test('verses of FRT are dropped with a warning', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id FRT\n\\ip Front.\n\\c 1\n\\p\n\\v 1 Gone\\f + \\ft Lost.\\f*\n',
        ),
      ]);

      expect(parts(books), [(IntroKind.paragraph, 'Front.')]);
      expect(books.warnings, ['FRT: verses dropped: 1']);
      // Стихи `FRT` не книги: в счёт пропущенных стихов они не идут,
      // и сноска выброшенного стиха в предисловие не попадает.
      expect(books.skippedVerses, 0);
      expect(books.prefaceNotes, isEmpty);
    });

    test('an article title falls back to toc2, toc1, mt1 and the code', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id XXA\n\\h Header\n\\toc2 Short A\n\\p A.\n'),
        _file('b.usfm', '\\id XXB\n\\toc1 Long B\n\\toc2 Short\n\\p B.\n'),
        _file('c.usfm', '\\id XXC\n\\toc1 Long\n\\mt1 Main C\n\\p C.\n'),
        _file('d.usfm', '\\id XXD\n\\mt1 Main\n\\p D.\n'),
        _file('e.usfm', '\\id XXE\n\\p E.\n'),
      ]);

      expect(parts(books), [
        (IntroKind.article, 'Header'),
        (IntroKind.paragraph, 'A.'),
        (IntroKind.article, 'Short'),
        (IntroKind.paragraph, 'B.'),
        (IntroKind.article, 'Long'),
        (IntroKind.title, 'Main C'),
        (IntroKind.paragraph, 'C.'),
        (IntroKind.article, 'Main'),
        (IntroKind.paragraph, 'D.'),
        (IntroKind.article, 'XXE'),
        (IntroKind.paragraph, 'E.'),
      ]);
    });

    test('a book with only mt is named by it without a repeated heading', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id XXA\n\\mt Essays\n\\c 1\n\\ms1 First\n\\p Text.\n',
        ),
      ]);

      expect(parts(books), [
        (IntroKind.article, 'Essays'),
        (IntroKind.title, 'First'),
        (IntroKind.paragraph, 'Text.'),
      ]);
    });

    test('a first heading that repeats the article name is dropped', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id GLO\n\\h Glossary\n\\mt1  GLOSSARY \n'
              '\\p \\k Abba\\k* Father.\n\\s1 Glossary\n',
        ),
      ]);

      // Выбрасывается только первая часть, и только при совпадении.
      expect(parts(books), [
        (IntroKind.article, 'Glossary'),
        (IntroKind.paragraph, 'Abba Father.'),
        (IntroKind.title, 'Glossary'),
      ]);
    });

    test('a first heading other than the article name stays', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id GLO\n\\h Glossary\n\\mt1 World English Bible Glossary\n'
              '\\p \\k Abba\\k* Father.\n',
        ),
      ]);

      expect(parts(books), [
        (IntroKind.article, 'Glossary'),
        (IntroKind.title, 'World English Bible Glossary'),
        (IntroKind.paragraph, 'Abba Father.'),
      ]);
    });

    test(
      r'a periph book opening with \periph has no title article of its own',
      () {
        final books = readUsfmBooks([
          _file(
            'a.usfm',
            '\\id OTH\n\\h Other\n\\periph Epistle Dedicatory\n\\p Text.\n'
                '\\periph The Translators to the Reader\n\\p More.\n',
          ),
        ]);

        expect(parts(books), [
          (IntroKind.article, 'Epistle Dedicatory'),
          (IntroKind.paragraph, 'Text.'),
          (IntroKind.article, 'The Translators to the Reader'),
          (IntroKind.paragraph, 'More.'),
        ]);
        expect(books.warnings, ['OTH: preface articles from a.usfm: 2']);
      },
    );

    test('a periph book without text is skipped', () {
      final books = readUsfmBooks([
        _file('f.usfm', '\\id XXF\n\\c 1\n\\p\n\\v 1 Gone\n'),
      ]);

      expect(books.preface, isEmpty);
      expect(books.skippedVerses, 1);
      expect(books.warnings, [
        'XXF: verses dropped: 1',
        'XXF: no text in f.usfm, skipped',
      ]);
    });

    test('a book of a title equal to its name and a figure is skipped', () {
      // Как `98-OTHwolmbs.usfm`: заглавие повторяет `\h`, дальше одна карта.
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id OTH Maps\n\\h KartYii\n\\mt1 KartYii\n'
              '\\m \\fig Map|src="map.jpg" size="col"\\fig*\n',
        ),
      ]);

      expect(books.preface, isEmpty);
      expect(books.warnings, ['OTH: no text in a.usfm, skipped']);
    });

    test('a title article left empty before a periph is dropped', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id OTH\n\\h Other\n\\mt1 Other\n\\periph Epistle\n\\p Text.\n',
        ),
      ]);

      expect(parts(books), [
        (IntroKind.article, 'Epistle'),
        (IntroKind.paragraph, 'Text.'),
      ]);
      expect(books.warnings, ['OTH: preface articles from a.usfm: 1']);
    });

    test('an empty article goes with its author', () {
      final books = readUsfmBooks([
        _file(
          'a.usfm',
          '\\id OTH\n\\periph Empty|x-author="Ann"\n\\periph Full\n'
              '\\p Text.\n\\periph Last|x-author="Bob"\n',
        ),
      ]);

      expect(parts(books), [
        (IntroKind.article, 'Full'),
        (IntroKind.paragraph, 'Text.'),
      ]);
      expect(books.warnings, ['OTH: preface articles from a.usfm: 1']);
    });

    test('a second copy of a periph book is skipped', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id GLO\n\\h Glossary\n\\p First.\n'),
        _file('b.usfm', '\\id GLO\n\\h Glossary\n\\p Second.\n'),
      ]);

      expect(parts(books), [
        (IntroKind.article, 'Glossary'),
        (IntroKind.paragraph, 'First.'),
      ]);
      expect(books.warnings, contains('GLO: second copy in b.usfm, skipped'));
    });

    test('notes of articles follow FRT notes and come before book notes', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id FRT\n\\ip Front\\f + \\ft front\\f*.\n'),
        _file(
          'b.usfm',
          '\\id GLO\n\\h Glossary\n'
              '\\p A\\f + \\ft glossary one\\f* B\\f + \\ft glossary two\\f*.\n',
        ),
        _file('c.usfm', _book('MRK', verse: r'Verse\f + \ft mark\f*.')),
        // Файл `INT` — последним по имени, а статьи его — перед `GLO`.
        _file(
          'd.usfm',
          '\\id INT\n\\h Introduction\n\\ip Intro\\f + \\ft intro\\f*.\n',
        ),
      ]);
      final mark = BookCatalog.numberOfCode('MRK')!;

      withModule(books, (module) {
        expect(
          [for (final note in module.prefaceFootnotes()) (note.id, note.text)],
          [
            (1, 'front'),
            (2, 'intro'),
            (3, 'glossary one'),
            (4, 'glossary two'),
          ],
        );
        List<int> refs(String title) => [
          for (final part
              in module
                  .prefaceArticles()
                  .singleWhere((article) => article.title == title)
                  .parts)
            for (final ref in parseMarkup(part.text).whereType<FootnoteRef>())
              ref.id,
        ];
        expect(refs('Introduction'), [2]);
        expect(refs('Glossary'), [3, 4]);
        final markNote = module.footnotes(mark, 1).single;
        expect((markNote.id, markNote.text), (5, 'mark'));
        expect(module.chapter(mark, 1).single.text, contains('<f id="5"'));
      });
    });

    // В сноске Марка — одна ссылка книги.
    const markUsfm =
        '\\id MRK\n\\h Mark\n\\c 1\n\\p\n\\v 1 One.\n\\v 2 Two.\n'
        '\\v 3 Three.\\f + \\ft See \\xt 1:1\\xt*.\\f*\n';

    test('places in articles and their notes become links', () {
      final books = readUsfmBooks([
        _file('a.usfm', markUsfm),
        _file(
          'b.usfm',
          '\\id GLO\n\\h Glossary\n'
              r'\p See \xt Mark 1:2\xt*; \xt 1:3\xt*; \xt Gen 1:1\xt*; '
              r'\xt Mark 17:1\xt*.\f + '
              '\\ft Also \\xt Mark 1:3\\xt*.\\f*\n',
        ),
      ]);
      final path = '${dir.path}/links.hb';
      final preface = XtStats();

      final xt = writeUsfmModule(path, _meta('en'), books, prefaceXt: preface);

      // Без названия книги и места вне книги — текст; Бытие вне модуля
      // — ссылка, его знает таблица английских названий.
      expect((preface.linked, preface.unresolved), (3, 2));
      expect((xt.linked, xt.unresolved), (4, 2));
      final module = BibleModule.open(path);
      try {
        final text = module.prefaceArticles().single.parts.single.text;
        expect(text, contains('<x r="MRK.1.2">Mark 1:2</x>'));
        expect(text, contains('; 1:3; <x r="GEN.1.1">Gen 1:1</x>; Mark 17:1.'));
        expect('<x '.allMatches(text), hasLength(2));
        expect(
          module.prefaceFootnotes().single.text,
          contains('<x r="MRK.1.3">Mark 1:3</x>'),
        );
      } finally {
        module.close();
      }
    });

    test('places in FRT parts become links too', () {
      final books = readUsfmBooks([
        _file(
          '00-FRT.usfm',
          '\\id FRT\n\\ip See \\xt Mark 1:2\\xt*; \\xt 1:3\\xt*.\\f + '
              '\\ft Also \\xt Mark 1:3\\xt*.\\f*\n',
        ),
        _file('01-MRK.usfm', markUsfm),
      ]);
      final path = '${dir.path}/frt.hb';
      final preface = XtStats();

      final xt = writeUsfmModule(path, _meta('en'), books, prefaceXt: preface);

      expect(preface.linked, 2);
      // Ссылка из сноски Марка — только в общем числе.
      expect(xt.linked, 3);
      final module = BibleModule.open(path);
      try {
        final text = module.preface().single.text;
        expect(text, contains('See <x r="MRK.1.2">Mark 1:2</x>; 1:3.'));
        expect(
          module.prefaceFootnotes().single.text,
          contains('<x r="MRK.1.3">Mark 1:3</x>'),
        );
      } finally {
        module.close();
      }
    });

    test('a table of an article survives the module', () {
      final books = readUsfmBooks([
        _file('a.usfm', '\\id MAT\n\\h Matiu\n\\c 2\n\\p\n\\v 13 Text.\n'),
        _file(
          'b.usfm',
          '\\id XXD\n\\s1 January\n'
              '\\tr \\tc1 1 \\tc2 \\xt Matiu 1:1–2:12\\xt*\n'
              '\\tr \\tc1 2 \\tc2 Matiu 2:13\n\\p After\n',
        ),
      ]);
      final matthew = BookCatalog.numberOfCode('MAT')!;

      withModule(books, (module) {
        final article = module.prefaceArticles().single;
        expect(article.title, 'XXD');
        expect(article.parts.map((part) => part.kind), [
          IntroKind.title,
          IntroKind.paragraph,
          IntroKind.paragraph,
        ]);
        final table = parseMarkup(article.parts[1].text);
        expect(table.whereType<TableRow>(), hasLength(2));
        expect(table.whereType<TableCell>(), hasLength(4));
        expect(
          table.whereType<CrossrefLink>().single.target,
          RefRange(VerseRef(matthew, 1, 1), VerseRef(matthew, 2, 12)),
        );
      });
    });
  });
}
