import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:catalog_builder/catalog_builder.dart';
import 'package:crypto/crypto.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('catalog_builder_test');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  File zip(Map<String, String> files) {
    final archive = Archive();
    for (final MapEntry(:key, :value) in files.entries) {
      archive.addFile(ArchiveFile.string(key, value));
    }

    return File(p.join(dir.path, 'test_usfm.zip'))
      ..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
  }

  String out() => p.join(dir.path, 'out', 'test.hb');

  Built built(BuildOutcome outcome) => switch (outcome) {
    Built() => outcome,
    BuildFailed(:final reasons) => fail('build failed: $reasons'),
  };

  BuildOutcome build(
    EbibleTranslation t,
    File usfmZip, {
    Overrides overrides = const Overrides(),
  }) => buildModule(
    t,
    usfmZip,
    out(),
    overrides: overrides,
    now: DateTime.utc(2026, 10, 26),
  );

  test('builds a module', () {
    final outcome = build(
      _translation(ot: 31 + 26, nt: 112),
      zip({
        '02-GENtest.usfm': _usfm(
          'GEN',
          [31],
          fields:
              '\\h Genesis\n\\toc1 The First Book of Moses\n'
              '\\toc2 Genesis\n\\toc3 Gen\n\\cl Chapter\n',
          texts: {(1, 1): r'In the beginning\f + \ft First note.\f*'},
        ),
        '20-PSAtest.SFM': _usfm(
          'PSA',
          [6, 12, 8],
          fields: '\\h Psalms\n\\toc2 Psalms\n\\toc3 Ps\n',
          chapterStart: {3: '\\d A Psalm of David.\n'},
        ),
        '44-JHNtest.usfm': _usfm(
          'JHN',
          [51, 25, 36],
          fields: '\\h John\n\\toc2 John\n\\toc3 Jn\n',
          texts: {(3, 16): r'For God so loved\f + \ft Second note.\f*'},
        ),
        'copr.htm':
            '<p><a href="http://creativecommons.org/licenses/by-sa/4.0/"> '
            'CC BY-SA 4.0</a></p>',
        'keys.asc': 'not a book',
      }),
      overrides: Overrides.parse('{"abbreviations": {"eng-test": "TST"}}'),
    );

    final module = built(outcome);
    expect(module.path, out());
    final bytes = File(out()).readAsBytesSync();
    expect(module.size, bytes.length);
    expect(module.sha256, sha256.convert(bytes).toString());
    expect(module.books, (ot: 2, nt: 1, dc: 0));
    expect(module.warnings, isEmpty);

    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    final meta = bible.meta;
    expect(meta, module.meta);
    expect(meta.abbreviation, 'TST');
    expect(meta.name, 'Test Bible');
    expect(meta.description, 'A Bible for tests');
    expect(meta.language, 'en');
    expect(meta.direction, WritingDirection.ltr);
    expect(meta.script, 'Latn');
    expect(meta.license, 'CC-BY-SA-4.0');
    expect(meta.copyright, '© 2026 Tests');
    expect(meta.source, 'ebible:eng-test');
    expect(meta.sourceUrl, 'http://ebible.org/eng-test/');
    expect(meta.version, '2026-09-26');
    expect(meta.created, '2026-10-26');
    expect(meta.catalog, 'hisbible');
    expect(meta.catalogId, 'eng-test');
    expect(meta.chapterWord, 'Chapter');
    expect(meta.generator, 'catalog_builder $builderVersion');

    expect([for (final b in bible.books) b.code], ['GEN', 'PSA', 'JHN']);
    expect([for (final b in bible.books) b.shortName], ['Gen', 'Ps', 'Jn']);
    expect(
      [for (final b in bible.books) b.longName],
      ['Genesis', 'Psalms', 'John'],
    );
    expect(
      [for (final b in bible.books) b.title],
      ['The First Book of Moses', null, null],
    );
    expect([
      for (final b in bible.books) b.scheme,
    ], everyElement(VerseScheme.eng));

    final title = bible.headings(230, 3).single;
    expect(
      (title.verse, title.kind, title.text),
      (1, HeadingKind.title, 'A Psalm of David.'),
    );

    expect(bible.footnotes(10, 1).single.id, 1);
    final second = bible.footnotes(500, 3).single;
    expect((second.id, second.verse, second.text), (2, 16, 'Second note.'));
    expect(bible.chapter(500, 3)[15].text, contains('<f id="2"'));
  });

  test('the generator version is the package version', () async {
    final library = await Isolate.resolvePackageUri(
      Uri.parse('package:catalog_builder/catalog_builder.dart'),
    );
    final pubspec = File(
      p.join(p.dirname(p.dirname(library!.toFilePath())), 'pubspec.yaml'),
    ).readAsStringSync();
    expect(pubspec, contains('\nversion: $builderVersion\n'));
  });

  test('names fall back to the header and the catalog', () {
    final outcome = build(
      _translation(language: 'spa', nt: 25 + 25),
      zip({
        'MAT.usfm': _usfm('MAT', [25], fields: '\\h Matthew\n'),
        'MRK.usfm': _usfm('MRK', [25]),
      }),
    );

    built(outcome);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    final mark = BookCatalog.byNumber(480)!;
    expect(
      [for (final b in bible.books) (b.shortName, b.longName, b.title)],
      [('Matthew', 'Matthew', null), (mark.enShort, mark.enLong, null)],
    );
    expect(bible.meta.abbreviation, 'eng-test');
    expect(bible.meta.chapterWord, isNull);
  });

  test('russian order for ru', () {
    final outcome = build(
      _translation(language: 'rus', nt: 32 + 26 + 27),
      zip({
        '75-ROMtest.usfm': _usfm('ROM', [32]),
        '74-ACTtest.usfm': _usfm('ACT', [26]),
        '90-JAStest.usfm': _usfm('JAS', [27]),
      }),
    );

    built(outcome);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.meta.language, 'ru');
    expect([for (final b in bible.books) b.code], ['ACT', 'JAS', 'ROM']);
  });

  test('a book scheme from overrides beats the detected one', () {
    final outcome = build(
      _translation(nt: 32 + 26),
      zip({
        '75-ROMtest.usfm': _usfm('ROM', [32]),
        '74-ACTtest.usfm': _usfm('ACT', [26]),
      }),
      overrides: Overrides.parse(
        '{"schemes": {"eng-test": {"ACT": "org"}, "other": {"ROM": "rso"}}}',
      ),
    );

    built(outcome);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.schemes.of(510), VerseScheme.org);
    expect(bible.schemes.of(520), VerseScheme.eng);
  });

  test('overrides with an unknown book or scheme do not parse', () {
    for (final json in [
      '{"schemes": {"eng-test": {"XYZ": "org"}}}',
      '{"schemes": {"eng-test": {"TOB": "kjv"}}}',
      '{"schemes": {"eng-test": ["TOB"]}}',
      '{"schemes": []}',
    ]) {
      expect(() => Overrides.parse(json), throwsFormatException, reason: json);
    }
    expect(Overrides.parse('{"schemes": {"grclxx": {"TOB": "lxx"}}}').schemes, {
      'grclxx': {170: VerseScheme.lxx},
    });
  });

  // Как в `grclxx`: Ездра под кодом 3 Ездры, 4 Маккавейская — под 2-й.
  Map<String, String> septuagint() => {
    '17-NEHtest.usfm': _usfm('NEH', [11]),
    '53-2MAtest.usfm': _usfm('2MA', [35, 24], fields: '\\h Maccabees IV\n'),
    '57-3MAtest.usfm': _usfm('3MA', [29]),
    '58-2EStest.usfm': _usfm(
      '2ES',
      [11, 70],
      fields: '\\h Esdras II\n',
      texts: {(1, 1): r'In the first year of Cyrus\f + \ft A note.\f*'},
    ),
  };

  const recoded =
      '{"books": {"eng-test": {"2ES": "EZR", "2MA": "4MA"}, '
      '"other": {"NEH": "EZR"}}}';

  test('a book under a wrong code becomes the book from overrides', () {
    final outcome = build(
      _translation(ot: 11, dc: 81 + 59 + 29),
      zip(septuagint()),
      overrides: Overrides.parse(recoded),
    );

    final module = built(outcome);
    expect(module.books, (ot: 2, nt: 0, dc: 2));
    expect(module.warnings, isEmpty);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    // Место в списке книг — тоже настоящей книги.
    expect([for (final b in bible.books) b.code], ['EZR', 'NEH', '3MA', '4MA']);
    // Название остаётся своим.
    expect(bible.books.first.longName, 'Esdras II');
    final ezra = BookCatalog.numberOfCode('EZR')!;
    expect(bible.chapter(ezra, 2), hasLength(70));
    expect(bible.footnotes(ezra, 1), hasLength(1));
  });

  test('books from overrides may trade their codes', () {
    final outcome = build(
      _translation(ot: 11, dc: 29),
      zip({
        'EZR.usfm': _usfm('EZR', [11]),
        '2ES.usfm': _usfm('2ES', [29]),
      }),
      overrides: Overrides.parse(
        '{"books": {"eng-test": {"2ES": "EZR", "EZR": "2ES"}}}',
      ),
    );

    built(outcome);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.chapter(BookCatalog.numberOfCode('EZR')!, 1), hasLength(29));
    expect(bible.chapter(BookCatalog.numberOfCode('2ES')!, 1), hasLength(11));
  });

  test('a book from overrides never replaces a book of the source', () {
    final outcome = build(
      _translation(ot: 11 + 10, dc: 81 + 59 + 29),
      zip({
        ...septuagint(),
        '16-EZRtest.usfm': _usfm('EZR', [10]),
      }),
      overrides: Overrides.parse(recoded),
    );

    expect(
      outcome,
      isA<BuildFailed>().having((f) => f.reasons, 'reasons', [
        allOf(contains('2ES'), contains('EZR')),
      ]),
    );
    expect(File(out()).existsSync(), isFalse);
  });

  test('a book from overrides that the source lacks is reported', () {
    final outcome = build(
      _translation(ot: 11 + 81, dc: 59 + 29),
      zip({
        for (final MapEntry(:key, :value) in septuagint().entries)
          key: value.replaceFirst(r'\id 2ES', r'\id EZR'),
      }),
      overrides: Overrides.parse(recoded),
    );

    final module = built(outcome);
    expect(module.books, (ot: 2, nt: 0, dc: 2));
    expect(module.warnings, [contains('2ES')]);
  });

  test('overrides with a wrong book code do not parse', () {
    for (final json in [
      '{"books": []}',
      '{"books": {"eng-test": ["2ES"]}}',
      '{"books": {"eng-test": {"2ES": 1}}}',
      '{"books": {"eng-test": {"2ES": "XYZ"}}}',
      '{"books": {"eng-test": {"XYZ": "EZR"}}}',
      // Две книги в одну и книга другого Завета.
      '{"books": {"eng-test": {"2ES": "EZR", "1ES": "EZR"}}}',
      '{"books": {"eng-test": {"2ES": "MAT"}}}',
    ]) {
      expect(() => Overrides.parse(json), throwsFormatException, reason: json);
    }
  });

  test('the Greek Septuagint has Ezra and 4 Maccabees under their codes', () {
    final overrides = Overrides.parse(
      File('../../overrides.json').readAsStringSync(),
    );
    int number(String code) => BookCatalog.numberOfCode(code)!;
    expect(overrides.books['grclxx'], {
      number('2ES'): number('EZR'),
      number('2MA'): number('4MA'),
    });
  });

  group('fixes of the source', () {
    // Глава, где второй стих набран номером в тексте первого, а четвёртый
    // подписан буквой, и такая же глава рядом.
    final source = {
      '02-GENtest.usfm':
          '\\id GEN\n\\h Genesis\n'
          '\\c 1\n\\p\n\\v 1 One. 2 Two.\n\\v 3 Three.\n\\v 3a Four.\n'
          '\\c 2\n\\p\n\\v 1 One. 2 Two.\n\\v 3 Three.\n\\v 3a Four.\n',
      '03-EXOtest.usfm':
          '\\id EXO\n\\h Exodus\n\\c 1\n\\p\n\\v 1 One. 2 Two.\n',
    };

    ({List<String> warnings, List<(int, int?, String)> verses}) read(
      String fixes, {
      int chapter = 1,
    }) {
      final module = built(
        build(
          _translation(ot: 7),
          zip(source),
          overrides: Overrides.parse('{"fixes": {"eng-test": $fixes}}'),
        ),
      );
      final bible = BibleModule.open(out());
      addTearDown(bible.close);

      return (
        warnings: module.warnings,
        verses: [
          for (final verse in bible.chapter(
            BookCatalog.numberOfCode('GEN')!,
            chapter,
          ))
            (verse.verse, verse.verseEnd, verse.text),
        ],
      );
    }

    test('give a verse its number', () {
      const fixes =
          r'{"GEN 1": [["\\v 1 ", "\\v 1-2 "], ["\\v 3a ", "\\v 4 "]]}';
      final fixed = read(fixes);
      expect(fixed.warnings, isEmpty);
      expect(fixed.verses, [
        (1, 2, 'One. 2 Two.'),
        (3, null, 'Three.'),
        (4, null, 'Four.'),
      ]);
      // Соседняя глава с тем же текстом не меняется.
      expect(read(fixes, chapter: 2).verses.map((verse) => verse.$1), [
        1,
        3,
        3,
      ]);
    });

    test('move the end of a chapter whole or not at all', () {
      String moving(String verse) =>
          '{"GEN 1-2": [["$verse\\n\\\\c 2\\n\\\\p\\n\\\\v 1 One.", '
          r'"\\c 2\n\\p\n\\v 1 Four.\n\\v 2 One."]]}';
      final fixes = moving(r'\\v 3a Four.');
      final first = read(fixes);
      expect(first.warnings, isEmpty);
      expect(first.verses.map((verse) => verse.$1), [1, 3]);
      expect(read(fixes, chapter: 2).verses.take(2), [
        (1, null, 'Four.'),
        (2, null, 'One. 2 Two.'),
      ]);

      // Сменился конец главы — обе остаются прежними.
      final changed = moving(r'\\v 4 Four.');
      expect(read(changed).warnings, [
        allOf(contains('GEN 1-2 has '), endsWith(' 0 times')),
      ]);
      for (final chapter in [1, 2]) {
        expect(
          read(changed, chapter: chapter).verses,
          read('{}', chapter: chapter).verses,
        );
      }
    });

    test('of the catalog leave the end of a chapter in one piece', () {
      final overrides = Overrides.parse(
        File('../../overrides.json').readAsStringSync(),
      );
      for (final MapEntry(key: id, value: fixes) in overrides.fixes.entries) {
        for (final MapEntry(key: place, value: pairs) in fixes.entries) {
          for (final (:from, :to) in pairs) {
            expect(
              r'\c '.allMatches(to).length,
              r'\c '.allMatches(from).length,
              reason: '$id $place: $from',
            );
          }
        }
      }
    });

    test('that the source has no place for are reported', () {
      final kept = read('{}').verses;
      for (final (fixes, warning) in [
        (r'{"GEN 1": [["\\v 9 ", "\\v 8 "]]}', r'GEN 1 has "\v 9 " 0 times'),
        (r'{"GEN 1": [["\\v ", "\\v 8 "]]}', r'GEN 1 has "\v " 3 times'),
        (r'{"GEN 5": [["\\v 1 ", "\\v 2 "]]}', 'no GEN 5'),
        (r'{"LEV 1": [["\\v 1 ", "\\v 2 "]]}', 'no LEV 1'),
        (r'{"GEN 2-3": [["\\v 1 ", "\\v 2 "]]}', 'no GEN 2-3'),
      ]) {
        final module = read(fixes);
        expect(module.warnings, [endsWith(warning)], reason: fixes);
        expect(module.verses, kept, reason: fixes);
      }
    });

    test('with a wrong form do not parse', () {
      for (final fixes in [
        '[]',
        '{"eng-test": []}',
        '{"eng-test": {"GEN": [["a", "b"]]}}',
        '{"eng-test": {"XYZ 1": [["a", "b"]]}}',
        '{"eng-test": {"GEN 1": []}}',
        '{"eng-test": {"GEN 2-1": [["a", "b"]]}}',
        '{"eng-test": {"GEN 1-1": [["a", "b"]]}}',
        '{"eng-test": {"GEN 1": ["a", "b"]}}',
        '{"eng-test": {"GEN 1": [["a"]]}}',
        '{"eng-test": {"GEN 1": [["", "b"]]}}',
        '{"eng-test": {"GEN 1": [["a", "a"]]}}',
      ]) {
        expect(
          () => Overrides.parse('{"fixes": $fixes}'),
          throwsFormatException,
          reason: fixes,
        );
      }
    });
  });

  test('a copyright line from overrides leaves the license alone', () {
    ModuleMeta meta(Overrides overrides) {
      final outcome = build(
        _translation(ot: 3, copyright: 'public domain'),
        zip({
          '02-GENtest.usfm': _usfm('GEN', [3]),
          'copr.htm': '<p>Public Domain</p>',
        }),
        overrides: overrides,
      );

      return built(outcome).meta;
    }

    // Лицензию решает строка eBible.org, а не эта.
    const line = 'Crown rights in the United Kingdom.';
    final plain = meta(const Overrides());
    final noted = meta(
      Overrides.parse(
        '{"copyrights": {"eng-test": "$line", "other": "All rights reserved"}}',
      ),
    );
    expect(plain.copyright, 'public domain');
    expect(noted.copyright, line);
    expect(plain.license, 'PD');
    expect(noted.license, 'PD');
  });

  test('overrides with a copyright that is not a line do not parse', () {
    for (final json in [
      '{"copyrights": []}',
      '{"copyrights": {"eng-test": 1}}',
      '{"copyrights": {"eng-test": " "}}',
    ]) {
      expect(() => Overrides.parse(json), throwsFormatException, reason: json);
    }
  });

  test('the King James modules tell of the Crown rights', () {
    final overrides = Overrides.parse(
      File('../../overrides.json').readAsStringSync(),
    );
    for (final id in ['eng-kjv', 'eng-kjv2006', 'engkjvcpb']) {
      expect(overrides.copyrights[id], contains('United Kingdom'), reason: id);
    }
  });

  test('other languages go by book number', () {
    final outcome = build(
      _translation(nt: 32 + 26 + 27),
      zip({
        '90-JAStest.usfm': _usfm('JAS', [27]),
        '75-ROMtest.usfm': _usfm('ROM', [32]),
        '74-ACTtest.usfm': _usfm('ACT', [26]),
      }),
    );

    built(outcome);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect([for (final b in bible.books) b.code], ['ACT', 'ROM', 'JAS']);
  });

  test('skips books without a number', () {
    final outcome = build(
      _translation(ot: 31),
      zip({
        'GEN.usfm': _usfm('GEN', [31]),
        'ZZZ.usfm': _usfm('ZZZ', [10]),
      }),
    );

    final module = built(outcome);
    expect(module.warnings, [contains('ZZZ')]);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect([for (final b in bible.books) b.code], ['GEN']);
  });

  test('verses of a skipped book are not expected', () {
    final outcome = build(
      _translation(ot: 31, dc: 32),
      zip({
        'GEN.usfm': _usfm('GEN', [31]),
        'TOB.usfm': _usfm('TOB', [22]),
        'XXA.usfm': _usfm('XXA', [10]),
      }),
    );

    // `XXA` — книга без стихов: её стихи выбрасываются, а текста нет.
    expect(built(outcome).warnings, [
      'XXA: verses dropped: 10',
      'XXA: no text in XXA.usfm, skipped',
    ]);
  });

  test('articles and links of the preface are in the warnings', () {
    final outcome = build(
      _translation(ot: 31),
      zip({
        'GEN.usfm': _usfm('GEN', [31], fields: '\\h Genesis\n'),
        'GLO.usfm':
            '\\id GLO\n\\h Glossary\n'
            '\\p See \\xt Genesis 1:2\\xt*; \\xt 1:3\\xt*.\n',
      }),
    );

    expect(built(outcome).warnings, [
      'GLO: preface articles from GLO.usfm: 1',
      'preface links: 1',
    ]);
  });

  test('Greek Daniel and psalm 151 count in the Old Testament', () {
    // eBible считает их неканоническими, модуль держит в Данииле
    // и Псалтири.
    final outcome = build(
      _translation(ot: 37, dc: 17),
      zip({
        'GEN.usfm': _usfm('GEN', [31]),
        'PSA.usfm': _usfm('PSA', [6]),
        'DAG.usfm': _usfm('DAG', [10]),
        'PS2.usfm': _usfm('PS2', [7]),
      }),
    );

    expect(built(outcome).warnings, [
      'DAG: read as DAN',
      'PS2: read as PSA 151',
    ]);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect([for (final b in bible.books) b.code], ['GEN', 'PSA', 'DAN']);
  });

  test('russian and english books without an abbreviation take ours', () {
    String shortName(String language, String fields) {
      final outcome = build(
        _translation(language: language, ot: 3),
        zip({
          'GEN.usfm': _usfm('GEN', [3], fields: fields),
        }),
      );
      built(outcome);
      final bible = BibleModule.open(out());
      try {
        return bible.book(10)!.shortName;
      } finally {
        bible.close();
      }
    }

    expect(shortName('rus', '\\h Бытие\n'), 'Быт');
    expect(shortName('rus', '\\h Бытие\n\\toc3 Бытие\n'), 'Быт');
    expect(shortName('rus', '\\h Бытие\n\\toc3 БЫТИЕ\n'), 'Быт');
    expect(shortName('eng', '\\h Genesis\n\\toc2 Genesis\n'), 'Gen');
    expect(shortName('eng', '\\h Genesis\n\\toc3 Gn\n'), 'Gn');
    expect(shortName('spa', '\\h Génesis\n'), 'Génesis');
  });

  test('dropped text and unknown markers are warnings', () {
    final outcome = build(
      _translation(ot: 31),
      zip({
        'GEN.usfm': _usfm(
          'GEN',
          [31],
          texts: {(1, 2): r'Two \zz odd\zz*'},
          chapterStart: {1: 'Lost text\n'},
        ),
      }),
    );

    expect(built(outcome).warnings, [
      'GEN: dropped fragments: 1',
      'GEN: unknown markers: zz',
    ]);
  });

  test('xt places become links to the books of the module', () {
    final outcome = build(
      _translation(ot: 56, nt: 112),
      zip({
        'GEN.usfm': _usfm(
          'GEN',
          [31, 25],
          fields: '\\toc3 Gen\n',
          texts: {
            (1, 1):
                r'In\x - \xo 1:1 \xt Jn 3:16; Gen 1:5; Jn 3:99; Xyz 1:1\xt*\x*',
            (1, 2): r'Two\x - \xo 1:2 \xt see|link-href="JHN 1:1"\xt*\x*',
            (1, 3): r'Three\x - \xo 1:3 \xt Gen 1:1-2:4\xt*\x*',
          },
        ),
        'JHN.usfm': _usfm('JHN', [51, 25, 36], fields: '\\toc3 Jn\n'),
      }),
    );

    final module = built(outcome);
    expect((module.xtLinked, module.xtByHref, module.xtUnresolved), (3, 1, 0));
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(
      [for (final f in bible.footnotes(10, 1)) f.text],
      [
        [
          '<x r="JHN.3.16">Jn 3:16</x>',
          '<x r="GEN.1.5">Gen 1:5</x>',
          'Jn 3:99',
          'Xyz 1:1',
        ].join('; '),
        '<x r="JHN.1.1">see</x>',
        '<x r="GEN.1.1-GEN.2.4">Gen 1:1-2:4</x>',
      ],
    );
  });

  test('a repeated verse keeps the first copy', () {
    final outcome = build(
      _translation(ot: 2),
      zip({
        'GEN.usfm':
            '\\id GEN\n\\c 1\n\\s First\n\\v 1 One\n\\s Second\n'
            r'\v 2 Two\f + \ft Kept.\f*'
            '\n\\s Again\n'
            r'\v 1 Again\f + \ft Lost.\f*',
      }),
    );

    expect(built(outcome).warnings, ['GEN 1:1: repeated verse, skipped']);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(
      [for (final v in bible.chapter(10, 1)) v.text],
      ['One', 'Two<f id="1" c="a"/>'],
    );
    expect(
      [for (final h in bible.headings(10, 1)) (h.verse, h.text)],
      [(1, 'First'), (2, 'Second')],
    );
    expect([for (final f in bible.footnotes(10, 1)) f.text], ['Kept.']);
  });

  test('merged verses that reach the next verse or run far are one verse', () {
    final outcome = build(
      _translation(ot: 4),
      zip({
        'GEN.usfm':
            '\\id GEN\n\\c 1\n\\p\n\\v 1-3 One\n\\v 2 Two\n\\v 3-4 Three\n'
            '\\c 2\n\\p\n\\v 1-250 Long\n',
      }),
    );

    expect(built(outcome).warnings, [
      'GEN 1:1-3: reaches verse 2, written as one verse',
      'GEN 2:1-250: more than $maxVerseEndSpan verses, written as one verse',
    ]);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.chapter(10, 1), const [
      Verse(1, 'One'),
      Verse(2, 'Two'),
      Verse(3, 'Three', verseEnd: 4),
    ]);
    expect(bible.chapter(10, 2), const [Verse(1, 'Long')]);
  });

  test('verses above 1000 and chapters above 200 are skipped', () {
    final outcome = build(
      _translation(ot: 2),
      zip({
        'GEN.usfm':
            '\\id GEN\n\\c 1\n\\p\n\\v 1 One\n\\v 1000 Last\n'
            '\\s Lost heading\n'
            r'\v 1001 Too far\f + \ft Lost note.\f*'
            '\n\\c 201\n\\s Lost too\n\\p\n\\v 1 Too many chapters\n',
      }),
    );

    // Глава в 1000 стихов не совпала ни с одной схемой: и это предупреждение.
    expect(built(outcome).warnings, [
      'GEN 1:1001: verse above $maxVerseNumber, skipped',
      'GEN 201:1: chapter above $maxChapterNumber, skipped',
      startsWith('GEN: numbering scheme eng is doubtful'),
    ]);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.chapter(10, 1), const [Verse(1, 'One'), Verse(1000, 'Last')]);
    expect(bible.chapter(10, 201), isEmpty);
    expect(bible.headings(10, 1), isEmpty);
    expect(bible.headings(10, 201), isEmpty);
    expect(bible.footnotes(10, 1), isEmpty);
  });

  test('public domain needs both copr.htm and the Copyright column', () {
    String license(String copyright) {
      final outcome = build(
        _translation(ot: 3, copyright: copyright),
        zip({
          'GEN.usfm': _usfm('GEN', [3]),
          'copr.htm': '<p>This Bible is in the Public Domain.</p>',
        }),
      );

      return built(outcome).meta.license;
    }

    expect(license('Public Domain'), 'PD');
    expect(license('© 2026 Tests'), 'redistributable');
  });

  test('an empty copy of a book does not hide the full one', () {
    final outcome = build(
      _translation(ot: 31),
      zip({
        'A-GEN.usfm': '\\id GEN\n',
        'B-GEN.usfm': _usfm('GEN', [31]),
      }),
    );

    expect(built(outcome).warnings, ['GEN: no verses in A-GEN.usfm, skipped']);
    final bible = BibleModule.open(out());
    addTearDown(bible.close);
    expect(bible.book(10)!.chapters, [1]);
  });

  test('fails validation on missing verses', () {
    final outcome = build(
      _translation(ot: 100),
      zip({
        'GEN.usfm': _usfm('GEN', [30]),
      }),
    );

    expect(outcome, isA<BuildFailed>());
    expect((outcome as BuildFailed).reasons, [
      contains('Old Testament: 30 verses, OTverses 100'),
    ]);
    expect(File(out()).existsSync(), isFalse);
    expect(Directory(p.dirname(out())).listSync(), isEmpty);
  });

  test('fails without books', () {
    final outcome = build(_translation(), zip({'copr.htm': 'Public Domain'}));

    expect(outcome, isA<BuildFailed>());
    expect(File(out()).existsSync(), isFalse);
  });

  test('fails on a broken zip entry', () {
    final file = zip({
      'GEN.usfm': _usfm('GEN', [31]),
    });
    final bytes = Uint8List.fromList(file.readAsBytesSync());
    // Сжатые данные первой записи идут за её заголовком.
    final nameLength = bytes[26] | bytes[27] << 8;
    final extraLength = bytes[28] | bytes[29] << 8;
    final start = 30 + nameLength + extraLength;
    bytes.fillRange(start, start + 40, 0xFF);
    file.writeAsBytesSync(bytes);

    final outcome = build(_translation(ot: 31), file);

    expect(outcome, isA<BuildFailed>());
    expect((outcome as BuildFailed).reasons, [contains('cannot read')]);
    expect(File(out()).existsSync(), isFalse);
  });

  test('fails a build that leaves markup in a verse', () {
    final outcome = build(
      _translation(ot: 1),
      zip({'GEN.usfm': '\\id GEN\n\\c 1\n\\v 1 God|strong="H430" created'}),
    );

    expect(outcome, isA<BuildFailed>());
    expect((outcome as BuildFailed).reasons, [contains('GEN 1:1')]);
    expect(File(out()).existsSync(), isFalse);
    expect(Directory(p.dirname(out())).listSync(), isEmpty);
  });

  test('fails on a broken zip', () {
    final file = File(p.join(dir.path, 'broken.zip'))
      ..writeAsStringSync('not a zip');
    final outcome = build(_translation(), file);

    expect(outcome, isA<BuildFailed>());
    expect(File(out()).existsSync(), isFalse);
  });

  test('a module within 2% of the counts passes', () {
    final path = p.join(dir.path, 'ok.hb');
    writeBibleFixture(
      path,
      books: [const FixtureBook(10, 'Gen')],
      verses: {for (var v = 1; v <= 98; v++) (10, 1, v): 'Verse $v'},
    );

    expect(validateModule(path, _translation(ot: 100)), isEmpty);
    expect(validateModule(path, _translation(ot: 101)), hasLength(1));
  });

  test('fails validation on leftover markers', () {
    final path = p.join(dir.path, 'markers.hb');
    writeBibleFixture(
      path,
      books: [const FixtureBook(10, 'Gen')],
      verses: {
        (10, 1, 1): r'In the \v 2 beginning',
        (10, 1, 2): 'God|strong="H430" created',
        (10, 1, 3): r'A lone \ 3 stays',
      },
    );

    expect(validateModule(path, _translation(ot: 3)), [
      allOf(
        contains('GEN 1:1'),
        contains('GEN 1:2'),
        isNot(contains('GEN 1:3')),
      ),
    ]);
  });

  test('a book portion with a gap or a late start passes', () {
    final path = p.join(dir.path, 'portion.hb');
    writeBibleFixture(
      path,
      books: [const FixtureBook(10, 'Gen'), const FixtureBook(230, 'Ps')],
      verses: {
        (10, 1, 1): 'One',
        (10, 3, 1): 'Three',
        (230, 23, 1): 'The Lord is my shepherd',
      },
    );

    expect(validateModule(path, _translation(ot: 3)), isEmpty);
  });

  test('a book portion that lost verses still fails', () {
    final path = p.join(dir.path, 'lost.hb');
    writeBibleFixture(
      path,
      books: [const FixtureBook(230, 'Ps')],
      verses: {(230, 23, 1): 'The Lord is my shepherd'},
    );

    expect(validateModule(path, _translation(ot: 6)), [
      contains('Old Testament: 1 verses, OTverses 6'),
    ]);
  });

  test('fails validation on a file that is not a module', () {
    final path = p.join(dir.path, 'junk.hb');
    File(path).writeAsStringSync('junk');

    expect(validateModule(path, _translation()), hasLength(1));
  });
}

