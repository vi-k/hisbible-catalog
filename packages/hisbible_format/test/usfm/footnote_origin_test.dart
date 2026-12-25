import 'dart:convert';
import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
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

void main() {
  group('the place of a footnote', () {
    for (final (origin, range) in const [
      ('3:3-4', FootnoteRange(3, 3, 3, 4)),
      ('3:3–4:', FootnoteRange(3, 3, 3, 4)),
      ('3.3-4', FootnoteRange(3, 3, 3, 4)),
      ('3:3–4:2', FootnoteRange(3, 3, 4, 2)),
      ('3-4', FootnoteRange(3, 3, 3, 4)),
      ('3:3b-4a', FootnoteRange(3, 3, 3, 4)),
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

    test('inside one merged verse is not a range', () {
      const text =
          '\\id GEN\n\\c 1\n\\p\n\\v 3-4 a\\f + \\fr 1:3-4 \\ft A.\\f* '
          'b\\f + \\fr 1:4-5 \\ft B.\\f*\n\\v 5 c\n';
      final notes = parseUsfm(text).notes;
      expect(notes.map((note) => note.verse), [3, 3]);
      expect(notes.map((note) => note.range), [
        null,
        const FootnoteRange(1, 4, 1, 5),
      ]);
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

  test('a module of USFM keeps the ranges', () {
    final dir = Directory.systemTemp.createTempSync('footnote_origin');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/m.hb';
    writeUsfmModule(
      path,
      const ModuleMeta(
        type: ModuleType.bible,
        abbreviation: 'TST',
        name: 'Test',
        language: 'en',
        direction: WritingDirection.ltr,
      ),
      readUsfmBooks([
        _file(
          'a.usfm',
          '\\id GEN\n\\c 1\n\\p\n\\v 1 a\n'
              '\\v 2 b\\f + \\fr 1:1-2 \\ft A.\\f*\n',
        ),
      ]),
    );
    final module = BibleModule.open(path);
    addTearDown(module.close);
    expect(
      module.footnotes(10, 1).single.range,
      const FootnoteRange(1, 1, 1, 2),
    );
  });
}
