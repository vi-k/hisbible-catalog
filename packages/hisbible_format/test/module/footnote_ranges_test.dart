import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/testing.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const _passage = Footnote(
  1,
  680,
  3,
  4,
  FootnoteKind.note,
  'а',
  'К двум стихам.',
  range: FootnoteRange(3, 3, 3, 4),
);
const _single = Footnote(2, 680, 3, 4, FootnoteKind.note, 'б', 'К одному.');
const _crossing = Footnote(
  3,
  680,
  2,
  22,
  FootnoteKind.crossref,
  'в',
  'Через главу.',
  range: FootnoteRange(2, 22, 3, 2),
);

void main() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('footnote_ranges');
    path = '${dir.path}/module.hb';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  void write(List<Footnote> footnotes) => writeBibleFixture(
    path,
    books: const [FixtureBook(680, '2 Пет')],
    verses: const {
      (680, 2, 22): 'а',
      (680, 3, 1): 'б',
      (680, 3, 2): 'в',
      (680, 3, 3): 'г',
      (680, 3, 4): 'д',
    },
    footnotes: footnotes,
  );

  T read<T>(T Function(BibleModule module) body) {
    final module = BibleModule.open(path);
    try {
      return body(module);
    } finally {
      module.close();
    }
  }

  T raw<T>(T Function(Database db) body) {
    final db = sqlite3.open(path);
    try {
      return body(db);
    } finally {
      db.close();
    }
  }

  bool hasTable() => raw(
    (db) => db
        .select("SELECT 1 FROM sqlite_master WHERE name = 'footnote_ranges'")
        .isNotEmpty,
  );

  test('a footnote keeps the range of its verses', () {
    write(const [_single]);
    final plain = readModuleFormat(path);
    write(const [_passage, _single]);
    expect(checkModuleFile(path), isNull);
    // Номер формата от таблицы не меняется: старые программы читают файл.
    expect(readModuleFormat(path), plain);
    expect(read((m) => m.footnotes(680, 3)), const [_passage, _single]);
  });

  test('a module without ranges has no table', () {
    write(const [_single]);
    expect(hasTable(), isFalse);
    expect(read((m) => m.footnotes(680, 3)), const [_single]);
    expect(read((m) => m.footnotesReaching(680, 3)), isEmpty);
  });

  test('a footnote of another chapter reaches this one', () {
    write(const [_passage, _crossing]);
    expect(read((m) => m.footnotesReaching(680, 3)), const [_crossing]);
    expect(read((m) => m.footnotesReaching(680, 2)), isEmpty);
    expect(read((m) => m.footnotesReaching(680, 4)), isEmpty);
    expect(read((m) => m.footnotes(680, 2)), const [_crossing]);
  });

  test('a range that ends before or at its start is not written', () {
    write(const [
      Footnote(
        1,
        680,
        3,
        4,
        FootnoteKind.note,
        'а',
        'т',
        range: FootnoteRange(3, 4, 3, 4),
      ),
      Footnote(
        2,
        680,
        3,
        4,
        FootnoteKind.note,
        'б',
        'т',
        range: FootnoteRange(3, 4, 2, 8),
      ),
    ]);
    expect(hasTable(), isFalse);
    // Сами сноски остаются.
    const plain = [
      Footnote(1, 680, 3, 4, FootnoteKind.note, 'а', 'т'),
      Footnote(2, 680, 3, 4, FootnoteKind.note, 'б', 'т'),
    ];
    expect(read((m) => m.footnotes(680, 3)), plain);
  });

  test('replaceFootnotes does not write a bad range', () {
    write(const [_passage]);
    replaceFootnotes(path, const [
      Footnote(
        1,
        680,
        3,
        4,
        FootnoteKind.note,
        'а',
        'т',
        range: FootnoteRange(3, 4, 2, 8),
      ),
    ]);
    expect(raw((db) => db.select('SELECT id FROM footnote_ranges')), isEmpty);
    expect(read((m) => m.footnotes(680, 3)), const [
      Footnote(1, 680, 3, 4, FootnoteKind.note, 'а', 'т'),
    ]);
  });

  test('replaceFootnotes with plain footnotes drops the old ranges', () {
    write(const [_passage, _crossing]);
    replaceFootnotes(path, const [_single]);
    expect(raw((db) => db.select('SELECT id FROM footnote_ranges')), isEmpty);
    expect(read((m) => m.footnotes(680, 3)), const [_single]);
  });

  test('a footnote reaches every chapter of its range but its own', () {
    const long = Footnote(
      1,
      680,
      2,
      1,
      FootnoteKind.note,
      'а',
      'Через три главы.',
      range: FootnoteRange(1, 5, 3, 2),
    );
    writeBibleFixture(
      path,
      books: const [FixtureBook(680, '2 Пет'), FixtureBook(690, '1 Ин')],
      verses: const {
        (680, 1, 5): 'а',
        (680, 2, 1): 'б',
        (680, 3, 2): 'в',
        (690, 1, 1): 'г',
      },
      footnotes: const [long],
    );
    expect(read((m) => m.footnotesReaching(680, 1)), const [long]);
    expect(read((m) => m.footnotesReaching(680, 2)), isEmpty);
    expect(read((m) => m.footnotesReaching(680, 3)), const [long]);
    expect(read((m) => m.footnotesReaching(680, 4)), isEmpty);
    // Другая книга с той же главой.
    expect(read((m) => m.footnotesReaching(690, 1)), isEmpty);
    expect(read((m) => m.footnotesReaching(690, 3)), isEmpty);
  });

  test('a row of the file that ends in an earlier chapter is no range', () {
    write(const [_passage]);
    raw(
      (db) => db.execute(
        'UPDATE footnote_ranges SET chapter_end = 2, verse_end = 9',
      ),
    );
    expect(read((m) => m.footnotes(680, 3)).single.range, isNull);
  });

  test('a table with a text key is not read', () {
    write(const [_passage, _crossing]);
    // Ключи '1' и '01' разные, а номер сноски у них один.
    raw((db) {
      db
        ..execute('ALTER TABLE footnote_ranges RENAME TO old')
        ..execute(
          'CREATE TABLE footnote_ranges (id TEXT PRIMARY KEY, chapter INT, '
          'verse INT, chapter_end INT, verse_end INT, text TEXT)',
        )
        ..execute('INSERT INTO footnote_ranges SELECT * FROM old')
        ..execute(
          "INSERT INTO footnote_ranges SELECT '0' || id, chapter, verse, "
          'chapter_end, verse_end, text FROM old',
        )
        ..execute('DROP TABLE old');
    });
    expect(checkModuleFile(path), isNull);
    expect(read((m) => m.footnotes(680, 3)).single.range, isNull);
    expect(read((m) => m.footnotesReaching(680, 3)), isEmpty);
  });

  test('replaceFootnotes replaces a table that is not read', () {
    for (final footnotes in const [
      [_passage, _crossing],
      [_single],
    ]) {
      write(const [_passage]);
      raw((db) {
        db
          ..execute('CREATE TABLE copy AS SELECT * FROM footnote_ranges')
          ..execute('DROP TABLE footnote_ranges')
          ..execute('ALTER TABLE copy RENAME TO footnote_ranges');
      });
      replaceFootnotes(path, footnotes);
      expect(checkModuleFile(path), isNull);
      expect(hasTable(), footnotes.length > 1);
      expect(
        read((m) => [...m.footnotes(680, 2), ...m.footnotes(680, 3)]),
        unorderedEquals(footnotes),
      );
    }
  });

  test('a table with two rows of one footnote is not read', () {
    write(const [_passage, _crossing]);
    raw((db) {
      db
        ..execute('CREATE TABLE copy AS SELECT * FROM footnote_ranges')
        ..execute('DROP TABLE footnote_ranges')
        ..execute('ALTER TABLE copy RENAME TO footnote_ranges')
        ..execute(
          'INSERT INTO footnote_ranges SELECT id, 1, 1, 3, 9, text '
          'FROM footnote_ranges',
        );
    });
    expect(checkModuleFile(path), isNull);
    expect(read((m) => m.footnotes(680, 3)).single.range, isNull);
    expect(read((m) => m.footnotes(680, 2)).single.range, isNull);
    expect(read((m) => m.footnotesReaching(680, 3)), isEmpty);
  });

  test('a bad row of the file leaves a plain footnote', () {
    write(const [_passage, _crossing]);
    raw((db) {
      db
        ..execute('UPDATE footnote_ranges SET verse_end = 2 WHERE id = 1')
        ..execute("UPDATE footnote_ranges SET verse = 'x' WHERE id = 3");
    });
    expect(read((m) => m.footnotes(680, 3)).single.range, isNull);
    expect(read((m) => m.footnotes(680, 2)).single.range, isNull);
    expect(read((m) => m.footnotesReaching(680, 3)), isEmpty);
  });

  test('footnotes replaced by an older app do not take the old ranges', () {
    write(const [_passage, _crossing]);
    // Так заменяет сноски пакет до footnote_ranges: таблицы он не знает.
    raw((db) {
      db
        ..execute('DELETE FROM footnotes')
        ..execute(
          "INSERT INTO footnotes VALUES (1, '2PE', 3, 4, 'note', 'а', 'Своя')",
        )
        ..execute(
          "INSERT INTO footnotes VALUES (3, '2PE', 2, 22, 'note', 'в', 'Она')",
        );
    });
    expect(read((m) => m.footnotes(680, 3)).single.range, isNull);
    expect(read((m) => m.footnotesReaching(680, 3)), isEmpty);
  });

  test('replaceFootnotes replaces the ranges too', () {
    write(const [_passage, _crossing]);
    const other = Footnote(
      1,
      680,
      3,
      1,
      FootnoteKind.note,
      'а',
      'Другая.',
      range: FootnoteRange(3, 1, 3, 2),
    );
    replaceFootnotes(path, const [other, _single]);
    expect(read((m) => m.footnotes(680, 3)), const [other, _single]);
    expect(read((m) => m.footnotesReaching(680, 3)), isEmpty);
    expect(raw((db) => db.select('SELECT id FROM footnote_ranges')).length, 1);

    write(const [_single]);
    replaceFootnotes(path, const [_passage]);
    expect(read((m) => m.footnotes(680, 3)), const [_passage]);
  });

  test('the table without a column is refused', () {
    write(const [_single]);
    raw(
      (db) =>
          db.execute('CREATE TABLE footnote_ranges (id INTEGER, verse INT)'),
    );
    expect(checkModuleFile(path), isA<MissingColumn>());
  });
}
