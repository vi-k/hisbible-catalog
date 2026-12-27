import 'dart:convert';
import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/testing.dart';
import 'package:test/test.dart';

FootnoteRange? _range(String origin, {String marker = r'\fr'}) {
  final note = marker == r'\fr' ? 'f' : 'x';
  final text = marker == r'\fr' ? r'\ft' : r'\xt';

  return parseUsfm(
    '\\id 2PE\n\\c 3\n\\p\n\\v 1 a\n\\v 2 b\n\\v 3 c\n'
    '\\v 4 d\\$note + $marker $origin $text Text.\\$note* e\n\\v 5 f\n'
    '\\c 4\n\\p\n\\v 1 g\n\\v 2 h\n',
  ).notes.single.range;
}

UsfmSource _file(String name, String text) =>
    (name: name, bytes: utf8.encode(text));

/// Отрывки сносок глав [chapters] книги [book] в модуле, записанном из [files]:
/// текст сноски → отрывок.
Map<String, FootnoteRange?> _written(
  List<String> files, {
  int book = 10,
  List<int> chapters = const [1],
}) {
  final dir = Directory.systemTemp.createTempSync('footnote_origin');
  addTearDown(() => dir.deleteSync(recursive: true));
  final path = '${dir.path}/m.hb';
  writeUsfmModule(
    path,
    fixtureMeta,
    readUsfmBooks([
      for (final (index, text) in files.indexed) _file('$index.usfm', text),
    ]),
  );
  expect(checkModuleFile(path), isNull);
  final module = BibleModule.open(path);
  addTearDown(module.close);

  return {
    for (final chapter in chapters)
      for (final note in module.footnotes(book, chapter)) note.text: note.range,
  };
}

