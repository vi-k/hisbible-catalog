import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _about = <String, Object?>{
  'format': 1,
  'id': 'lopukhin',
  'abbreviation': 'Лоп',
  'name': 'Толковая Библия Лопухина',
  'description': 'Толкование.',
  'language': 'ru',
  'script': 'Cyrl',
  'license': 'unknown',
  'copyright': 'А. П. Лопухин и его преемники.',
  'numbering': 'rso',
  'version': '2026-12-23',
};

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

List<int> _zip(
  Map<String, List<Map<String, Object?>>> books, {
  Map<String, Object?> about = const {},
  Map<String, String> extra = const {},
}) {
  final archive = Archive();
  void add(String name, String text) =>
      archive.addFile(ArchiveFile.bytes(name, utf8.encode(text)));
  add(
    'commentary.json',
    jsonEncode({
      ..._about,
      'books': {for (final e in books.entries) e.key: e.value.length},
      ...about,
    }),
  );
  for (final MapEntry(:key, :value) in books.entries) {
    add('$key.jsonl', value.map(jsonEncode).join('\n'));
  }
  extra.forEach(add);

  return ZipEncoder().encodeBytes(archive);
}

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
        _zip({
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
    final out = buildCommentary(_zip({'PSA': _psalms}), path, now: now);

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

  test('refuses markup that the app does not show', () {
    refuses({'c': 1, 'v': 1, 'h': '<div>а</div>'}, 'tag <div>');
    refuses({'c': 1, 'v': 1, 'h': '<p><i>а</p></i>'}, 'out of place');
    refuses({'c': 1, 'v': 1, 'h': '<p>а'}, '<p> is not closed');
    refuses({'c': 1, 'v': 1, 'h': '<p class="x">а</p>'}, 'attributes');
    refuses({'c': 1, 'v': 1, 'h': '<p>а < б</p>'}, 'bare');
    refuses({'c': 1, 'v': 1, 'h': ' '}, 'empty');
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
      _zip(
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
      _zip({
        'MRK': [one, one],
      }),
      'a second article',
    );
    build(
      _zip(
        {
          'MRK': [one],
        },
        extra: {'LUK.jsonl': ''},
      ),
      'LUK.jsonl: not declared',
    );
    build(
      _zip({
        'MRK': [
          {'c': '1', 'v': 1, 'h': 'а'},
        ],
      }),
      'MRK.jsonl:1: not an article',
    );
    build(_zip({}), 'no articles');
    build(_zip({'PSA': _psalms}, about: {'format': 2}), 'format 2');
    build(_zip({'PSA': _psalms}, about: {'version': 'x'}), 'not a date');
    build(_zip({'PSA': _psalms}, about: {'numbering': 'x'}), 'numbering');
    build(_zip({'PSA': _psalms}, about: {'copyright': ''}), 'no copyright');
    expect(File(path).existsSync(), isFalse);
  });

  test('the command writes the module and says what is in it', () async {
    final zip = p.join(dir.path, 'a.zip');
    File(zip).writeAsBytesSync(_zip({'PSA': _psalms}));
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