EbibleTranslation _translation({
  String language = 'eng',
  int ot = 0,
  int nt = 0,
  int dc = 0,
  String copyright = '© 2026 Tests',
}) => EbibleTranslation(
  languageCode: language,
  translationId: 'eng-test',
  languageName: 'English',
  languageNameInEnglish: 'English',
  title: 'Test Bible',
  description: 'A Bible for tests',
  redistributable: true,
  copyright: copyright,
  updateDate: '2026-09-26',
  publicationUrl: 'http://ebible.org/eng-test/',
  otVerses: ot,
  ntVerses: nt,
  dcVerses: dc,
  textDirection: WritingDirection.ltr,
  downloadable: true,
  shortTitle: 'Test',
  script: 'Latin',
);

// Книга USFM [code] с главами по [chapters] стихов; [texts] — свой текст
// стиха (глава, стих), [chapterStart] — строки сразу после `\c`.
String _usfm(
  String code,
  List<int> chapters, {
  String fields = '',
  Map<(int, int), String> texts = const {},
  Map<int, String> chapterStart = const {},
}) {
  final out = StringBuffer('\\id $code\n$fields');
  for (var c = 1; c <= chapters.length; c++) {
    out.write('\\c $c\n${chapterStart[c] ?? ''}\\p\n');
    for (var v = 1; v <= chapters[c - 1]; v++) {
      out.write('\\v $v ${texts[(c, v)] ?? 'Verse $c:$v.'}\n');
    }
  }

  return out.toString();
}
