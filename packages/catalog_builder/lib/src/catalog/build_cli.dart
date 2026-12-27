import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:catalog_builder/src/author/author_archive.dart';
import 'package:catalog_builder/src/author/author_build.dart';
import 'package:catalog_builder/src/author/author_source.dart';
import 'package:catalog_builder/src/build/module_build.dart';
import 'package:catalog_builder/src/catalog/catalog_index.dart';
import 'package:catalog_builder/src/catalog/catalog_run.dart';
import 'package:catalog_builder/src/catalog/deletions.dart';
import 'package:catalog_builder/src/catalog/fetcher.dart';
import 'package:catalog_builder/src/catalog/fonts.dart';
import 'package:catalog_builder/src/catalog/numbering_commands.dart';
import 'package:catalog_builder/src/catalog/numbering_lock.dart';
import 'package:catalog_builder/src/catalog/overrides.dart';
import 'package:catalog_builder/src/catalog/publisher.dart';
import 'package:catalog_builder/src/catalog/report.dart';
import 'package:catalog_builder/src/catalog/sources_lock.dart';
import 'package:catalog_builder/src/commentary/commentaries_lock.dart';
import 'package:catalog_builder/src/commentary/commentary_build.dart';
import 'package:catalog_builder/src/commentary/commentary_publish.dart';
import 'package:catalog_builder/src/commentary/withdrawal_check.dart';
import 'package:catalog_builder/src/crosswire/crosswire_build.dart';
import 'package:catalog_builder/src/ebible/translations_csv.dart';
import 'package:catalog_builder/src/edition/edition_build.dart';
import 'package:catalog_builder/src/edition/editions_lock.dart';
import 'package:catalog_builder/src/openbible/openbible_build.dart';
import 'package:catalog_builder/src/text_helpers.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;

/// Команда `dart run catalog_builder:build` с аргументами [args]; вывод —
/// в [out] и [err], по умолчанию `stdout` и `stderr`.
///
/// Режимы и ключи описаны в `bin/build.dart`. Возвращает код выхода:
/// 0 — готово, 1 — не собрано или не всё удалено,
/// [redRunExitCode] — прогон записал свои файлы, но должен покраснеть
/// (отказ от массового отзыва, несобранный `--rebuild`, несобранное
/// издание или модуль автора, задержанная из-за счёта стихов версия),
/// 64 — неверные аргументы.
Future<int> runBuildCli(
  List<String> args, {
  StringSink? out,
  StringSink? err,
}) => _Cli(out ?? stdout, err ?? stderr).run(args);

/// Адрес таблицы переводов [csv], если это адрес http(s); иначе `null`,
/// и [csv] — путь к файлу.
Uri? csvAddress(String csv) {
  final uri = Uri.tryParse(csv);

  return uri != null && (uri.isScheme('http') || uri.isScheme('https'))
      ? uri
      : null;
}

/// Код выхода прогона, который записал указатель, список исходников
/// и отчёт, но должен покраснеть: отказался от массового отзыва,
/// не собрал id из `--rebuild`, издание или модуль автора, задержал версию
/// с другим счётом стихов. Сборка `build` коммитит записанное и только потом
/// падает с причинами из отчёта.
const int redRunExitCode = 3;

/// Код выхода прогона каталога, который дошёл до отчёта [report]: 0 или
/// [redRunExitCode], если прогон отказался от массового отзыва, не собрал
/// id из `--rebuild`, не собрал издание или модуль автора или задержал
/// версию с другим счётом стихов.
int catalogExitCode(BuildReport report) =>
    report.withdrawalRefused == null &&
        report.rebuildMissed.isEmpty &&
        report.editionsFailed.isEmpty &&
        report.authorsFailed.isEmpty &&
        report.numberingHeld.isEmpty
    ? 0
    : redRunExitCode;

