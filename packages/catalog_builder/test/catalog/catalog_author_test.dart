import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../author/author_fixture.dart';
import 'catalog_run_test.dart' show FakeFetcher, FakePublisher, regenerated;

const _release = 'https://github.com/vi-k/hisbible-catalog/releases/download';

const _empty = CatalogIndex(
  format: catalogIndexFormat,
  catalog: 'hisbible',
  name: 'HisBible',
  updated: '2026-10-01',
  modules: [],
);

// Строка eBible с id модуля автора: её прогон не берёт.
const _row = EbibleTranslation(
  languageCode: 'rus',
  translationId: authorId,
  languageName: 'Русский',
  languageNameInEnglish: 'Russian',
  title: 'Other',
  description: 'Other',
  redistributable: true,
  copyright: 'Public Domain',
  updateDate: '2022-11-25',
  publicationUrl: 'https://ebible.org/other/',
  otVerses: 1,
  ntVerses: 0,
  dcVerses: 0,
  textDirection: WritingDirection.ltr,
  downloadable: true,
  shortTitle: 'other',
  script: 'Cyrillic',
);

// Сеть, которая первые [left] запросов архива автора отвечает ошибкой.
final class _FlakyFetcher implements Fetcher {
  _FlakyFetcher(this.inner, this.left);

  final FakeFetcher inner;
  int left;

  @override
  Future<List<int>> get(Uri uri) async {
    if (uri == Uri.parse(authorArchive) && left > 0) {
      left--;
      inner.calls.add(uri);
      throw FetchException(uri, 503);
    }

    return inner.get(uri);
  }
}

