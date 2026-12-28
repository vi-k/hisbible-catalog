import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'commentary_fixture.dart';

const _psalms = <Map<String, Object?>>[
  {'c': 0, 'v': 0, 'h': '<p><i>Автор</i></p>'},
  {'c': 50, 'v': 0, 'h': '<p>Глава.</p>'},
  {'c': 50, 'v': 2, 'h': '<p>Пс 50 в русской нумерации.</p>'},
  {
    'c': 50,
    'v': 20,
    'e': 21,
    'h': '<p>См. <a href="ref:MRK.1.1-MRK.1.3">Мк. 1:1–3</a>.</p>',
  },
];

void main() {
  late Directory dir;
  late String path;
  final now = DateTime.utc(2026, 12, 24);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('commentary_test');
    path = p.join(dir.path, 'lop.hb');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Matcher fails(String reason) => throwsA(
    isA<FormatException>().having(
      (e) => e.message,
      'message',
      contains(reason),
    ),
  );

  void refuses(Map<String, Object?> article, String reason) {
    File(path).writeAsStringSync('прежний');
    expect(
      () => buildCommentary(
        commentaryZip({
          'MRK': [article],
        }),
        path,
        now: now,
      ),
      fails(reason),
    );
    expect(File(path).readAsStringSync(), 'прежний');
    expect(dir.listSync(), hasLength(1));
  }

  test('writes a commentaries module', () {
    final out = buildCommentary(
      commentaryZip({'PSA': _psalms}),
      path,
      now: now,
    );

    expect(out.id, 'lopukhin');
    expect(out.books, (ot: 1, nt: 0, dc: 0));
    expect((out.comments, out.bookArticles, out.chapterArticles), (2, 1, 1));
    expect(out.links, 1);
    final meta = readModuleMeta(path);
    expect(meta.type, ModuleType.commentaries);
    expect(meta.numbering, 'rso');
    expect(meta.license, 'unknown');
    expect(meta.version, '2026-12-23');
    expect((meta.catalog, meta.catalogId), ('hisbible', 'lopukhin'));
    expect(meta.source, 'commentary:lopukhin');
  });

  test('refuses a place that the numbering does not have', () {
    refuses({'c': 9, 'v': 51, 'h': '<p>а</p>'}, 'MRK 9:51: no such place');
    refuses({'c': 17, 'v': 0, 'h': '<p>а</p>'}, 'MRK 17:0: no such place');
    refuses({'c': 1, 'v': 5, 'e': 5, 'h': '<p>а</p>'}, 'no such place');
    refuses({'c': 1, 'v': 5, 'e': 46, 'h': '<p>а</p>'}, 'no such place');
  });

  test('an article may end in another chapter', () {
    buildCommentary(
      commentaryZip({
        'MRK': [
          {'c': 8, 'v': 34, 'ec': 9, 'e': 1, 'h': '<p>Через главу.</p>'},
          {'c': 8, 'v': 34, 'e': 38, 'h': '<p>В главе.</p>'},
        ],
      }),
      path,
      now: now,
    );

    final module = CommentaryModule.open(path);
    addTearDown(module.close);
    expect(
      module
          .comments(BookCatalog.bySilCode('MRK')!.number, 8)
          .map((c) => (c.verse, c.chapterEnd, c.verseEnd, c.html)),
      [(34, 9, 1, '<p>Через главу.</p>'), (34, 8, 38, '<p>В главе.</p>')],
    );
  });

  test('refuses an end in another chapter that is not there', () {
    for (final (end, place) in [
      ({'ec': 9, 'e': 51}, 'MRK 8:34-9:51'),
      ({'ec': 9, 'e': 0}, 'MRK 8:34-9:0'),
      ({'ec': 17, 'e': 1}, 'MRK 8:34-17:1'),
      // Глава начала и глава раньше неё — не «другая глава конца».
      ({'ec': 8, 'e': 38}, 'MRK 8:34-8:38'),
      ({'ec': 7, 'e': 1}, 'MRK 8:34-7:1'),
      ({'ec': 9}, 'MRK 8:34-9'),
    ]) {
      refuses({
        'c': 8,
        'v': 34,
        ...end,
        'h': '<p>а</p>',
      }, '$place: no such place');
    }
    refuses({
      'c': 0,
      'v': 0,
      'ec': 1,
      'e': 2,
      'h': '<p>а</p>',
    }, 'no such place');
    refuses({
      'c': 1,
      'v': 0,
      'ec': 2,
      'e': 2,
      'h': '<p>а</p>',
    }, 'no such place');
    refuses({
      'c': 8,
      'v': 34,
      'ec': '9',
      'e': 1,
      'h': '<p>а</p>',
    }, 'not an article');
  });

  test('refuses markup that the app does not show', () {
    refuses({'c': 1, 'v': 1, 'h': '<div>а</div>'}, 'tag <div>');
    refuses({'c': 1, 'v': 1, 'h': '<p><i>а</p></i>'}, 'out of place');
    refuses({'c': 1, 'v': 1, 'h': '<p>а'}, '<p> is not closed');
    refuses({'c': 1, 'v': 1, 'h': '<p class="x">а</p>'}, 'attributes');
    refuses({'c': 1, 'v': 1, 'h': '<p>а < б</p>'}, 'bare');
    refuses({'c': 1, 'v': 1, 'h': ' '}, 'empty');
  });

  test('a paragraph with the words of the verse', () {
    const verse = '<p class="hisbible-verse" title="по-славянски">';
    const html = '$verse<i>И бысть.</i></p><p>Толкование.</p>';
    buildCommentary(
      commentaryZip({
        'MRK': [
          {'c': 1, 'v': 1, 'h': html},
        ],
      }),
      path,
      now: now,
    );
    final module = CommentaryModule.open(path);
    addTearDown(module.close);
    expect(
      module.comments(BookCatalog.bySilCode('MRK')!.number, 1).single.html,
      html,
    );
  });

  test('refuses a verse paragraph that the app could not fold', () {
    const verse = '<p class="hisbible-verse" title="по-славянски">';
    for (final (html, reason) in [
      ('$verse<i>а</i></p>', 'no paragraph after'),
      ('$verse<i>а</i></p><h4>б</h4><p>в</p>', 'no paragraph after'),
      ('$verse<i>а</i></p>$verse<i>б</i></p><p>в</p>', 'no paragraph after'),
      ('$verse<i>а</i></p>\n<p>в</p>', 'no paragraph after'),
      ('$verse<i>а</i></p ><p>б</p><p>в</p>', 'no paragraph after'),
      ('$verseа<p>б</p><p>в</p></p>', 'no paragraph after'),
      ('$verse</p><p>в</p>', 'empty verse'),
      ('$verse<i></i></p><p>в</p>', 'empty verse'),
      ('$verse<i>&#32;&nbsp;&#xA0;</i></p><p>в</p>', 'empty verse'),
      (
        '<p class="hisbible-verse" title="&nbsp;"><i>а</i></p><p>в</p>',
        'without a title',
      ),
      (
        '<p title="а" class="hisbible-verse"><i>а</i></p><p>в</p>',
        'attributes',
      ),
      (
        '<p class="hisbible-verse" title=" "><i>а</i></p><p>в</p>',
        'without a title',
      ),
      ('<p class="hisbible-verse"><i>а</i></p><p>в</p>', 'attributes'),
      ('<p title="по-славянски"><i>а</i></p><p>в</p>', 'attributes'),
      ('<h4 class="hisbible-verse" title="а">а</h4><p>в</p>', 'attributes'),
      (
        '<table><tr><td>$verse<i>а</i></p><p>б</p></td></tr></table>',
        'no paragraph after',
      ),
    ]) {
      refuses({'c': 1, 'v': 1, 'h': html}, reason);
    }
  });

  test('a second article of a place has its number', () {
    void build(List<Object?> numbers) => buildCommentary(
      commentaryZip({
        'MRK': [
          for (final (i, number) in numbers.indexed)
            {'c': 1, 'v': 1, 'n': ?number, 'h': '<p>${i + 1}</p>'},
        ],
      }),
      path,
      now: now,
    );

    build([null, 2, 3]);
    final module = CommentaryModule.open(path);
    addTearDown(module.close);
    expect(
      module
          .comments(BookCatalog.bySilCode('MRK')!.number, 1)
          .map((c) => c.html),
      ['<p>1</p>', '<p>2</p>', '<p>3</p>'],
    );
    expect(() => build([null, null]), fails('a second article'));
    expect(() => build([null, 3]), fails('article number 3, not 2'));
    expect(() => build([1]), fails('number 1 on the first article'));
    expect(() => build([2]), fails('number 2 on the first article'));
    expect(() => build([null, 1]), fails('article number 1, not 2'));
    expect(() => build([null, '2']), fails('not an article'));
  });

  test('refuses a link that leads nowhere', () {
    for (final href in ['ref:MRK.9.51', 'ref:XXX.1.1', 'https://a.b']) {
      refuses({
        'c': 1,
        'v': 1,
        'h': '<p><a href="$href">а</a></p>',
      }, 'leads nowhere');
    }
  });

  test('refuses an archive that does not match its description', () {
    void build(List<int> zip, String reason) =>
        expect(() => buildCommentary(zip, path, now: now), fails(reason));

    const one = {'c': 1, 'v': 1, 'h': '<p>а</p>'};
    build(
      commentaryZip(
        {
          'MRK': [one],
        },
        about: {
          'books': {'MRK': 2},
        },
      ),
      '1 articles, 2 declared',
    );
    build(
      commentaryZip({
        'MRK': [one, one],
      }),
      'a second article',
    );
    build(
      commentaryZip(
        {
          'MRK': [one],
        },
        extra: {'LUK.jsonl': ''},
      ),
      'LUK.jsonl: not declared',
    );
    build(
      commentaryZip({
        'MRK': [
          {'c': '1', 'v': 1, 'h': 'а'},
        ],
      }),
      'MRK.jsonl:1: not an article',
    );
    build(commentaryZip({}), 'no articles');
    build(commentaryZip({'PSA': _psalms}, about: {'format': 2}), 'format 2');
    build(
      commentaryZip({'PSA': _psalms}, about: {'version': 'x'}),
      'not a date',
    );
    build(
      commentaryZip({'PSA': _psalms}, about: {'numbering': 'x'}),
      'numbering',
    );
    build(
      commentaryZip({'PSA': _psalms}, about: {'copyright': ''}),
      'no copyright',
    );
    expect(File(path).existsSync(), isFalse);
  });

  test('refuses an archive that another program reads otherwise', () {
    final zip = commentaryZip({'PSA': _psalms});

    expect(
      () => buildCommentary(
        withRepeatedFile(zip, commentaryAboutFile, '{"private": true}'),
        path,
        now: now,
      ),
      fails('twice'),
    );
    for (final local in [false, true]) {
      final damaged = withWrongChecksum(zip, 'PSA.jsonl', local: local);
      expect(damaged, isNot(zip));
      expect(
        () => buildCommentary(damaged, path, now: now),
        fails('checksum'),
        reason: 'local: $local',
      );
    }
    expect(File(path).existsSync(), isFalse);
  });

  test('a declared book has articles', () {
    expect(
      () => buildCommentary(
        commentaryZip({'PSA': _psalms, 'LUK': const []}),
        path,
        now: now,
      ),
      fails('LUK: no articles'),
    );
  });

  test('the numbering is one that the format names', () {
    for (final scheme in VerseScheme.values) {
      void build() => buildCommentary(
        commentaryZip(
          {
            'MRK': [
              {'c': 1, 'v': 1, 'h': '<p>а</p>'},
            ],
          },
          about: {'numbering': scheme.name},
        ),
        path,
        now: now,
      );
      if (scheme == VerseScheme.eng || scheme == VerseScheme.rso) {
        build();
        expect(readModuleMeta(path).numbering, scheme.name);
      } else {
        expect(build, fails('numbering'), reason: scheme.name);
      }
    }
  });

  test('the direction comes from the archive', () {
    WritingDirection direction(Map<String, Object?> about) => buildCommentary(
      commentaryZip({'PSA': _psalms}, about: about),
      path,
      now: now,
    ).meta.direction;

    expect(direction(const {}), WritingDirection.ltr);
    expect(direction(const {'direction': 'rtl'}), WritingDirection.rtl);
    expect(readModuleMeta(path).direction, WritingDirection.rtl);
    expect(() => direction(const {'direction': 'up'}), fails('direction'));
  });

  test('withdrawn books are named and have no articles', () {
    void refused(Object? withdrawn, String reason) => expect(
      () => buildCommentary(
        commentaryZip({'PSA': _psalms}, about: {'withdrawn': withdrawn}),
        path,
        now: now,
      ),
      fails(reason),
    );

    refused(['PSA'], 'PSA: a withdrawn book');
    refused(['ХХХ'], 'not a list of book codes');
    refused('GEN', 'not a list of book codes');
    expect(File(path).existsSync(), isFalse);

    final built = buildCommentary(
      commentaryZip(
        {'PSA': _psalms},
        about: {
          'withdrawn': ['GEN'],
        },
      ),
      path,
      now: now,
      version: '2026-12-23.4',
    );
    expect(built.archiveVersion, '2026-12-23');
    expect(readModuleMeta(path).version, '2026-12-23.4');
  });

  test('the preface goes into the module as articles', () {
    buildCommentary(
      commentaryZip(
        {'PSA': _psalms},
        about: {
          'preface': [
            {
              'title': 'Почему не все книги',
              'parts': [
                {'kind': 'paragraph', 'text': 'Срок < 70 лет & права'},
                {'kind': 'item', 'text': 'Псалтирь'},
                {
                  'kind': 'item',
                  'text': [
                    {'text': 'П', 'bold': true},
                    ' — «1» → «',
                    {'text': 'Пс. 1, 2', 'ref': 'PSA.1.2'},
                    '»',
                  ],
                },
                {
                  'kind': 'item',
                  'text': [
                    '<i> & ',
                    {'text': '<b>', 'bold': true},
                    ' ',
                    // Стих есть в rso, а в eng псалом кончается восьмым.
                    {'text': '<x>', 'ref': 'PSA.3.1-PSA.3.9'},
                  ],
                },
              ],
            },
          ],
        },
      ),
      path,
      now: now,
    );
    final module = CommentaryModule.open(path);
    addTearDown(module.close);
    final article = module.prefaceArticles().single;
    expect(article.title, 'Почему не все книги');
    expect(
      [for (final p in article.parts) (p.kind, plainText(parseMarkup(p.text)))],
      [
        (IntroKind.paragraph, 'Срок < 70 лет & права'),
        (IntroKind.item, 'Псалтирь'),
        (IntroKind.item, 'П — «1» → «Пс. 1, 2»'),
        (IntroKind.item, '<i> & <b> <x>'),
      ],
    );
    expect(
      article.parts[2].text,
      '<b>П</b> — «1» → «<x r="PSA.1.2">Пс. 1, 2</x>»',
    );
    expect(
      article.parts.last.text,
      '&lt;i&gt; &amp; <b>&lt;b&gt;</b> '
      '<x r="PSA.3.1-PSA.3.9">&lt;x&gt;</x>',
    );

    Object? part(Object? text) => [
      {
        'title': 'Т',
        'parts': [
          {'kind': 'item', 'text': text},
        ],
      },
    ];
    for (final wrong in <Object?>[
      part(<Object?>[]),
      part(['']),
      part(['  ']),
      part([1]),
      part([
        {'text': 'x', 'bold': false},
      ]),
      part([
        {'text': 'x', 'ref': 'нет'},
      ]),
      part([
        {'text': 'x', 'ref': 'PSA.1.99'},
      ]),
      part([
        {'text': 'x', 'ref': 'PSA.1.1-PSA.1.99'},
      ]),
      part([
        {'text': 'x', 'ref': 'PSA.1.1', 'bold': true},
      ]),
      'text',
      [
        {'title': 'Т', 'parts': <Object?>[]},
      ],
      [
        {
          'title': 'Т',
          'parts': [
            {'kind': 'article', 'text': 'x'},
          ],
        },
      ],
      [
        {
          'title': ' ',
          'parts': [
            {'kind': 'item', 'text': 'x'},
          ],
        },
      ],
    ]) {
      expect(
        () => buildCommentary(
          commentaryZip({'PSA': _psalms}, about: {'preface': wrong}),
          p.join(dir.path, 'wrong.hb'),
          now: now,
        ),
        fails('preface'),
        reason: '$wrong',
      );
    }
    for (final ref in ['PSA.1', 'PSA.1.2-PSA.1.1']) {
      expect(
        () => buildCommentary(
          commentaryZip(
            {'PSA': _psalms},
            about: {
              'preface': part([
                {'text': 'x', 'ref': ref},
              ]),
            },
          ),
          p.join(dir.path, 'wrong.hb'),
          now: now,
        ),
        fails('link $ref is not a place'),
      );
    }
  });

  test('a private module does not claim to be from the catalog', () {
    (String?, String?) mark(Map<String, Object?> about) {
      buildCommentary(
        commentaryZip({'PSA': _psalms}, about: about),
        path,
        now: now,
      );
      final meta = readModuleMeta(path);

      return (meta.catalog, meta.catalogId);
    }

    expect(mark(const {}), ('hisbible', 'lopukhin'));
    expect(mark(const {'private': true}), (null, null));
  });

  test('the command writes the module and says what is in it', () async {
    final zip = p.join(dir.path, 'a.zip');
    File(zip).writeAsBytesSync(commentaryZip({'PSA': _psalms}));
    final out = StringBuffer();
    final err = StringBuffer();

    expect(
      await runBuildCli(['--commentary', zip, path], out: out, err: err),
      0,
    );
    expect('$out', contains('comments 2'));
    expect(File(path).existsSync(), isTrue);

    File(zip).writeAsStringSync('не архив');
    expect(
      await runBuildCli(['--commentary', zip, path], out: out, err: err),
      1,
    );
    expect('$err', contains('commentary not built'));
    expect(
      await runBuildCli(
        ['--commentary', zip, path, '--dry-run'],
        out: out,
        err: err,
      ),
      64,
    );
  });
}