const _usage =
    'usage:\n'
    '  dart run catalog_builder:build [--csv <path or url>] [--limit <N>] '
    '[--deadline <minutes>] [--rebuild <id>]... '
    '[--rebuild-before <YYYY-MM-DD>] '
    '[--allow-mass-withdrawal] [--dry-run] [--work <dir>]\n'
    '  dart run catalog_builder:build --one <zip> --csv <csv> '
    '[--out <file>]\n'
    '  dart run catalog_builder:build --apply-deletions <deletions.json>\n'
    '  dart run catalog_builder:build --openbible <out.hb> '
    '[--accept-new-source]\n'
    '  dart run catalog_builder:build --crosswire <module> <out.hb> '
    '[--accept-new-source]\n'
    '  dart run catalog_builder:build --commentary <zip> <out.hb>\n'
    '  dart run catalog_builder:build --publish-commentary <zip> [--csv <csv>] '
    '[--dry-run]\n'
    '  dart run catalog_builder:build --check-withdrawal <id>\n'
    '  dart run catalog_builder:build --edition <dir> <out.hb>\n'
    '  dart run catalog_builder:build --author <id> <zip> <out.hb>\n'
    '  dart run catalog_builder:build --accept-numbering <id> <fingerprint>\n'
    '  dart run catalog_builder:build --accept-numbering --rules\n'
    '  dart run catalog_builder:build --fill-numbering';

const _defaultCsv = 'https://ebible.org/Scriptures/translations.csv';

final _datedId = RegExp(r'^(.+)-\d{4}-\d{2}-\d{2}$');

// Сколько ждать архив и модуль толкования: это десятки мегабайт, а команды
// запускает человек со своей сетью.
const _largeFile = Duration(minutes: 15);

/// Ключ в `options`, под которым [parseCliOptions] кладёт второе значение
/// `--crosswire <module> <out.hb>` — путь модуля; первое лежит под
/// `--crosswire`.
const crosswireOutKey = '--crosswire <out.hb>';

/// Ключ в `options`, под которым [parseCliOptions] кладёт второе значение
/// `--edition <dir> <out.hb>` — путь модуля; первое лежит под `--edition`.
const editionOutKey = '--edition <out.hb>';

/// Ключ в `options`, под которым [parseCliOptions] кладёт второе значение
/// `--commentary <zip> <out.hb>` — путь модуля; первое лежит под
/// `--commentary`.
const commentaryOutKey = '--commentary <out.hb>';

/// Ключ в `options`, под которым [parseCliOptions] кладёт второе значение
/// `--author <id> <zip> <out.hb>` — путь архива автора; первое лежит под
/// `--author`.
const authorZipKey = '--author <zip>';

/// Ключ в `options`, под которым [parseCliOptions] кладёт третье значение
/// `--author <id> <zip> <out.hb>` — путь модуля.
const authorOutKey = '--author <out.hb>';

/// Ключ в `options`, под которым [parseCliOptions] кладёт второе значение
/// `--accept-numbering <id> <fingerprint>` — отпечаток; первое лежит под
/// `--accept-numbering`.
const numberingFingerprintKey = '--accept-numbering <fingerprint>';

/// Разобранные аргументы сборки: ключи со значениями и флаги в
/// `options`, id из повторяемого ключа `--rebuild` в `rebuild`.
typedef CliOptions = ({Map<String, String> options, List<String> rebuild});