void main() {
  late Directory root;
  late Directory work;
  late FakePublisher publisher;
  late FakeFetcher fetcher;
  late List<Duration> pauses;
  final today = DateTime.utc(2026, 12, 24);
  final later = DateTime.utc(2027);

  void site(List<int> zip) => fetcher.other[Uri.parse(authorArchive)] = zip;

  // Архив с другим текстом и историей изменений [history].
  List<int> changed({String text = 'две', String history = '2026-12-30'}) =>
      authorZip(
        verses: [
          for (final verse in defaultVerses)
            if (verse.$2 == 2)
              (10, 2, 1, 'Это —<S>1510</S> конец, глава номер $text.')
            else
              verse,
        ],
        info: {...defaultInfo, 'history_of_changes': '$history — Обновлено.'},
      );

  setUp(() {
    root = Directory.systemTemp.createTempSync('catalog_author_test');
    addTearDown(() => root.deleteSync(recursive: true));
    work = Directory(p.join(root.path, 'work'))..createSync();
    writeAuthor(root, authorJson());
    publisher = FakePublisher();
    fetcher = FakeFetcher(publisher);
    pauses = [];
    site(authorZip());
  });

  Future<CatalogRun> run({
    CatalogRun? after,
    CatalogIndex previous = _empty,
    Fetcher? network,
    DateTime? now,
    List<EbibleTranslation> translations = const [],
    Map<String, String> brokenEditions = const {},
    Map<String, String> editionDigests = const {},
    int? limit,
    Set<String> rebuild = const {},
    String? rebuildBefore,
    Map<String, NumberingRecord>? numbering,
    Map<String, HeldNumbering>? held,
  }) {
    final scan = scanAuthors(root);

    return runCatalogBuild(
      pause: (duration) async => pauses.add(duration),
      translations: translations,
      previous: after?.index ?? previous,
      lock: after?.lock ?? const SourcesLock({}),
      numbering: numbering ?? after?.numbering ?? const {},
      numberingHeld: held ?? after?.numberingHeld ?? const {},
      pending: after?.deletions ?? const [],
      brokenEditions: brokenEditions,
      editionDigests: editionDigests,
      authors: scan.authors,
      brokenAuthors: scan.broken,
      authorLocks: after?.authorLocks ?? const {},
      overrides: const Overrides(),
      fetcher: network ?? fetcher,
      publisher: publisher,
      work: work,
      now: now ?? today,
      limit: limit,
      rebuild: rebuild,
      rebuildBefore: rebuildBefore,
      clock: () => now ?? today,
    );
  }

  IndexModule entry(CatalogRun result) =>
      result.index.modules.singleWhere((m) => m.id == authorId);

  void expectKept(CatalogRun result, CatalogRun first, String reason) {
    expect(entry(result), entry(first));
    expect(result.authorLocks[authorId], same(first.authorLocks[authorId]));
    expect(result.lock.entries[authorId], first.lock.entries[authorId]);
    expect(result.report.built, isEmpty);
    expect(result.report.authorsFailed, [authorId]);
    expect(result.report.failed[authorId]!.join('\n'), contains(reason));
    expect(result.index.withdrawn, isEmpty);
    expect(catalogExitCode(result.report), redRunExitCode);
    expect(
      result.report.toMarkdown(),
      allOf(
        contains('**Author module not built: $authorId.'),
        contains('\n## Authors\n\n- `$authorId`: not built\n  - '),
      ),
    );
  }

  test('publishes the module and its own copy of the archive', () async {
    final result = await run(translations: const [_row], limit: 0);

    final module = entry(result);
    expect(module.source, 'author');
    expect(module.type, 'bible');
    expect(module.version, '2026-12-24');
    expect(module.url, '$_release/build-2026-12-24/$authorId-2026-12-24.hb');
    expect(module.abbreviation, 'Автор LXX');
    expect(module.name, 'Перевод с греческого');
    expect(module.description, 'Описание перевода');
    expect(module.language, 'ru');
    expect(module.languageName, 'Русский');
    expect(module.languageNameEnglish, 'Russian');
    expect(module.script, 'Cyrl');
    expect(module.license, 'CC-BY-NC-4.0');
    expect(module.copyright, '(c) Автор');
    expect(module.books, (ot: 1, nt: 0, dc: 1));
    expect(module.moduleFormat, baseFormatVersion);
    expect(module.generator, currentGenerator);
    final bytes =
        publisher.releases['build-2026-12-24']!['$authorId-2026-12-24.hb']!;
    expect(module.size, bytes.length);

    final copy = result.lock.entries[authorId]!;
    expect(copy.updateDate, '2026-12-24');
    expect(copy.release, 'sources-2026-12-24');
    expect(copy.asset, '$authorId-2026-12-24.zip');
    expect(
      publisher.releases[copy.release]![copy.asset],
      fetcher.other[Uri.parse(authorArchive)],
    );
    expect(publisher.prerelease, {'sources-2026-12-24'});
    expect(fetcher.calls, [Uri.parse(authorArchive)]);

    final lock = result.authorLocks[authorId]!;
    expect(lock.archive, copy.sha256);
    expect(lock.revised, '2026-12-23');
    expect(lock.replaced, isEmpty);
    expect(
      lock.digest,
      authorDigest(scanAuthors(root).authors.single, copy.sha256),
    );

    expect(result.report.built, [authorId]);
    expect(result.report.authorProblem, isNull);
    expect(catalogExitCode(result.report), 0);
    expect(
      result.report.toMarkdown(),
      contains('\n## Authors\n\n- `$authorId`: verses 4, parts 2, headings 3'),
    );
    expect(result.deletions, isEmpty);
    expect(Directory(p.join(work.path, 'modules')).listSync(), isEmpty);
    expect(Directory(p.join(work.path, 'sources')).listSync(), isEmpty);
  });

  test('an interlinear module has its own format and scripts', () async {
    writeAuthor(root, interlinearJson());
    site(interlinearZip());

    final module = entry(await run());

    expect(module.script, 'Grek');
    expect(module.extraScripts, ['Ethi']);
    expect(module.moduleFormat, formatVersion);
  });

  test('the same archive and settings are not built again', () async {
    final first = await run();
    final uploads = publisher.uploads.length;

    final second = await run(after: first, now: later);

    expect(second.index, first.index);
    expect(second.report.unchanged, [authorId]);
    expect(second.report.built, isEmpty);
    expect(publisher.uploads, hasLength(uploads));
    expect(second.deletions, isEmpty);
    expect(second.lock.entries, first.lock.entries);
    expect(second.authorLocks, first.authorLocks);
  });

  test('a new archive goes out and replaces both files', () async {
    final first = await run();
    site(changed());

    final second = await run(after: first, now: later);

    expect(entry(second).version, '2027-01-01');
    expect(second.report.built, [authorId]);
    final lock = second.authorLocks[authorId]!;
    expect(lock.archive, second.lock.entries[authorId]!.sha256);
    expect(lock.archive, isNot(first.authorLocks[authorId]!.archive));
    expect(lock.revised, '2026-12-30');
    expect(lock.replaced, {first.authorLocks[authorId]!.archive});
    expect(
      second.deletions,
      unorderedEquals([
        (release: 'build-2026-12-24', asset: '$authorId-2026-12-24.hb'),
        (release: 'sources-2026-12-24', asset: '$authorId-2026-12-24.zip'),
      ]),
    );
  });

  test('a module that counts verses differently is held', () async {
    final first = await run();
    site(changed());
    final numbering = {
      authorId: NumberingRecord(
        '2026-12-24',
        Numbering.fromJson({
          ...first.numbering[authorId]!.numbering.toJson(),
          'GEN': 'eng 3=greek 1=greek',
        }, 'test'),
      ),
    };

    final second = await run(after: first, now: later, numbering: numbering);

    expect(entry(second), entry(first));
    expect(second.authorLocks[authorId], same(first.authorLocks[authorId]));
    expect(second.lock.entries[authorId], first.lock.entries[authorId]);
    expect(second.deletions, isEmpty);
    expect(second.report.authorsFailed, isEmpty);
    expect(second.report.failed, isEmpty);
    expect(second.report.numberingHeld.keys, [authorId]);
    expect(catalogExitCode(second.report), redRunExitCode);

    final third = await run(
      after: second,
      now: later,
      held: {authorId: second.numberingHeld[authorId]!.allow()},
    );
    expect(third.report.built, [authorId]);
    expect(third.numberingHeld, isEmpty);
  });

  test('changed settings rebuild the module from the same copy', () async {
    final first = await run();
    writeAuthor(root, authorJson()..['description'] = 'Другое');

    final second = await run(after: first);

    expect(entry(second).description, 'Другое');
    expect(entry(second).version, '2026-12-24.1');
    expect(second.lock.entries[authorId], first.lock.entries[authorId]);
    expect(second.authorLocks[authorId]!.replaced, isEmpty);
    expect(second.deletions, [
      (release: 'build-2026-12-24', asset: '$authorId-2026-12-24.hb'),
    ]);
  });

  test('rebuild, rebuild-before and another builder build it again', () async {
    final first = await run();

    for (final again in [
      await run(after: first, now: later, rebuild: {authorId}),
      await run(after: first, now: later, rebuildBefore: '2026-12-31'),
      await run(after: regenerated(first, 'catalog_builder 0.1'), now: later),
    ]) {
      expect(again.report.built, [authorId]);
      expect(again.report.failed, isEmpty);
      expect(again.report.rebuildMissed, isEmpty);
      expect(entry(again).version, '2027-01-01');
      expect(again.lock.entries[authorId], first.lock.entries[authorId]);
    }
  });

  test('an archive that was already replaced is not an update', () async {
    final first = await run();
    site(changed());
    final second = await run(after: first, now: later);
    final uploads = publisher.uploads.length;
    // Прежний архив с датой, по которой он не отличался бы от нового.
    site(authorZip());

    final third = await run(after: second, now: later);

    expectKept(third, second, 'was already replaced');
    expect(publisher.uploads, hasLength(uploads));

    final sha256 = first.authorLocks[authorId]!.archive;
    writeAuthor(root, authorJson()..['allowOlder'] = sha256);
    final allowed = await run(after: third, now: later);
    expect(allowed.report.built, [authorId]);
    expect(allowed.authorLocks[authorId]!.archive, sha256);
    expect(allowed.authorLocks[authorId]!.replaced, {
      second.authorLocks[authorId]!.archive,
    });
  });

  test('an unknown archive with an earlier date is not an update', () async {
    final first = await run();
    site(changed(history: '2026-12-22'));

    final second = await run(after: first, now: later);

    expectKept(second, first, 'last changed 2026-12-22');

    site(changed(history: '2026-12-23'));
    final same = await run(after: first, now: later);
    expect(same.report.built, [authorId], reason: 'the same day is fine');
  });

  test('the archive is asked for three times', () async {
    final result = await run(network: _FlakyFetcher(fetcher, 2));

    expect(result.report.built, [authorId]);
    expect(fetcher.calls, hasLength(3));
    expect(pauses, const [Duration(seconds: 2), Duration(seconds: 4)]);
  });

  test('a site that does not answer keeps the previous module', () async {
    final first = await run();
    fetcher.calls.clear();

    final second = await run(
      after: first,
      now: later,
      network: _FlakyFetcher(fetcher, 3),
    );

    expectKept(second, first, 'cannot fetch the archive');
    expect(fetcher.calls, hasLength(3));
  });

  test('a broken archive keeps the previous module', () async {
    final first = await run();
    site(changed(text: '<i>две</i>'));
    final uploads = publisher.uploads.length;

    final second = await run(after: first, now: later);

    expectKept(second, first, 'GEN 2:1: unknown markup');
    expect(publisher.uploads, hasLength(uploads));
    expect(second.deletions, isEmpty);
  });

  test('a first build that fails leaves no entry', () async {
    site([1, 2, 3]);

    final result = await run();

    expect(result.index.modules, isEmpty);
    expect(result.authorLocks, isEmpty);
    expect(result.lock.entries, isEmpty);
    expect(result.report.authorsFailed, [authorId]);
  });

  test('a failed author does not stop the others', () async {
    const other = 'https://example.org/other.zip';
    writeAuthor(
      root,
      authorJson()
        ..['id'] = 'a-broken'
        ..['archiveUrl'] = other,
      name: 'a-broken',
    );
    fetcher.other[Uri.parse(other)] = [1, 2, 3];

    final result = await run();

    expect(result.report.built, [authorId]);
    expect(result.report.authorsFailed, ['a-broken']);
    expect(result.authorLocks.keys, [authorId]);
    expect(entry(result).source, 'author');
  });

  test('settings that do not read keep the previous module', () async {
    final first = await run();
    writeAuthor(root, authorJson()..remove('citation'));
    fetcher.calls.clear();

    final second = await run(after: first, now: later);

    expectKept(second, first, 'cannot read the settings');
    expect(fetcher.calls, isEmpty);
  });

  test('a copy that does not upload stops the module', () async {
    final first = await run();
    site(changed());
    publisher.broken = (asset) => asset.endsWith('.zip');

    final second = await run(after: first, now: later);

    expectKept(second, first, 'upload of');
    expect(publisher.releases.containsKey('build-2027-01-01'), isFalse);
    expect(second.deletions, isEmpty);
  });

  test('a module that does not upload takes its copy back', () async {
    final first = await run();
    site(changed());
    publisher.broken = (asset) => asset.endsWith('.hb');

    final second = await run(after: first, now: later);

    expectKept(second, first, 'upload of');
    expect(second.deletions, [
      (release: 'sources-2027-01-01', asset: '$authorId-2027-01-01.zip'),
    ]);

    publisher.broken = (_) => false;
    final third = await run(after: second, now: later);
    expect(third.report.built, [authorId]);
    final copy = third.lock.entries[authorId]!;
    expect(
      third.deletions,
      isNot(contains((release: copy.release, asset: copy.asset))),
    );
    expect(publisher.releases[copy.release], contains(copy.asset));
  });

  test('an id of an edition stays with the edition', () async {
    final first = await run();

    final second = await run(
      after: first,
      now: later,
      brokenEditions: const {authorId: 'broken'},
    );

    expect(entry(second), entry(first));
    expect(second.report.authorsFailed, [authorId]);
    expect(
      second.report.failed[authorId]!.join(),
      contains('belongs to an edition'),
    );
    expect(second.report.built, isEmpty);
    expect(second.authorLocks[authorId], same(first.authorLocks[authorId]));
  });

  test('an id conflict does not let an older archive out', () async {
    final first = await run();
    site(changed());
    final second = await run(after: first, now: later);
    final third = await run(
      after: second,
      now: later,
      brokenEditions: const {authorId: 'broken'},
    );
    site(authorZip());

    final fourth = await run(after: third, now: later);

    expectKept(fourth, second, 'was already replaced');
  });

  test('the digest of a built edition keeps its place in the lock', () async {
    final first = await run();

    final second = await run(
      after: first,
      now: later,
      brokenEditions: const {authorId: 'broken'},
      editionDigests: const {authorId: 'digest'},
    );

    expect(second.authorLocks, isEmpty);
    expect(second.editionDigests, {authorId: 'digest'});
  });

  test('a module without its settings is withdrawn', () async {
    final first = await run();
    File(p.join(root.path, authorsDir, '$authorId.json')).deleteSync();

    final second = await run(after: first, now: later);

    expect(second.index.modules, isEmpty);
    expect([for (final gone in second.index.withdrawn) gone.id], [authorId]);
    expect(second.authorLocks, isEmpty);
    expect(second.lock.entries, isEmpty);
    expect(
      second.deletions,
      unorderedEquals([
        (release: 'build-2026-12-24', asset: '$authorId-2026-12-24.hb'),
        (release: 'sources-2026-12-24', asset: '$authorId-2026-12-24.zip'),
      ]),
    );
  });

  test('the lock file keeps editions and authors apart', () {
    const locks = {
      'b': AuthorLock(
        digest: 'd1',
        archive: 'a1',
        revised: '2026-12-23',
        replaced: {'z', 'y'},
      ),
    };
    final json = editionsLockToJson(const {
      'c': 'd2',
      'a': 'd3',
    }, authors: locks);

    expect(parseEditionsLock(json), {'a': 'd3', 'c': 'd2'});
    final lock = parseAuthorLocks(json)['b']!;
    expect(parseAuthorLocks(json).keys, ['b']);
    expect(lock.digest, 'd1');
    expect(lock.archive, 'a1');
    expect(lock.revised, '2026-12-23');
    expect(lock.replaced, {'y', 'z'});
    expect(
      json,
      '{\n  "a": {\n    "digest": "d3"\n  },\n'
      '  "b": {\n    "digest": "d1",\n    "archive": "a1",\n'
      '    "revised": "2026-12-23",\n    "replaced": [\n      "y",\n'
      '      "z"\n    ]\n  },\n'
      '  "c": {\n    "digest": "d2"\n  }\n}\n',
    );
    for (final bad in [
      '{"b": {"digest": "d", "archive": 1}}',
      '{"b": {"digest": "d", "archive": "a", "revised": "r"}}',
      '{"b": {"digest": "d", "archive": "a", "revised": "r", "replaced": [1]}}',
    ]) {
      expect(() => parseAuthorLocks(bad), throwsFormatException, reason: bad);
    }
  });
}
