import 'dart:convert';
import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';
import 'package:crypto/crypto.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../author/author_fixture.dart' show authorJson, writeAuthor;
import '../catalog/catalog_run_test.dart'
    show FakeFetcher, FakePublisher, regenerated;
import 'commentary_fixture.dart';

const _release = 'https://github.com/vi-k/hisbible-catalog/releases/download';
const _id = 'lopukhin';
const _mark = [
  {'c': 1, 'v': 1, 'h': '<p>Марк.</p>'},
];
const _luke = [
  {'c': 1, 'v': 1, 'h': '<p>Лука.</p>'},
];

// Перевод eBible с тем же id: строка таблицы и запись указателя.
const _row = EbibleTranslation(
  languageCode: 'rus',
  translationId: _id,
  languageName: 'Русский',
  languageNameInEnglish: 'Russian',
  title: 'A translation',
  description: 'A translation',
  redistributable: false,
  copyright: 'Public Domain',
  updateDate: '2022-11-25',
  publicationUrl: 'https://ebible.org/$_id/',
  otVerses: 1,
  ntVerses: 0,
  dcVerses: 0,
  textDirection: WritingDirection.ltr,
  downloadable: true,
  shortTitle: _id,
  script: 'Cyrillic',
);

const _foreignIndex = CatalogIndex(
  format: catalogIndexFormat,
  catalog: 'hisbible',
  name: 'HisBible',
  updated: '2026-12-01',
  modules: [
    IndexModule(
      id: _id,
      type: 'bible',
      source: 'ebible',
      abbreviation: 'T',
      name: 'A translation',
      language: 'ru',
      languageName: 'Русский',
      languageNameEnglish: 'Russian',
      script: 'Cyrl',
      direction: WritingDirection.ltr,
      license: 'PD',
      books: (ot: 39, nt: 27, dc: 0),
      size: 1,
      sha256: 'aa',
      url: '$_release/build-2026-12-01/$_id-2022-11-25.hb',
      version: '2022-11-25',
      moduleFormat: 1,
    ),
  ],
);

// Папка исправного издания с id толкования в [root].
Directory _edition(Directory root) {
  final dir = Directory(p.join(root.path, editionsDir, _id));
  Directory(p.join(dir.path, 'usfm')).createSync(recursive: true);
  File(p.join(dir.path, 'edition.json')).writeAsStringSync(
    jsonEncode({
      'id': _id,
      'abbreviation': 'T',
      'name': 'An edition',
      'description': 'An edition',
      'language': 'ru',
      'languageName': 'Русский',
      'languageNameEnglish': 'Russian',
      'script': 'Cyrl',
      'direction': 'ltr',
      'license': 'PD',
      'copyright': 'Public Domain',
      'sourceUrl': 'https://example.org/t',
    }),
  );
  File(p.join(dir.path, 'spelling.tsv')).writeAsStringSync('лицем\tлицом\n');
  // Бытие 1: 31 стих, как в обеих схемах, иначе схема не распознается.
  File(p.join(dir.path, 'usfm', '01-GEN.usfm')).writeAsStringSync(
    [
      r'\id GEN',
      r'\toc1 Бытие',
      r'\c 1',
      r'\p',
      for (var v = 1; v <= 31; v++) '\\v $v Стих $v.',
    ].join('\n'),
  );

  return dir;
}