/// Разбирает аргументы [args] сборки: ключи со значениями, флаги
/// `--dry-run`, `--allow-mass-withdrawal` и `--accept-new-source` (значение —
/// пустая строка), повторяемый `--rebuild <id>`, `--crosswire`, `--edition`
/// и `--commentary` с двумя значениями (второе — под [crosswireOutKey],
/// [editionOutKey] и [commentaryOutKey]), `--author` с тремя (второе
/// и третье — под [authorZipKey] и [authorOutKey]), `--accept-numbering`
/// с двумя (второе — под [numberingFingerprintKey]) или с `--rules`, флаг
/// `--fill-numbering`;
/// незнакомый ключ, ключ без значения, повтор другого ключа, id `--rebuild`
/// не по [translationIdPattern] или `--rebuild-before` не датой `YYYY-MM-DD` —
/// `null`.
CliOptions? parseCliOptions(List<String> args) {
  const valued = {
    '--one',
    '--csv',
    '--out',
    '--limit',
    '--deadline',
    '--work',
    '--rebuild-before',
    '--apply-deletions',
    '--openbible',
    '--publish-commentary',
    '--check-withdrawal',
  };
  const flags = {
    '--dry-run',
    '--allow-mass-withdrawal',
    '--accept-new-source',
    '--fill-numbering',
  };
  final options = <String, String>{};
  final rebuild = <String>[];
  for (var i = 0; i < args.length; i++) {
    final key = args[i];
    if (options.containsKey(key)) {
      return null;
    }
    if (key == '--crosswire' && i + 2 < args.length) {
      options[key] = args[++i];
      options[crosswireOutKey] = args[++i];
    } else if (key == '--edition' && i + 2 < args.length) {
      options[key] = args[++i];
      options[editionOutKey] = args[++i];
    } else if (key == '--commentary' && i + 2 < args.length) {
      options[key] = args[++i];
      options[commentaryOutKey] = args[++i];
    } else if (key == '--author' && i + 3 < args.length) {
      options[key] = args[++i];
      options[authorZipKey] = args[++i];
      options[authorOutKey] = args[++i];
    } else if (key == '--accept-numbering' &&
        i + 1 < args.length &&
        args[i + 1] == '--rules') {
      options[key] = args[++i];
    } else if (key == '--accept-numbering' && i + 2 < args.length) {
      options[key] = args[++i];
      options[numberingFingerprintKey] = args[++i];
    } else if (key == '--rebuild' && i + 1 < args.length) {
      final id = args[++i];
      if (!translationIdPattern.hasMatch(id)) {
        return null;
      }
      rebuild.add(id);
    } else if (flags.contains(key)) {
      options[key] = '';
    } else if (valued.contains(key) && i + 1 < args.length) {
      final value = args[++i];
      if (key == '--rebuild-before' &&
          (!updateDatePattern.hasMatch(value) ||
              moduleVersionDate(value) == null)) {
        return null;
      }
      options[key] = value;
    } else {
      return null;
    }
  }

  return (options: options, rebuild: rebuild);
}

// Команда сборки с выводом в [_out] и [_err].
final class _Cli {
  _Cli(this._out, this._err);

  final StringSink _out;
  final StringSink _err;

