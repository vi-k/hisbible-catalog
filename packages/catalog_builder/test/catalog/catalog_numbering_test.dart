import 'dart:io';

import 'package:archive/archive.dart';
import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'catalog_run_test.dart' show FakeFetcher, FakePublisher;

// Последние стихи глав 2 Коринфянам по общему счёту. В еврейско-греческом
// счёте глава 13 — из 13 стихов: тот, где их 13, читают по нему.
const _corinthians = [24, 17, 18, 18, 21, 18, 16, 24, 15, 18, 33, 21, 14];

// Архив USFM с 2 Коринфянам из глав [lengths] и, если [genesis], Бытием 1
// из стольких стихов.
List<int> _zip(List<int> lengths, int genesis) {
  String book(String code, List<int> chapters) => [
    '\\id $code',
    '\\h $code',
    for (final (chapter, last) in chapters.indexed) ...[
      '\\c ${chapter + 1}',
      r'\p',
      for (var verse = 1; verse <= last; verse++) '\\v $verse Verse $verse.',
    ],
  ].join('\n');

  return ZipEncoder().encodeBytes(
    Archive()
      ..addFile(ArchiveFile.string('70-2CO.usfm', book('2CO', lengths)))
      ..addFile(ArchiveFile.string('02-GEN.usfm', book('GEN', [genesis]))),
  );
}