// Репозиторий каталога на диске и выпуски в памяти: выкладка архива, прогоны
// каталога и проверка изъятия идут одни за другими, как у человека.
void main() {
  late Directory root;
  late FakePublisher publisher;
  late FakeFetcher fetcher;
  late StringBuffer out;
  late StringBuffer err;

  File file(String path) => File(p.join(root.path, path));

  ProcessResult git(List<String> arguments) {
    final result = Process.runSync('git', [
      '-C',
      root.path,
      '-c',
      'user.name=test',
      '-c',
      'user.email=test@example.com',
      '-c',
      'commit.gpgsign=false',
      '-c',
      'core.hooksPath=/dev/null',
      ...arguments,
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');

    return result;
  }

  // Коммит и отправка: приложения видят указатель копии.
  void push() {
    git(['add', '.']);
    git(['commit', '--quiet', '--allow-empty', '-m', 'step']);
    fetcher.other[liveIndexUrl] = file('index/index.json').readAsBytesSync();
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('commentary_catalog_test');
    addTearDown(() => root.deleteSync(recursive: true));
    git(['init', '--quiet']);
    publisher = FakePublisher();
    fetcher = FakeFetcher(publisher);
    out = StringBuffer();
    err = StringBuffer();
  });

  Future<int> publish(
    List<int> zip, {
    bool dryRun = false,
    DateTime? now,
    String rows = '',
  }) async {
    final path = p.join(root.path, '.git', 'archive.zip');
    File(path).writeAsBytesSync(zip);

    return publishCommentary(
      path,
      fetcher: fetcher,
      publisher: publisher,
      root: root,
      readTable: () async => '${requiredTranslationColumns.join(',')}\n$rows',
      now: now ?? DateTime.utc(2026, 12, 24),
      dryRun: dryRun,
      out: out,
      err: err,
    );
  }

  T? read<T>(String path, T Function(String json) parse) =>
      file(path).existsSync() ? parse(file(path).readAsStringSync()) : null;

  // Прогон каталога в день [day] декабря: читает и пишет те же файлы, что
  // команда сборки.
  Future<CatalogRun> run(
    int day, {
    Set<String> rebuild = const {},
    String? generator,
    List<Edition> editions = const [],
    Map<String, String> brokenAuthors = const {},
    Map<String, String> brokenEditions = const {},
    List<EbibleTranslation> translations = const [],
  }) async {
    final previous =
        read('index/index.json', CatalogIndex.parse) ?? CatalogIndex.empty();
    final result = await runCatalogBuild(
      pause: (_) async {},
      translations: translations,
      previous: previous,
      lock: const SourcesLock({}),
      pending: read(pendingDeletionsPath, parseDeletions) ?? const [],
      editions: editions,
      brokenAuthors: brokenAuthors,
      brokenEditions: brokenEditions,
      editionDigests: read(editionsLockPath, parseEditionsLock) ?? const {},
      commentaries:
          read(commentariesLockPath, parseCommentariesLock) ?? const {},
      overrides: const Overrides(),
      fetcher: fetcher,
      publisher: publisher,
      work: Directory(p.join(root.path, '.git', 'work')),
      now: DateTime.utc(2026, 12, day),
      rebuild: rebuild,
    );
    final written = generator == null ? result : regenerated(result, generator);
    for (final MapEntry(:key, :value) in {
      'index/index.json': written.index.toJson(),
      pendingDeletionsPath: deletionsToJson(result.deletions),
      editionsLockPath: editionsLockToJson(result.editionDigests),
    }.entries) {
      file(key)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(value);
    }

    return result;
  }

  IndexModule entry(CatalogRun result) =>
      result.index.modules.singleWhere((m) => m.id == _id);

  Future<List<String>> check() => checkWithdrawal(
    _id,
    root: root,
    fetcher: fetcher,
    run: (program, arguments) async => program == 'git'
        ? Process.run(program, arguments)
        : ProcessResult(
            0,
            0,
            [
              for (final MapEntry(:key, :value) in publisher.releases.entries)
                for (final asset in value.keys) '$key\t$asset\n',
            ].join(),
            '',
          ),
  );

  group('publishing an archive', () {
    test('uploads it, checks the copy and records it', () async {
      final zip = commentaryZip({'MRK': _mark});

      expect(await publish(zip), 0, reason: '$err');

      expect(publisher.uploads, ['commentaries/$_id-2026-12-23.zip']);
      expect(publisher.prerelease, {'commentaries'});
      final locked = parseCommentariesLock(
        file(commentariesLockPath).readAsStringSync(),
      )[_id]!;
      expect(locked.url, '$_release/commentaries/$_id-2026-12-23.zip');
      expect(locked.sha256, sha256.convert(zip).toString());
      expect((locked.version, locked.published), ('2026-12-23', '2026-12-24'));
      expect(file(pendingDeletionsPath).existsSync(), isFalse);

      expect(await publish(zip), 0);
      expect(publisher.uploads, hasLength(1), reason: 'already there');
    });

    test('a dry run writes and uploads nothing', () async {
      expect(await publish(commentaryZip({'MRK': _mark}), dryRun: true), 0);

      expect('$out', contains('would upload commentaries/$_id-2026-12-23.zip'));
      expect(publisher.uploads, isEmpty);
      expect(file('sources').existsSync(), isFalse);
      expect(Directory(p.join(root.path, 'sources')).existsSync(), isFalse);
    });

    test('a broken archive is not uploaded', () async {
      final zip = commentaryZip({
        'MRK': [
          {'c': 1, 'v': 99, 'h': '<p>а</p>'},
        ],
      });

      expect(await publish(zip), 1);
      expect('$err', contains('no such place'));
      expect(publisher.uploads, isEmpty);
    });

    test('a private archive is not uploaded', () async {
      for (final mark in <Object?>[true, 'yes']) {
        final zip = commentaryZip({'MRK': _mark}, about: {'private': mark});

        expect(await publish(zip, dryRun: true), 1);
        expect(await publish(zip), 1);
      }

      expect('$err', contains('private'));
      expect(publisher.uploads, isEmpty);
      expect(file(commentariesLockPath).existsSync(), isFalse);
      expect(
        await publish(commentaryZip({'MRK': _mark}, about: {'private': false})),
        0,
        reason: '$err',
      );
    });

    test('another archive never replaces a published one', () async {
      await publish(commentaryZip({'MRK': _mark}));
      final before = file(commentariesLockPath).readAsStringSync();

      expect(await publish(commentaryZip({'LUK': _luke})), 1);
      expect('$err', contains('2026-12-23.1'));
      final older = commentaryZip(
        {'LUK': _luke},
        about: {'version': '2026-12-22'},
      );
      expect(await publish(older), 1);
      expect('$err', contains('is older than 2026-12-23'));

      expect(publisher.uploads, hasLength(1));
      expect(file(commentariesLockPath).readAsStringSync(), before);
    });

    test('an earlier revision of the same date is not an update', () async {
      List<int> revision(String version) =>
          commentaryZip({'MRK': _mark}, about: {'version': version});
      await publish(revision('2026-12-23.10'));

      expect(await publish(revision('2026-12-23.9')), 1);
      expect('$err', contains('is older than 2026-12-23.10'));
      publisher.releases.clear();
      expect(
        await publish(
          commentaryZip({'LUK': _luke}, about: {'version': '2026-12-23.10'}),
        ),
        1,
      );
      expect('$err', contains('such as 2026-12-23.11'));
      expect(await publish(revision('2026-12-23.11')), 0, reason: '$err');
    });

    test('a withdrawn book does not come back', () async {
      List<int> archive(String version, Object books, List<String> withdrawn) =>
          commentaryZip(
            books as Map<String, List<Map<String, Object?>>>,
            about: {'version': version, 'withdrawn': withdrawn},
          );
      await publish(archive('2026-12-23', {'MRK': _mark}, ['LUK']));

      final back = archive('2026-12-24', {'LUK': _luke}, ['MRK']);
      expect(await publish(back), 1);
      expect('$err', contains('LUK withdrawn before'));
      expect(publisher.uploads, hasLength(1));
      expect(
        await publish(archive('2026-12-24', {'MRK': _mark}, ['JHN', 'LUK'])),
        0,
        reason: '$err',
      );
    });

    test('an id of another module is not published', () async {
      file('index/index.json')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(_foreignIndex.toJson());

      expect(await publish(commentaryZip({'MRK': _mark}), dryRun: true), 1);
      expect('$err', contains('belongs to a module of ebible'));
      final crosswire = commentaryZip(
        {'MRK': _mark},
        about: {'id': 'crosswire-clarke'},
      );
      expect(await publish(crosswire), 1);
      expect('$err', contains('belongs to a CrossWire module'));
      expect(publisher.uploads, isEmpty);
    });

    // Модуль объявлен, но ещё не собран: в указателе его нет.
    test('an id that another source declares is not published', () async {
      final zip = commentaryZip({'MRK': _mark});
      Future<void> refused(String holder, {String rows = ''}) async {
        err.clear();
        expect(await publish(zip, rows: rows), 1);
        expect('$err', contains('the id $_id belongs to $holder'));
        expect(publisher.uploads, isEmpty);
        expect(file(commentariesLockPath).existsSync(), isFalse);
      }

      final dir = _edition(root);
      await refused('an edition');
      File(p.join(dir.path, 'edition.json')).writeAsStringSync('{');
      await refused('an edition');
      dir.deleteSync(recursive: true);

      final author = file('$authorsDir/$_id.json')
        ..parent.createSync()
        ..writeAsStringSync('{');
      await refused("an author's translation");
      author.deleteSync();
      final settings = writeAuthor(root, authorJson()..['id'] = _id, name: _id);
      expect(scanAuthors(root).broken, isEmpty);
      await refused("an author's translation");
      settings.deleteSync();

      const row = '$_id,rus,T,False,True,2022-11-25,1,0,0,ltr\n';
      await refused('a translation of eBible.org', rows: row);

      expect(await publish(zip), 0, reason: '$err');

      // Тот же архив ещё раз: чей id, проверяется и у записанного.
      err.clear();
      expect(await publish(zip, rows: row), 1);
      expect('$err', contains('belongs to a translation of eBible.org'));
      expect(await publish(zip), 0);
      expect(publisher.uploads, hasLength(1));
    });

    test('no table of translations, no publishing', () async {
      final path = p.join(root.path, '.git', 'archive.zip');
      File(path).writeAsBytesSync(commentaryZip({'MRK': _mark}));

      final code = await publishCommentary(
        path,
        fetcher: fetcher,
        publisher: publisher,
        root: root,
        readTable: () => throw const FormatException('no table'),
        now: DateTime.utc(2026, 12, 24),
        dryRun: true,
        out: out,
        err: err,
      );

      expect(code, 1);
      expect('$err', contains('no table'));
    });

    test('an upload that was not recorded is taken by the next try', () async {
      final zip = commentaryZip({'MRK': _mark});
      final url = Uri.parse('$_release/commentaries/$_id-2026-12-23.zip');
      fetcher.other[url] = [1, 2, 3];
      expect(await publish(zip), 1);
      expect(file(commentariesLockPath).existsSync(), isFalse);

      fetcher.other.clear();
      expect(await publish(zip), 0);
      expect(publisher.uploads, hasLength(1));
      expect(file(commentariesLockPath).existsSync(), isTrue);
    });
  });

  group('the catalog run', () {
    test('builds the module once and enters it into the index', () async {
      await publish(commentaryZip({'MRK': _mark, 'LUK': _luke}));

      final first = await run(24);

      final module = entry(first);
      // Номер — из файла: толкование видит и приложение, которое не знает
      // подстрочников.
      expect(module.moduleFormat, baseFormatVersion);
      expect(module.type, 'commentaries');
      expect(module.source, 'commentary');
      expect(module.license, 'unknown');
      expect(module.languageName, 'русский');
      expect(module.languageNameEnglish, 'Russian');
      expect(module.books, (ot: 0, nt: 2, dc: 0));
      expect(module.version, '2026-12-23');
      expect(module.url, '$_release/build-2026-12-24/$_id-2026-12-23.hb');
      expect(first.report.built, [_id]);
      expect(first.report.toMarkdown(), contains('`$_id`: comments 2'));
      expect(catalogExitCode(first.report), 0);

      fetcher.calls.clear();
      final second = await run(25);
      expect(second.report.unchanged, [_id]);
      expect(entry(second), module);
      expect(second.index.withdrawn, isEmpty);
      expect(fetcher.calls, isEmpty);
    });

    test('a rebuild and another builder give the next revision', () async {
      await publish(commentaryZip({'MRK': _mark}));
      await run(24, generator: 'catalog_builder 0.1.0');

      final stale = await run(25);
      expect(entry(stale).version, '2026-12-23.1');
      final rebuilt = await run(26, rebuild: {_id});
      expect(entry(rebuilt).version, '2026-12-23.2');
      expect(rebuilt.report.rebuildMissed, isEmpty);
      final bytes =
          publisher.releases['build-2026-12-26']!['$_id-2026-12-23.2.hb']!;
      final module = file('.git/m.hb')..writeAsBytesSync(bytes);
      expect(readModuleMeta(module.path).version, '2026-12-23.2');
    });

    test('a failed build keeps the module and turns the run red', () async {
      await publish(commentaryZip({'MRK': _mark}));
      final first = await run(24);
      final next = commentaryZip(
        {'LUK': _luke},
        about: {'version': '2026-12-25'},
      );
      await publish(next);
      publisher.releases['commentaries']!['$_id-2026-12-25.zip'] = [1];

      final second = await run(25);

      expect(entry(second), entry(first));
      expect(second.report.failed[_id]!.single, contains('expected'));
      expect(second.report.editionProblem, contains(_id));
      expect(catalogExitCode(second.report), redRunExitCode);
      expect(second.editionDigests, first.editionDigests);

      publisher.releases['commentaries']!['$_id-2026-12-25.zip'] = next;
      expect(entry(await run(26)).version, '2026-12-25');
    });

    test('an id of an author stays with the commentary', () async {
      await publish(commentaryZip({'MRK': _mark}));

      final first = await run(24);
      final second = await run(25, brokenAuthors: {_id: 'not read'});
      expect(entry(second), entry(first));
      expect(second.report.failed[_id]!.single, contains('a commentary'));
      expect(second.editionDigests, first.editionDigests);

      final third = await run(26, brokenEditions: {_id: 'not read'});
      expect(entry(third), entry(first));
      expect(third.report.failed[_id]!.join(), contains('a commentary'));
      expect(third.editionDigests, first.editionDigests);
      expect(third.deletions, isEmpty);
      expect(catalogExitCode(third.report), redRunExitCode);

      // Исправное издание могло бы собраться — и всё равно не собирается.
      _edition(root);
      final uploads = publisher.uploads.length;
      final editions = scanEditions(root);
      expect(editions.broken, isEmpty);
      final fourth = await run(27, editions: editions.editions);
      expect(entry(fourth), entry(first));
      expect(fourth.report.failed[_id]!.join(), contains('a commentary'));
      expect(fourth.editionDigests, first.editionDigests);
      expect(fourth.deletions, isEmpty);
      expect(publisher.uploads, hasLength(uploads));
      expect(catalogExitCode(fourth.report), redRunExitCode);
    });

    test('a module with the id of a commentary is not lost', () async {
      await publish(commentaryZip({'MRK': _mark}));
      final own = entry(await run(24));
      final uploads = publisher.uploads.length;
      // Противоречивый указатель: два модуля с одним id, в любом порядке.
      for (final modules in [
        [own, ..._foreignIndex.modules],
        [..._foreignIndex.modules, own],
      ]) {
        final index = CatalogIndex(
          format: catalogIndexFormat,
          catalog: 'hisbible',
          name: 'HisBible',
          updated: '2026-12-01',
          modules: modules,
        );

        expect(
          commentaryIdHolder(
            _id,
            index: index,
            editionIds: const {},
            authorIds: const {},
            tableIds: const {},
          ),
          'a module of ebible in the index',
        );
        file('index/index.json').writeAsStringSync(index.toJson());
        final result = await run(25);
        expect(result.report.failed[_id]!.join(), contains('of ebible'));
        expect(publisher.uploads, hasLength(uploads));
      }
    });

    test('an id of a withdrawn module is not taken', () async {
      final zip = commentaryZip({'MRK': _mark});
      expect(await publish(zip), 0);
      final uploads = publisher.uploads.length;
      file('index/index.json')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(_foreignIndex.toJson());
      final gone = (await run(24)).index.withdrawn;
      expect(gone.single.id, _id);

      final result = await run(25);

      expect(
        result.report.failed[_id]!.join(),
        contains('a module withdrawn from the catalog'),
      );
      expect(result.index.modules, isEmpty);
      expect(result.index.withdrawn.single.since, gone.single.since);
      expect(publisher.uploads, hasLength(uploads));
      expect(catalogExitCode(result.report), redRunExitCode);

      file(commentariesLockPath).deleteSync();
      expect(await publish(zip, dryRun: true), 1);
      expect('$err', contains('a module withdrawn from the catalog'));
    });

    test('a book that the lock names withdrawn is not built', () async {
      await publish(commentaryZip({'MRK': _mark, 'LUK': _luke}));
      final first = await run(24);
      final uploads = publisher.uploads.length;
      // Луку вписали в запись руками, архив прежний.
      final lock = file(commentariesLockPath);
      final locked = parseCommentariesLock(lock.readAsStringSync())[_id]!;
      lock.writeAsStringSync(
        commentariesLockToJson({
          _id: CommentarySource(
            url: locked.url,
            sha256: locked.sha256,
            version: locked.version,
            published: locked.published,
            withdrawn: const ['LUK'],
          ),
        }),
      );

      final second = await run(25);

      expect(second.report.failed[_id]!.single, contains('LUK withdrawn'));
      expect(entry(second), entry(first));
      expect(publisher.uploads, hasLength(uploads));
      expect(catalogExitCode(second.report), redRunExitCode);

      // Архив без Луки собирается и во второй раз не нужен.
      final next = commentaryZip(
        {'MRK': _mark},
        about: {
          'version': '2026-12-25',
          'withdrawn': ['LUK'],
        },
      );
      expect(await publish(next), 0, reason: '$err');
      expect(entry(await run(26)).books, (ot: 0, nt: 1, dc: 0));
      expect((await run(27)).report.unchanged, [_id]);
    });

    test('an id of another module is never taken', () async {
      await publish(commentaryZip({'MRK': _mark}));
      final uploads = publisher.uploads.length;
      void refused(CatalogRun result, String holder) {
        expect(result.report.failed[_id]!.join(), contains(holder));
        expect(result.report.built, isNot(contains(_id)));
        expect(result.editionDigests, isEmpty);
        expect(result.deletions, isEmpty);
        expect(catalogExitCode(result.report), redRunExitCode);
        expect(publisher.uploads, hasLength(uploads));
      }

      refused(
        await run(24, brokenAuthors: {_id: 'not read'}),
        "an author's translation",
      );
      refused(await run(24, brokenEditions: {_id: 'not read'}), 'an edition');
      refused(
        await run(24, translations: const [_row]),
        'a translation of eBible.org',
      );

      // Модуль eBible, которого в таблице уже нет, отзывается, а не
      // подменяется толкованием.
      file('index/index.json').writeAsStringSync(_foreignIndex.toJson());
      final result = await run(24);
      expect(
        result.report.failed[_id]!.join(),
        contains('a module of ebible in the index'),
      );
      expect(result.index.modules, isEmpty);
      expect(publisher.uploads, hasLength(uploads));

      // Модулю CrossWire id оставлен и тогда, когда его ещё нет в указателе.
      const crosswire = 'crosswire-clarke';
      final lock = file(commentariesLockPath);
      lock.writeAsStringSync(
        lock.readAsStringSync().replaceAll('"$_id"', '"$crosswire"'),
      );
      expect(
        (await run(24)).report.failed[crosswire]!.join(),
        contains('a CrossWire module'),
      );
      expect(publisher.uploads, hasLength(uploads));
    });

    test('a private archive in the lock is not built', () async {
      await publish(commentaryZip({'MRK': _mark}));
      final zip = commentaryZip({'MRK': _mark}, about: {'private': true});
      publisher.releases['commentaries']!['$_id-2026-12-23.zip'] = zip;
      final lock = parseCommentariesLock(
        file(commentariesLockPath).readAsStringSync(),
      )[_id]!;
      file(commentariesLockPath).writeAsStringSync(
        commentariesLockToJson({
          _id: CommentarySource(
            url: lock.url,
            sha256: sha256.convert(zip).toString(),
            version: lock.version,
            published: lock.published,
          ),
        }),
      );

      final result = await run(24);

      expect(result.index.modules, isEmpty);
      expect(result.report.failed[_id]!.single, contains('private'));
      expect(publisher.uploads, hasLength(1));
    });

    test('an archive in use is not deleted', () async {
      await publish(commentaryZip({'MRK': _mark}));
      file(pendingDeletionsPath)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(
          deletionsToJson([
            (release: 'commentaries', asset: '$_id-2026-12-23.zip'),
          ]),
        );

      final result = await run(24);

      expect(publisher.deletes, isEmpty);
      expect(result.deletions, isEmpty);
      expect(result.report.built, [_id]);
    });

    test('an archive taken out of the lock withdraws the module', () async {
      await publish(commentaryZip({'MRK': _mark}));
      await run(24);
      file(commentariesLockPath).writeAsStringSync('{}');

      final result = await run(25);

      expect(result.index.modules, isEmpty);
      expect(result.index.withdrawn.single.id, _id);
      expect(result.editionDigests, isEmpty);
    });
  });

  test('withdrawing a book: a failed deletion is seen and retried', () async {
    await publish(commentaryZip({'MRK': _mark, 'LUK': _luke}));
    await run(24);
    push();
    expect(await check(), [contains('names no withdrawn books')]);

    // Новый архив без Луки; прежний файл ещё в выпуске.
    final zip = commentaryZip(
      {'MRK': _mark},
      about: {
        'version': '2026-12-25',
        'withdrawn': ['LUK'],
      },
    );
    expect(await publish(zip, now: DateTime.utc(2026, 12, 25)), 0);
    const oldZip = 'commentaries/$_id-2026-12-23.zip';
    const oldModule = 'build-2026-12-24/$_id-2026-12-23.hb';
    expect(parseDeletions(file(pendingDeletionsPath).readAsStringSync()), [
      (release: 'commentaries', asset: '$_id-2026-12-23.zip'),
    ]);

    push();
    expect(
      await check(),
      contains('LUK is in the module $_release/$oldModule'),
      reason: 'the build has not run',
    );

    // Прогон сразу удаляет архив, но GitHub отказывает.
    publisher.brokenDeletes.add(oldZip);
    final result = await run(25);
    expect(entry(result).books, (ot: 0, nt: 1, dc: 0));
    expect(result.report.deletionProblems.single, contains('cannot delete'));
    expect(
      await check(),
      contains(contains('the index the apps read names')),
      reason: 'not pushed',
    );
    push();
    expect(
      await check(),
      unorderedEquals([
        'still served: $_release/$oldZip',
        'still served: $_release/$oldModule',
        'still in the releases: $oldZip',
        'still in the releases: $oldModule',
      ]),
    );

    // Удаление вручную срывается на первом файле, второй уходит.
    Future<List<String>> apply() => applyDeletions(
      parseDeletions(file(pendingDeletionsPath).readAsStringSync()),
      publisher,
      used: usedAssets(
        CatalogIndex.parse(file('index/index.json').readAsStringSync()),
        const SourcesLock({}),
        parseCommentariesLock(file(commentariesLockPath).readAsStringSync()),
      ),
    );
    expect(await apply(), hasLength(1));
    expect(
      await check(),
      unorderedEquals([
        'still served: $_release/$oldZip',
        'still in the releases: $oldZip',
      ]),
    );
    publisher.brokenDeletes.clear();
    expect(await apply(), isEmpty);
    expect(await check(), isEmpty);

    // Модуль прогона, который не дошёл до записи, истории неизвестен.
    publisher.releases['build-2026-12-25']!['$_id-2026-12-24.hb'] = [1];
    expect(await check(), [
      'still in the releases: build-2026-12-25/$_id-2026-12-24.hb',
    ]);
  });

  test('a book withdrawn before is looked for too', () async {
    void record(List<int> zip, String version, List<String> withdrawn) {
      (publisher.releases['commentaries'] ??= {})['$_id-$version.zip'] = zip;
      file(commentariesLockPath)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(
          commentariesLockToJson({
            _id: CommentarySource(
              url: '$_release/commentaries/$_id-$version.zip',
              sha256: sha256.convert(zip).toString(),
              version: version,
              published: '2026-12-24',
              withdrawn: withdrawn,
            ),
          }),
        );
    }

    List<int> archive(
      String version,
      Map<String, List<Map<String, Object?>>> books,
      List<String> withdrawn,
    ) => commentaryZip(
      books,
      about: {'version': version, 'withdrawn': withdrawn},
    );
    record(archive('2026-12-22', {'MRK': _mark}, ['LUK']), '2026-12-22', [
      'LUK',
    ]);
    await run(22);
    push();
    // Запись мимо `--publish-commentary`: Лука вернулся, изъят Иоанн.
    record(
      archive('2026-12-23', {'MRK': _mark, 'LUK': _luke}, ['JHN']),
      '2026-12-23',
      ['JHN'],
    );
    final result = await run(23);
    push();

    expect(
      await check(),
      containsAll([
        'LUK is in the archive $_release/commentaries/$_id-2026-12-23.zip',
        'LUK is in the module ${entry(result).url}',
      ]),
    );
  });

  test('the command reads the lock', () async {
    file('index/index.json')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(_foreignIndex.toJson());
    await publish(commentaryZip({'MRK': _mark}, about: {'id': 'other'}));
    final locked = file(commentariesLockPath).readAsStringSync();
    file(commentariesLockPath)
        .writeAsStringSync(locked.replaceAll('"other"', '"$_id"'));
    file('t.csv')
        .writeAsStringSync('${requiredTranslationColumns.join(',')}\n');

    final result = await Process.run(Platform.resolvedExecutable, [
      p.absolute('bin', 'build.dart'),
      ...['--csv', 't.csv', '--dry-run', '--allow-mass-withdrawal'],
    ], workingDirectory: root.path);

    expect(result.exitCode, redRunExitCode, reason: '${result.stderr}');
    expect(
      file('out/dry-run/report.md').readAsStringSync(),
      contains('$commentariesLockPath: the id $_id belongs to'),
    );
  });

  test('a withdrawn module needs no current files', () async {
    await publish(commentaryZip({'MRK': _mark}));
    await run(24);
    push();
    file(commentariesLockPath).writeAsStringSync('{}');
    await run(25);
    push();
    expect(await check(), hasLength(4));

    publisher.releases.clear();
    expect(await check(), isEmpty);
  });

  test('an unknown module is not a finished withdrawal', () async {
    await run(24);
    push();

    expect(check, throwsA(isA<PublishException>()));
  });

  test('the lock refuses entries that the run could not use', () {
    String lock(Map<String, Object?> change) => jsonEncode({
      _id: {
        'url': '$_release/commentaries/$_id-2026-12-23.zip',
        'sha256': 'a',
        'version': '2026-12-23',
        'published': '2026-12-24',
        'withdrawn': <String>[],
        ...change,
      },
    });
    expect(parseCommentariesLock(lock({})), hasLength(1));
    for (final change in [
      {'url': 'https://example.com/a.zip'},
      {'version': 'x'},
      {'sha256': 1},
      {'withdrawn': null},
      {
        'withdrawn': [1],
      },
    ]) {
      expect(
        () => parseCommentariesLock(lock(change)),
        throwsFormatException,
        reason: '$change',
      );
    }
  });
}