  Future<int> run(List<String> args) async {
    final parsed = parseCliOptions(args);
    if (parsed == null) {
      return _badArguments();
    }
    final (:options, :rebuild) = parsed;
    if (rebuild.isNotEmpty &&
        (options.containsKey('--one') ||
            options.containsKey('--apply-deletions'))) {
      return _badArguments();
    }
    final accepted = options['--accept-numbering'];
    if (accepted != null) {
      final fingerprint = options[numberingFingerprintKey];
      if (rebuild.isNotEmpty ||
          options.length != (fingerprint == null ? 1 : 2)) {
        return _badArguments();
      }

      return _numbering(
        () => fingerprint == null
            ? rereadNumbering(Directory.current, out: _out)
            : acceptNumbering(
                Directory.current,
                accepted,
                fingerprint,
                out: _out,
                err: _err,
              ),
      );
    }
    if (options.containsKey('--fill-numbering')) {
      return rebuild.isEmpty && options.length == 1
          ? _numbering(_fillNumbering)
          : _badArguments();
    }
    final openBible = options['--openbible'];
    if (openBible != null) {
      return rebuild.isEmpty &&
              options.keys.every(
                (key) =>
                    const {'--openbible', '--accept-new-source'}.contains(key),
              )
          ? _openBible(openBible, options.containsKey('--accept-new-source'))
          : _badArguments();
    }
    final edition = options['--edition'];
    if (edition != null) {
      return rebuild.isEmpty && options.length == 2
          ? _edition(edition, options[editionOutKey]!)
          : _badArguments();
    }
    final commentary = options['--commentary'];
    if (commentary != null) {
      return rebuild.isEmpty && options.length == 2
          ? _commentary(commentary, options[commentaryOutKey]!)
          : _badArguments();
    }
    final published = options['--publish-commentary'];
    if (published != null) {
      return rebuild.isEmpty &&
              options.keys.every(
                (key) => const {
                  '--publish-commentary',
                  '--csv',
                  '--dry-run',
                }.contains(key),
              )
          ? _publishCommentary(
              published,
              options['--csv'] ?? _defaultCsv,
              options.containsKey('--dry-run'),
            )
          : _badArguments();
    }
    final withdrawal = options['--check-withdrawal'];
    if (withdrawal != null) {
      return rebuild.isEmpty && options.length == 1
          ? _checkWithdrawal(withdrawal)
          : _badArguments();
    }
    final author = options['--author'];
    if (author != null) {
      return rebuild.isEmpty && options.length == 3
          ? _author(author, options[authorZipKey]!, options[authorOutKey]!)
          : _badArguments();
    }
    final crossWire = options['--crosswire'];
    if (crossWire != null) {
      return rebuild.isEmpty &&
              options.keys.every(
                (key) => const {
                  '--crosswire',
                  crosswireOutKey,
                  '--accept-new-source',
                }.contains(key),
              )
          ? _crossWire(
              crossWire,
              options[crosswireOutKey]!,
              options.containsKey('--accept-new-source'),
            )
          : _badArguments();
    }
    if (options.containsKey('--accept-new-source')) {
      return _badArguments();
    }
    if (options.containsKey('--one')) {
      const allowed = {'--one', '--csv', '--out'};
      if (!options.keys.every(allowed.contains) ||
          !options.containsKey('--csv')) {
        return _badArguments();
      }

      return _one(options['--one']!, options['--csv']!, options['--out']);
    }
    final deletions = options['--apply-deletions'];
    if (deletions != null) {
      return options.length == 1 ? _applyDeletions(deletions) : _badArguments();
    }
    if (options.containsKey('--out')) {
      return _badArguments();
    }
    final limitText = options['--limit'] ?? '';
    final limit = limitText.isEmpty ? null : int.tryParse(limitText);
    if (limitText.isNotEmpty && (limit == null || limit < 0)) {
      return _badArguments();
    }
    final deadlineText = options['--deadline'] ?? '';
    final minutes = deadlineText.isEmpty ? null : int.tryParse(deadlineText);
    if (deadlineText.isNotEmpty && (minutes == null || minutes <= 0)) {
      return _badArguments();
    }

    final before = options['--rebuild-before'];
    final today = isoDate(DateTime.now().toUtc());
    if (before != null && before.compareTo(today) > 0) {
      _err.writeln(
        '--rebuild-before $before is after today ($today): the rebuild '
        'would never finish',
      );

      return _badArguments();
    }

    return _catalog(
      csv: options['--csv'] ?? _defaultCsv,
      limit: limit,
      deadline: minutes == null
          ? null
          : DateTime.now().toUtc().add(Duration(minutes: minutes)),
      rebuild: rebuild.toSet(),
      rebuildBefore: options['--rebuild-before'],
      allowMassWithdrawal: options.containsKey('--allow-mass-withdrawal'),
      dryRun: options.containsKey('--dry-run'),
      work: options['--work'] ?? p.join('out', 'work'),
    );
  }

  // Команда [command] над записями о счёте стихов; нечитаемый файл — код 1.
  Future<int> _numbering(FutureOr<int> Function() command) async {
    try {
      return await command();
    } on Exception catch (e) {
      _err.writeln('numbering: $e');

      return 1;
    }
  }

  Future<int> _fillNumbering() async {
    final fetcher = HttpFetcher(timeout: _largeFile);
    try {
      return await fillNumbering(
        Directory.current,
        fetcher: fetcher,
        out: _out,
        err: _err,
      );
    } finally {
      fetcher.close();
    }
  }

  // Код выхода команды, собравшей модуль [path] издания [id]: 0, а если
  // стихи он считает не так, как выпущенный, — [redRunExitCode].
  int _counted(String id, String path) =>
      checkNumbering(Directory.current, id, path, out: _out)
      ? 0
      : redRunExitCode;

  // Встроенный модуль ссылок OpenBible.info в [outPath].
  Future<int> _openBible(String outPath, bool acceptNewSource) async {
    final fetcher = HttpFetcher();
    try {
      return await runOpenBible(
        outPath,
        fetcher: fetcher,
        acceptNewSource: acceptNewSource,
        out: _out,
        err: _err,
      );
    } finally {
      fetcher.close();
    }
  }