void main() {
  late Directory work;
  late FakePublisher publisher;
  late FakeFetcher fetcher;

  setUp(() {
    work = Directory.systemTemp.createTempSync('catalog_numbering_test');
    addTearDown(() => work.deleteSync(recursive: true));
    publisher = FakePublisher();
    fetcher = FakeFetcher(publisher);
  });

  // Перевод [id] на eBible, где в 2 Кор 13 — [last] стихов, а в Быт 1 —
  // [genesis].
  EbibleTranslation offer(
    String id, {
    String date = '2026-09-01',
    int last = 14,
    int genesis = 31,
  }) {
    final lengths = [..._corinthians.take(12), last];
    fetcher.ebible[ebibleSourceUrl(id)] = _zip(lengths, genesis);

    return EbibleTranslation(
      languageCode: 'eng',
      translationId: id,
      languageName: 'English',
      languageNameInEnglish: 'English',
      title: 'Bible $id',
      description: 'About $id',
      redistributable: true,
      copyright: '© $id',
      updateDate: date,
      publicationUrl: 'https://ebible.org/$id/',
      otVerses: genesis,
      ntVerses: lengths.reduce((a, b) => a + b),
      dcVerses: 0,
      textDirection: WritingDirection.ltr,
      downloadable: true,
      shortTitle: id,
      script: 'Latin',
    );
  }

  Future<CatalogRun> run(
    List<EbibleTranslation> translations, {
    CatalogRun? after,
    Map<String, NumberingRecord>? numbering,
    Map<String, HeldNumbering>? held,
    int month = 12,
    int? limit,
    Set<String> rebuild = const {},
  }) => runCatalogBuild(
    pause: (_) async {},
    translations: translations,
    previous: after?.index ?? CatalogIndex.empty(),
    lock: after?.lock ?? const SourcesLock({}),
    pending: after?.deletions ?? const [],
    numbering: numbering ?? after?.numbering ?? const {},
    numberingHeld: held ?? after?.numberingHeld ?? const {},
    overrides: const Overrides(),
    fetcher: fetcher,
    publisher: publisher,
    work: work,
    now: DateTime.utc(2026, month),
    limit: limit,
    rebuild: rebuild,
  );

  // Задержанные версии прогона [result] с подтверждённой переменой.
  Map<String, HeldNumbering> allow(CatalogRun result) => {
    for (final MapEntry(:key, :value) in result.numberingHeld.entries)
      key: value.allow(),
  };

  String version(CatalogRun result, String id) =>
      result.index.modules.singleWhere((module) => module.id == id).version;

  test('a first version goes out and is recorded', () async {
    final result = await run([offer('aaa')]);

    final record = result.numbering['aaa']!;
    expect(record.version, '2026-09-01');
    expect(record.numbering.toJson(), {
      'GEN': 'eng 31',
      '2CO': 'eng ${_corinthians.join(' ')}',
    });
    expect(result.numberingHeld, isEmpty);
    expect(result.report.numberingHeld, isEmpty);
    expect(catalogExitCode(result.report), 0);
  });

  test('the same numbering goes out and renews the record', () async {
    final first = await run([offer('aaa')], month: 11);

    final second = await run([
      offer('aaa', date: '2026-10-01', genesis: 30),
    ], after: first);

    expect(second.report.built, ['aaa']);
    expect(second.numbering['aaa']!.version, '2026-10-01');
    expect(second.numbering['aaa']!.numbering.toJson()['GEN'], 'eng 30');
  });

  test('another numbering is held, the rest is built', () async {
    final first = await run([offer('aaa'), offer('bbb')], month: 11);

    final second = await run([
      offer('aaa', date: '2026-10-01', last: 13),
      offer('bbb', date: '2026-10-01'),
    ], after: first);

    expect(second.report.built, ['bbb']);
    expect(second.report.failed, isEmpty);
    expect(version(second, 'aaa'), '2026-09-01');
    expect(second.numbering['aaa'], same(first.numbering['aaa']));
    expect(publisher.files('build-2026-12-01'), ['bbb-2026-10-01.hb']);
    expect(
      second.deletions,
      isNot(
        contains((release: 'build-2026-11-01', asset: 'aaa-2026-09-01.hb')),
      ),
    );
    final held = second.numberingHeld['aaa']!;
    expect(held.allowed, isFalse);
    const accept = 'dart run catalog_builder:build --accept-numbering';
    expect(second.report.numberingHeld, {
      'aaa': [
        '2CO 13: eng → org (14 → 13 verses)',
        'if this is right: $accept aaa ${held.fingerprint}',
      ],
    });
    expect(catalogExitCode(second.report), redRunExitCode);
    expect(
      second.report.toMarkdown(),
      allOf(
        contains('\n**Numbering changed: aaa. The previous version stays; '),
        contains('\n## Numbering changed\n\n### `aaa`\n\n- 2CO 13: eng → org '),
      ),
    );

    // Без подтверждения — то же и в следующем прогоне.
    final third = await run([
      offer('aaa', date: '2026-10-01', last: 13),
      offer('bbb', date: '2026-10-01'),
    ], after: second);
    expect(version(third, 'aaa'), '2026-09-01');
    expect(third.numberingHeld['aaa']!.fingerprint, held.fingerprint);
    expect(third.report.numberingHeld.keys, ['aaa']);
  });

  test('an allowed version goes first, past the limit', () async {
    final first = await run([offer('zzz')], month: 11);
    final changed = offer('zzz', date: '2026-10-01', last: 13);
    final second = await run([changed], after: first);

    final third = await run(
      [offer('aaa'), changed],
      after: second,
      held: allow(second),
      limit: 0,
    );

    expect(third.report.built, ['zzz']);
    expect(third.report.waiting, ['aaa']);
    expect(version(third, 'zzz'), '2026-10-01');
    expect(third.numberingHeld, isEmpty);
    expect(third.numbering['zzz']!.numbering.toJson()['2CO'], endsWith(' 13'));
    expect(catalogExitCode(third.report), 0);
  });

  test('a rebuilt module held on the same date goes out as next', () async {
    final first = await run([offer('aaa')], month: 11);
    // Дата прежняя, а счёт выпущенной другой: так бывает после правки кода.
    final numbering = {
      'aaa': NumberingRecord(
        '2026-09-01',
        Numbering.fromJson({
          '2CO': 'eng ${_corinthians.join(' ')}=org',
        }, 'test'),
      ),
    };

    final second = await run(
      [offer('aaa')],
      after: first,
      numbering: numbering,
      rebuild: {'aaa'},
    );
    expect(second.report.numberingHeld['aaa']!.first, contains('org → eng'));
    // Подтверждённую прогон соберёт сам: просить снова не нужно.
    expect(second.report.rebuildMissed, isEmpty);

    final third = await run([offer('aaa')], after: second, held: allow(second));
    expect(third.report.built, ['aaa']);
    expect(version(third, 'aaa'), '2026-09-01.1');
    expect(third.numberingHeld, isEmpty);
  });

  test('allowing one change does not allow another', () async {
    final first = await run([offer('aaa')], month: 11);
    final second = await run([
      offer('aaa', date: '2026-10-01', last: 13),
    ], after: first);
    // Подтвердили другое чтение: перемены 2 Кор 13 в нём нет.
    final seen = {
      'aaa': HeldNumbering(
        fingerprint: '00000000',
        numbering: first.numbering['aaa']!.numbering,
        allowed: true,
      ),
    };

    final third = await run(
      [offer('aaa', date: '2026-10-02', last: 13)],
      after: second,
      held: seen,
    );

    expect(third.report.built, isEmpty);
    expect(third.report.numberingHeld.keys, ['aaa']);
    expect(third.numberingHeld['aaa']!.allowed, isFalse);
  });

  test('the publisher took the change back', () async {
    final first = await run([offer('aaa')], month: 11);
    final second = await run([
      offer('aaa', date: '2026-10-01', last: 13),
    ], after: first);

    final third = await run([offer('aaa', date: '2026-10-02')], after: second);

    expect(third.report.built, ['aaa']);
    expect(third.numberingHeld, isEmpty);
  });

  test('a module of the catalog without a record is held', () async {
    final first = await run([offer('aaa')], month: 11);
    final update = offer('aaa', date: '2026-10-01');

    final second = await run([update], after: first, numbering: {});

    expect(second.report.built, isEmpty);
    expect(
      second.report.numberingHeld['aaa']!.first,
      contains('does not remember'),
    );

    final third = await run([update], after: second, held: allow(second));
    expect(third.report.built, ['aaa']);
    expect(third.numbering['aaa']!.version, '2026-10-01');
  });

  test('a record of another version does not let a change out', () async {
    // У читателей 13 стихов, а запись осталась о прежней версии, где их 14:
    // новая версия с 14 сошлась бы с нею.
    final first = await run([offer('aaa', last: 13)], month: 11);
    final other = await run([offer('ccc')], month: 11);
    final stale = {
      'aaa': NumberingRecord('2026-08-01', other.numbering['ccc']!.numbering),
    };

    final second = await run(
      [offer('aaa', date: '2026-10-01')],
      after: first,
      numbering: stale,
    );

    expect(second.report.built, isEmpty);
    expect(
      second.report.numberingHeld['aaa']!.first,
      contains('does not remember'),
    );
  });

  test('the record of a withdrawn module waits for its return', () async {
    final first = await run([offer('aaa'), offer('bbb')], month: 11);
    final second = await run([offer('bbb')], after: first);
    expect(second.index.withdrawn.single.id, 'aaa');
    expect(second.numbering['aaa'], same(first.numbering['aaa']));

    final back = offer('aaa', date: '2026-10-01', last: 13);
    final third = await run([back, offer('bbb')], after: second);
    expect(third.report.numberingHeld.keys, ['aaa']);
    expect(third.index.withdrawn.single.id, 'aaa');

    // Задержанная версия уходит вместе с изданием.
    final fourth = await run([offer('bbb')], after: third);
    expect(fourth.numberingHeld, isEmpty);
    expect(fourth.numbering['aaa'], same(first.numbering['aaa']));
  });

  test('a version that did not upload leaves the record', () async {
    final first = await run([offer('aaa')], month: 11);
    publisher.broken = (asset) => asset.endsWith('.hb');

    final second = await run([offer('aaa', date: '2026-10-01')], after: first);

    expect(second.report.failed.keys, ['aaa']);
    expect(second.numbering['aaa'], same(first.numbering['aaa']));
  });

  group('commands', () {
    late Directory root;
    late StringBuffer out;
    late StringBuffer err;

    setUp(() {
      root = Directory(p.join(work.path, 'repository'))..createSync();
      out = StringBuffer();
      err = StringBuffer();
    });

    void write(String path, String text) => File(p.join(root.path, path))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);

    // Файлы репозитория после прогона [result].
    void save(CatalogRun result) {
      write('index/index.json', result.index.toJson());
      write(numberingLockPath, numberingLockToJson(result.numbering));
      write(numberingHeldPath, numberingHeldToJson(result.numberingHeld));
    }

    test('accept allows only the version it names', () async {
      final first = await run([offer('aaa')], month: 11);
      final changed = offer('aaa', date: '2026-10-01', last: 13);
      final second = await run([changed], after: first);
      save(second);
      final fingerprint = second.numberingHeld['aaa']!.fingerprint;
      final before = File(p.join(root.path, numberingLockPath))
          .readAsStringSync();

      expect(acceptNumbering(root, 'bbb', fingerprint, out: out, err: err), 1);
      expect(acceptNumbering(root, 'aaa', '00000000', out: out, err: err), 1);
      expect(readNumberingHeld(root)['aaa']!.allowed, isFalse);
      expect(
        '$err',
        allOf(contains('no held version of bbb'), contains('not')),
      );

      expect(acceptNumbering(root, 'aaa', fingerprint, out: out, err: err), 0);
      expect(
        '$out',
        startsWith('allowed: aaa: 2CO 13: eng → org (14 → 13 verses)\n'),
      );
      // Запись говорит о том, что у читателей: она прежняя.
      expect(
        File(p.join(root.path, numberingLockPath)).readAsStringSync(),
        before,
      );
      final third = await run(
        [changed],
        after: second,
        held: readNumberingHeld(root),
      );
      expect(third.report.built, ['aaa']);
    });

    test('accept takes a version held by a dry run', () async {
      final first = await run([offer('aaa')], month: 11);
      save(first);
      final second = await run([
        offer('aaa', date: '2026-10-01', last: 13),
      ], after: first);
      write(dryRunNumberingHeldPath, numberingHeldToJson(second.numberingHeld));
      final fingerprint = second.numberingHeld['aaa']!.fingerprint;

      expect(acceptNumbering(root, 'aaa', '00000000', out: out, err: err), 1);
      expect(acceptNumbering(root, 'aaa', fingerprint, out: out, err: err), 0);

      expect(readNumberingHeld(root)['aaa']!.allowed, isTrue);
    });

    test('the rules read the records again', () async {
      final record = NumberingRecord(
        '1',
        // Глава 13 из 13 стихов при счёте книги `eng` — по еврейскому
        // счёту; запись сделана, когда правила этого не знали.
        Numbering.fromJson({
          '2CO': 'eng ${_corinthians.take(12).join(' ')} 13',
        }, 'test'),
      );
      write(numberingLockPath, numberingLockToJson({'aaa': record}));

      expect(rereadNumbering(root, out: out), 0);

      expect(
        '$out',
        allOf(
          contains('aaa: 2CO 13: eng → org (the same number of verses'),
          contains(
            'read again 1, rewritten 1, of them count verses '
            'differently 1',
          ),
        ),
      );
      expect(
        readNumberingLock(root)['aaa']!.numbering.toJson()['2CO'],
        endsWith(' 13=org'),
      );
    });

    test('the rules keep what was allowed while it is the same', () async {
      final first = await run([offer('aaa')], month: 11);
      final changed = offer('aaa', date: '2026-10-01', last: 13);
      final second = await run([changed], after: first);
      save(second);
      write(numberingHeldPath, numberingHeldToJson(allow(second)));

      expect(rereadNumbering(root, out: out), 0);

      final held = readNumberingHeld(root)['aaa']!;
      expect(held.allowed, isTrue);
      expect(held.fingerprint, second.numberingHeld['aaa']!.fingerprint);
    });

    test('fill reads the released modules without a record', () async {
      final result = await run([offer('aaa'), offer('bbb'), offer('ccc')]);
      save(result);
      write(
        numberingLockPath,
        numberingLockToJson({
          'aaa': result.numbering['aaa']!,
          // Запись о прежней версии: модуль читается заново.
          'bbb': NumberingRecord(
            '2026-08-01',
            result.numbering['bbb']!.numbering,
          ),
        }),
      );
      fetcher.calls.clear();

      expect(
        await fillNumbering(root, fetcher: fetcher, out: out, err: err),
        0,
      );
      expect(fetcher.calls, hasLength(2));
      expect(
        numberingLockToJson(readNumberingLock(root)),
        numberingLockToJson(result.numbering),
      );
      expect('$out', contains('read 2, failed 0, records 3'));

      // Испорченный файл — ошибка, остальные записаны.
      write(numberingLockPath, '{}');
      publisher.releases['build-2026-12-01']!['bbb-2026-09-01.hb'] = [1];
      expect(
        await fillNumbering(root, fetcher: fetcher, out: out, err: err),
        1,
      );
      expect('$err', contains('cannot read bbb: FormatException: sha256'));
      expect(readNumberingLock(root).keys, ['aaa', 'ccc']);
    });

    test('a module built by hand is checked too', () async {
      final first = await run([offer('aaa')], month: 11);
      save(first);
      final path = p.join(work.path, 'own.hb');
      writeBibleFixture(
        path,
        books: const [FixtureBook(540, '2 Кор')],
        schemes: const {540: VerseScheme.org},
        verses: {
          for (var verse = 1; verse <= 13; verse++) (540, 13, verse): 'стих',
        },
      );

      expect(checkNumbering(root, 'new', path, out: out), isTrue);
      expect(checkNumbering(root, 'aaa', path, out: out), isFalse);
      final held = readNumberingHeld(root)['aaa']!;
      expect(
        '$out',
        allOf(
          contains('2CO 13: eng → org (14 → 13 verses)'),
          contains('--accept-numbering aaa ${held.fingerprint}'),
        ),
      );
      acceptNumbering(root, 'aaa', held.fingerprint, out: out, err: err);
      expect(checkNumbering(root, 'aaa', path, out: out), isTrue);
    });
  });
}