void main() {
  group('the place of a footnote', () {
    for (final (origin, range) in const [
      ('3:3-4', FootnoteRange(3, 3, 3, 4)),
      ('3:3–4:', FootnoteRange(3, 3, 3, 4)),
      ('3.3-4', FootnoteRange(3, 3, 3, 4)),
      ('3:3–4:2', FootnoteRange(3, 3, 4, 2)),
      ('3-4', FootnoteRange(3, 3, 3, 4)),
      ('3:3b-4a', FootnoteRange(3, 3, 3, 4)),
      ('3:3B-4A', FootnoteRange(3, 3, 3, 4)),
      ('3:3А-4Б', FootnoteRange(3, 3, 3, 4)),
      ('3:4', null),
      ('3:4:', null),
      ('3:4-3', null),
      ('3:4-2:8', null),
      ('3:4, 5', null),
      ('Title', null),
      // Глава не та, в которой сноска: место в другом счёте.
      ('5:3-4', null),
      ('3:3-9999', null),
    ]) {
      test('$origin is ${range ?? 'no range'}', () {
        expect(_range(origin), range);
        expect(_range(origin, marker: r'\xo'), range);
      });
    }

    test('stays out of the text', () {
      final note = parseUsfm(
        '\\id GEN\n\\c 1\n\\p\n\\v 1 a\\f + \\fr 1:1-2 \\ft Text.\\f*\n\\v 2 b\n',
      ).notes.single;
      expect(note.nodes, [const TextRun('Text.')]);
      expect(note.range, const FootnoteRange(1, 1, 1, 2));
    });

    test('of a footnote in a heading', () {
      final note = parseUsfm(
        '\\id GEN\n\\c 1\n\\s Title\\f + \\fr 1:1-2 \\ft A.\\f*\n'
        '\\p\n\\v 1 a\n\\v 2 b\n',
      ).notes.single;
      expect((note.verse, note.range), (1, const FootnoteRange(1, 1, 1, 2)));
    });
  });

  test('ranges move with the Greek additions of Daniel', () {
    final verses = [for (var v = 1; v <= 91; v++) '\\v $v t$v'];
    verses[23] += r'\f + \fr 3:24-25 \ft A.\f*';
    verses[89] += r'\f + \fr 3:90-91 \ft B.\f*';
    verses[29] += r'\f + \fr 3:20-31 \ft C.\f*';
    final books = readUsfmBooks([
      _file('a.usfm', '\\id DAN\n\\c 3\n\\p\n\\v 1 a\n'),
      _file('b.usfm', '\\id DAG\n\\c 3\n\\p\n${verses.join('\n')}\n'),
    ]);
    final song = books.books.singleWhere(
      (book) => book.number == BookCatalog.numberOfCode('S3Y'),
    );
    expect(
      {
        for (final note in song.usfm.notes)
          (note.nodes.single as TextRun).text: note.range,
      },
      {
        'A.': const FootnoteRange(1, 1, 1, 2),
        'C.': const FootnoteRange(1, 1, 1, 8),
        // Из отрывка в песни остался один стих.
        'B.': null,
      },
    );
  });

  test('ranges move with psalm 151 and end with it', () {
    final books = readUsfmBooks([
      _file('a.usfm', '\\id PSA\n\\c 1\n\\p\n\\v 1 a\n'),
      _file(
        'b.usfm',
        '\\id PS2\n\\c 1\n\\p\n\\v 1 a\\f + \\fr 1:1-9 \\ft A.\\f*\n'
            '\\v 2 b\n\\v 3 c\n',
      ),
    ]);
    expect(
      books.books.single.usfm.notes.single.range,
      const FootnoteRange(151, 1, 151, 3),
    );
  });

  test('a range that starts before psalm 151 starts with it', () {
    expect(
      _written(
        [
          '\\id PSA\n\\c 1\n\\p\n\\v 1 a\n',
          r'''
\id PS2
\c 151
\p
\v 1 a\f + \fr 150:6-151:2 \ft A.\f*
\v 2 b
\v 3 c\f + \fr 151:2-152:1 \ft B.\f*
''',
        ],
        book: BookCatalog.numberOfCode('PSA')!,
        chapters: [151],
      ),
      {
        'A.': const FootnoteRange(151, 1, 151, 2),
        'B.': const FootnoteRange(151, 2, 151, 3),
      },
    );
  });

  test('psalm 151 cuts a range by its written verses', () {
    for (final (text, range) in const [
      // Кусок 0–1 держит первый стих.
      (
        r'''
\v 0-1 a
\v 2 b\f + \fr 151:1-2 \ft A.\f*
''',
        FootnoteRange(151, 1, 151, 2),
      ),
      // Кусок 1–4 заходит на стих 2 и пишется одним стихом 1.
      (
        r'''
\v 1-4 a\f + \fr 151:1-4 \ft A.\f*
\v 2 b
''',
        FootnoteRange(151, 1, 151, 2),
      ),
      (
        r'''
\v 1-4 a\f + \fr 150:6-151:4 \ft A.\f*
\v 2 b
''',
        FootnoteRange(151, 1, 151, 2),
      ),
      // Буква у края остаётся: сноска ровно к куску 2b–3.
      (
        r'''
\v 1-2a a
\v 2b-3 b\f + \fr 151:2b-3 \ft A.\f*
''',
        null,
      ),
      // Обрезанный край — без буквы.
      (
        r'''
\v 1a a
\v 1b-3 b\f + \fr 150:6b-151:3 \ft A.\f*
''',
        FootnoteRange(151, 1, 151, 3),
      ),
    ]) {
      expect(
        _written(
          ['\\id PSA\n\\c 1\n\\p\n\\v 1 a\n', '\\id PS2\n\\c 151\n\\p\n$text'],
          book: BookCatalog.numberOfCode('PSA')!,
          chapters: [151],
        ),
        {'A.': range},
        reason: text,
      );
    }
  });

  group('a module of USFM', () {
    test('keeps the ranges', () {
      expect(
        _written([
          r'''
\id GEN
\c 1
\p
\v 1 a
\v 2 b\f + \fr 1:1-2 \ft A.\f*
''',
        ]),
        {'A.': const FootnoteRange(1, 1, 1, 2)},
      );
    });

    test('has no range inside one merged verse', () {
      expect(
        _written([
          r'''
\id GEN
\c 1
\p
\v 3-4 a\f + \fr 1:3-4 \ft A.\f* b\f + \fr 1:4-5 \ft B.\f*
\v 5 c
''',
        ]),
        {'A.': null, 'B.': const FootnoteRange(1, 4, 1, 5)},
      );
    });

    test('keeps a range over a part and the merged verse beside it', () {
      expect(
        _written([
          r'''
\id GEN
\c 1
\p
\v 3a a\f + \fr 1:3a-4 \ft A.\f*
\v 3b-4 b
\v 5-6a c
\v 6b d\x + \xo 1:5-6b \xt B.\x*
''',
        ]),
        {
          'A.': const FootnoteRange(1, 3, 1, 4),
          'B.': const FootnoteRange(1, 5, 1, 6),
        },
      );
    });

    test('tells the parts of a verse at the ends of a range', () {
      expect(
        _written(
          [
            r'''
\id GEN
\c 1
\p
\v 3a a\f + \fr 1:3a-4 \ft 3a-4.\f*
\v 3b-4 b\f + \fr 1:3B-4 \ft 3b-4.\f* c\f + \fr 1:3-4 \ft 3-4.\f*
\v 5-6a d\x + \xo 1:5-6A \xt 5-6a.\x* e\f + \fr 1:5-6 \ft 5-6.\f*
\v 6b f\x + \xo 1:5-6B \xt 5-6b.\x*
\c 2
\p
\v 1-5 a
\v 6a b
\v 10b-14 c\f + \fr 2:6b-10b \ft 6b-10b.\f*
\v 6b-10a d\f + \fr 2:6b-10a \ft 6b-10a.\f* e\f + \fr 2:6-10a \ft 6-10a.\f*
\c 3
\p
\v 1 a
\v 2a-3b b\f + \fr 3:2-3 \ft one.\f*
''',
          ],
          chapters: [1, 2, 3],
        ),
        {
          '3a-4.': const FootnoteRange(1, 3, 1, 4),
          '3b-4.': null,
          '3-4.': const FootnoteRange(1, 3, 1, 4),
          '5-6a.': null,
          '5-6.': const FootnoteRange(1, 5, 1, 6),
          '5-6b.': const FootnoteRange(1, 5, 1, 6),
          '6b-10b.': const FootnoteRange(2, 6, 2, 10),
          '6b-10a.': null,
          '6-10a.': const FootnoteRange(2, 6, 2, 10),
          'one.': null,
        },
      );
    });

    test('keeps a range over a merged verse whose end is dropped', () {
      // Кусок 3–4 заходит на стих 4 и пишется одним стихом 3.
      expect(
        _written([
          r'''
\id GEN
\c 1
\p
\v 3-4 a\f + \fr 1:3-4 \ft A.\f*
\v 4 b
''',
        ]),
        {'A.': const FootnoteRange(1, 3, 1, 4)},
      );
    });

    test('has no range inside a merged verse after a dropped end', () {
      // Кусок 3–9 заходит на 5–6 и пишется стихом 3: отрывок 5–6 — в одном
      // куске.
      expect(
        _written([
          r'''
\id GEN
\c 1
\p
\v 3-9 a
\v 5-6 b\f + \fr 1:5-6 \ft A.\f*
''',
        ]),
        {'A.': null},
      );
    });

    test('keeps a range whose part of a verse is not in the text', () {
      expect(
        _written([
          r'''
\id GEN
\c 1
\p
\v 3a a
\v 3b-4a b\f + \fr 1:3b-4b \ft A.\f* c\f + \fr 1:3b-4a \ft B.\f*
\v 5b-6a d\f + \fr 1:5a-6a \ft C.\f* e\f + \fr 1:5b-6a \ft D.\f*
\v 6b f
''',
        ]),
        {
          'A.': const FootnoteRange(1, 3, 1, 4),
          'B.': null,
          'C.': const FootnoteRange(1, 5, 1, 6),
          'D.': null,
        },
      );
    });

    test('keeps a range whose last verse is not in the text', () {
      expect(
        _written([
          r'''
\id GEN
\c 1
\p
\v 3 a\f + \fr 1:3-4 \ft A.\f*
''',
        ]),
        {'A.': const FootnoteRange(1, 3, 1, 4)},
      );
    });

    test('starts a range cut by an addition with its whole first verse', () {
      expect(
        _written([
          '\\id DAN\n\\c 3\n\\p\n\\v 1 a\n',
          r'''
\id DAG
\c 3
\p
\v 23b a
\v 24a b
\v 24b-25 c\f + \fr 3:23b-25 \ft A.\f*
''',
        ], book: BookCatalog.numberOfCode('S3Y')!),
        {'A.': const FootnoteRange(1, 1, 1, 2)},
      );
    });

    test('has no range cut down to one merged verse of an addition', () {
      expect(
        _written([
          '\\id DAN\n\\c 3\n\\p\n\\v 1 a\n',
          r'''
\id DAG
\c 3
\p
\v 23 a
\v 24-25 b\f + \fr 3:23-25 \ft A.\f*
\v 26 c
''',
        ], book: BookCatalog.numberOfCode('S3Y')!),
        {'A.': null},
      );
    });

    test('keeps a range whose mark is in any of its chapters', () {
      const range = FootnoteRange(1, 1, 3, 2);
      expect(
        _written(
          [
            r'''
\id GEN
\c 1
\p
\v 1 a\f + \fr 1:1-3:2 \ft A.\f*
\c 2
\p
\v 1 b\f + \fr 1:1-3:2 \ft B.\f*
\c 3
\p
\v 1 c
\v 2 d\f + \fr 1:1-3:2 \ft C.\f*
''',
          ],
          chapters: [1, 2, 3],
        ),
        {'A.': range, 'B.': range, 'C.': range},
      );
    });

    test('has no range of a footnote in the introduction', () {
      expect(
        parseUsfm(r'''
\id GEN
\ip Intro\f + \fr 1:1-2 \ft A.\f*
\c 1
\p
\v 1 a
\v 2 b
''').notes.map((note) => note.range),
        everyElement(isNull),
      );
    });
  });
}