  // Модуль Библии из издания в папке [dir] в [outPath]: ничего не выкладывает.
  Future<int> _edition(String dir, String outPath) async {
    final now = DateTime.now().toUtc();
    try {
      final edition = readEdition(Directory(dir));
      final outcome = await buildEdition(
        edition,
        outPath,
        version: isoDate(now),
        now: now,
      );
      _out.writeln(outcome.summary());
      for (final warning in outcome.warnings) {
        _out.writeln('warning: $warning');
      }

      return _counted(edition.id, outPath);
    } on FormatException catch (e) {
      _err.writeln('edition not built: ${e.message}');

      return 1;
    } on FileSystemException catch (e) {
      _err.writeln('edition not built: $e');

      return 1;
    }
  }

  // Модуль из архива толкования [zip] в [outPath]: ничего не выкладывает.
  int _commentary(String zip, String outPath) {
    try {
      final outcome = buildCommentary(
        File(zip).readAsBytesSync(),
        outPath,
        now: DateTime.now().toUtc(),
      );
      _out.writeln(outcome.summary());

      return 0;
    } on Exception catch (e) {
      _err.writeln('commentary not built: $e');

      return 1;
    }
  }

  // Выкладывает архив толкования [zip] и пишет его в `sources/`; id переводов
  // eBible берёт из таблицы [csv].
  Future<int> _publishCommentary(String zip, String csv, bool dryRun) async {
    final fetcher = HttpFetcher(timeout: _largeFile);
    try {
      return await publishCommentary(
        zip,
        fetcher: fetcher,
        publisher: GhPublisher(),
        root: Directory.current,
        readTable: () => _readCsv(csv, fetcher),
        now: DateTime.now().toUtc(),
        dryRun: dryRun,
        out: _out,
        err: _err,
      );
    } finally {
      fetcher.close();
    }
  }

  // Закончено ли изъятие книг из толкования [id]; только читает.
  Future<int> _checkWithdrawal(String id) async {
    final fetcher = HttpFetcher(timeout: _largeFile);
    try {
      final problems = await checkWithdrawal(
        id,
        root: Directory.current,
        fetcher: fetcher,
        run: Process.run,
      );
      for (final problem in problems) {
        _err.writeln(problem);
      }
      _out.writeln(
        problems.isEmpty
            ? 'the withdrawal from $id is complete'
            : 'the withdrawal from $id is not complete',
      );

      return problems.isEmpty ? 0 : 1;
    } on Exception catch (e) {
      _err.writeln('cannot check the withdrawal: $e');

      return 1;
    } finally {
      fetcher.close();
    }
  }

  // Модуль автора [id] из его архива [zip] в [outPath]: ничего
  // не выкладывает. Числа букв книг — для `letters` файла настроек.
  int _author(String id, String zip, String outPath) {
    final now = DateTime.now().toUtc();
    try {
      final source = readAuthorSource(
        File(p.join(Directory.current.path, authorsDir, '$id.json')),
      );
      final archive = AuthorArchive.read(
        File(zip).readAsBytesSync(),
        strongPrefix: source.strongPrefix,
        interlinear: source.interlinear,
      );
      final outcome = buildAuthor(
        source,
        archive,
        outPath,
        version: isoDate(now),
        now: now,
      );
      _out
        ..writeln(outcome.summary)
        ..writeln('archive ${archive.sha256}, revised ${archive.revised}');
      for (final MapEntry(:key, :value) in outcome.letters.entries) {
        _out.writeln('$key: letters $value');
      }

      return _counted(id, outPath);
    } on FormatException catch (e) {
      _err.writeln('author module not built: ${e.message}');

      return 1;
    } on FileSystemException catch (e) {
      _err.writeln('author module not built: $e');

      return 1;
    }
  }

  // Модуль толкований CrossWire [module] в [outPath].
  Future<int> _crossWire(
    String module,
    String outPath,
    bool acceptNewSource,
  ) async {
    final fetcher = HttpFetcher();
    try {
      return await runCrossWire(
        module,
        outPath,
        fetcher: fetcher,
        acceptNewSource: acceptNewSource,
        out: _out,
        err: _err,
      );
    } finally {
      fetcher.close();
    }
  }

  int _badArguments() {
    _err.writeln(_usage);

    return 64;
  }

  Future<int> _catalog({
    required String csv,
    required int? limit,
    required DateTime? deadline,
    required Set<String> rebuild,
    required String? rebuildBefore,
    required bool allowMassWithdrawal,
    required bool dryRun,
    required String work,
  }) async {
    final fetcher = HttpFetcher();
    try {
      final translations = parseTranslationsCsv(await _readCsv(csv, fetcher));
      final publisher = dryRun ? DryRunPublisher() : GhPublisher();
      final editions = scanEditions(Directory.current);
      final authors = scanAuthors(Directory.current);
      final result = await runCatalogBuild(
        translations: translations,
        previous: _readIndex(),
        lock: _readSources(),
        overrides:
            _readJson('overrides.json', Overrides.parse) ?? const Overrides(),
        fonts:
            _readJson('fonts/fonts.lock.json', FontsLock.parse) ??
            FontsLock.empty,
        pending: _readJson(pendingDeletionsPath, parseDeletions) ?? const [],
        crosswire: _readJson(crosswireLockPath, parseCrossWireLock) ?? const {},
        // Издания — из `editions/` в корне репозитория; нечитаемая папка —
        // неудача своего издания, а не всего прогона.
        editions: editions.editions,
        brokenEditions: editions.broken,
        editionDigests:
            _readJson(editionsLockPath, parseEditionsLock) ?? const {},
        commentaries: _readCommentaries(),
        // Модули авторов — настройки `authors/<id>.json`, отпечатки —
        // в том же файле, что у изданий.
        authors: authors.authors,
        brokenAuthors: authors.broken,
        authorLocks: _readJson(editionsLockPath, parseAuthorLocks) ?? const {},
        numbering: readNumberingLock(Directory.current),
        numberingHeld: readNumberingHeld(Directory.current),
        fetcher: fetcher,
        publisher: publisher,
        work: Directory(work)..createSync(recursive: true),
        now: DateTime.now().toUtc(),
        limit: limit,
        rebuild: rebuild,
        rebuildBefore: rebuildBefore,
        allowMassWithdrawal: allowMassWithdrawal,
        deadline: deadline,
        keepFiles: dryRun,
      );
      final out = dryRun ? p.join('out', 'dry-run') : 'out';
      final written = {
        dryRun ? p.join(out, 'index.json') : p.join('index', 'index.json'):
            result.index.toJson(),
        dryRun
            ? p.join(out, 'sources.lock.json')
            : p.join('sources', 'sources.lock.json'): result.lock
            .toJson(),
        p.join(out, 'report.md'): result.report.toMarkdown(),
        dryRun ? p.join(out, 'pending-deletions.json') : pendingDeletionsPath:
            deletionsToJson(result.deletions),
        dryRun
            ? p.join(out, 'editions.lock.json')
            : editionsLockPath: editionsLockToJson(
          result.editionDigests,
          authors: result.authorLocks,
        ),
        dryRun ? p.join(out, 'numbering.lock.json') : numberingLockPath:
            numberingLockToJson(result.numbering),
        dryRun ? p.join(out, 'numbering-held.json') : numberingHeldPath:
            numberingHeldToJson(result.numberingHeld),
      };
      for (final MapEntry(:key, :value) in written.entries) {
        File(key)
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(value);
        _out.writeln('wrote $key');
      }
      final report = result.report;
      _out.writeln(
        'built ${report.built.length}, unchanged ${report.unchanged.length}, '
        'withdrawn ${report.withdrawn.length}, failed ${report.failed.length}, '
        'held ${report.numberingHeld.length}, '
        'waiting ${report.waiting.length}, '
        'skipped ${report.skipped.length}, '
        'deleted ${report.deleted.length}, '
        'to delete next run ${result.deletions.length}',
      );
      if (report.rebuildBefore case final date? when report.agedLeft > 0) {
        _out.writeln(
          'rebuild before $date: ${report.agedLeft} left; run again with '
          'the same --rebuild-before to continue',
        );
      }
      if (report.staleLeft > 0) {
        _out.writeln(
          'rebuild for $currentGenerator: ${report.staleLeft} left; run '
          'again to continue',
        );
      }
      for (final line in [
        ?report.stopped,
        ?report.withdrawalRefused,
        ?report.rebuildProblem,
        ?report.editionProblem,
        ?report.authorProblem,
        ?report.numberingProblem,
      ]) {
        _err.writeln(line);
      }
      if (publisher is DryRunPublisher) {
        for (final delete in publisher.deletes) {
          _out.writeln('would delete $delete');
        }
        for (final upload in publisher.uploads) {
          _out.writeln('would upload $upload');
        }
      }

      return catalogExitCode(report);
    } on Object catch (e) {
      _err.writeln('catalog build failed: $e');

      return 1;
    } finally {
      fetcher.close();
    }
  }

  CatalogIndex _readIndex() =>
      _readJson('index/index.json', CatalogIndex.parse) ?? CatalogIndex.empty();

  SourcesLock _readSources() =>
      _readJson('sources/sources.lock.json', SourcesLock.parse) ??
      const SourcesLock({});

  Map<String, CommentarySource> _readCommentaries() =>
      _readJson(commentariesLockPath, parseCommentariesLock) ?? const {};

  // Удаляет файлы выпусков из списка [path] через `gh release`, кроме тех,
  // на которые ещё ссылается каталог в этой папке.
  Future<int> _applyDeletions(String path) async {
    final List<ReleaseAsset> deletions;
    final Set<ReleaseAsset> used;
    try {
      deletions = parseDeletions(File(path).readAsStringSync());
      used = usedAssets(_readIndex(), _readSources(), _readCommentaries());
    } on Exception catch (e) {
      _err.writeln('cannot read $path: $e');

      return 1;
    }
    final problems = await applyDeletions(deletions, GhPublisher(), used: used);
    for (final problem in problems) {
      _err.writeln(problem);
    }
    _out.writeln(
      'deleted ${deletions.length - problems.length} of ${deletions.length}',
    );

    return problems.isEmpty ? 0 : 1;
  }

  // Таблица переводов из файла или по адресу http(s).
  Future<String> _readCsv(String csv, Fetcher fetcher) async {
    final uri = csvAddress(csv);
    if (uri != null) {
      return utf8.decode(await fetcher.get(uri));
    }

    return File(csv).readAsString();
  }

  // Файл [path], прочитанный [parse]; нет файла — `null`.
  T? _readJson<T>(String path, T Function(String json) parse) {
    final file = File(path);

    return file.existsSync() ? parse(file.readAsStringSync()) : null;
  }

  int _one(String zip, String csv, String? outPath) {
    final Map<String, EbibleTranslation> translations;
    try {
      translations = {
        for (final t in parseTranslationsCsv(File(csv).readAsStringSync()))
          t.translationId: t,
      };
    } on FileSystemException catch (e) {
      _err.writeln('cannot read $csv: ${e.message}');

      return 1;
    } on FormatException catch (e) {
      _err.writeln('$csv is not a translations table: ${e.message}');

      return 1;
    }
    final stem = p.basename(zip).replaceFirst(RegExp(r'_usfm\.zip$'), '');
    final translation =
        translations[stem] ?? translations[_datedId.firstMatch(stem)?[1]];
    if (translation == null) {
      _err.writeln('no translation $stem in $csv');

      return 1;
    }
    final out =
        outPath ??
        p.join(
          p.dirname(zip),
          '${translation.translationId}-${translation.updateDate}.hb',
        );
    final outcome = buildModule(
      translation,
      File(zip),
      out,
      overrides: const Overrides(),
      now: DateTime.now(),
    );
    switch (outcome) {
      case Built(:final path, :final size, :final sha256, :final books):
        _out
          ..writeln('built $path')
          ..writeln('size $size')
          ..writeln('sha256 $sha256')
          ..writeln('books OT ${books.ot}, NT ${books.nt}, DC ${books.dc}')
          ..writeln(
            'cross reference links ${outcome.xtLinked} '
            '(${outcome.xtByHref} by link-href), '
            'unresolved ${outcome.xtUnresolved}',
          )
          ..writeln('warnings ${outcome.warnings.length}');
        for (final warning in outcome.warnings) {
          _out.writeln('  $warning');
        }

        return 0;
      case BuildFailed(:final reasons):
        _out.writeln('failed ${translation.translationId}');
        for (final reason in reasons) {
          _out.writeln('  $reason');
        }

        return 1;
    }
  }
}
