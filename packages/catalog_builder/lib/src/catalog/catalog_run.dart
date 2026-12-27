import 'dart:io';
import 'dart:math' as math;

import 'package:catalog_builder/src/author/author_archive.dart';
import 'package:catalog_builder/src/author/author_build.dart';
import 'package:catalog_builder/src/author/author_source.dart';
import 'package:catalog_builder/src/build/module_build.dart';
import 'package:catalog_builder/src/catalog/catalog_index.dart';
import 'package:catalog_builder/src/catalog/fetcher.dart';
import 'package:catalog_builder/src/catalog/fonts.dart';
import 'package:catalog_builder/src/catalog/numbering.dart';
import 'package:catalog_builder/src/catalog/numbering_lock.dart';
import 'package:catalog_builder/src/catalog/overrides.dart';
import 'package:catalog_builder/src/catalog/publisher.dart';
import 'package:catalog_builder/src/catalog/report.dart';
import 'package:catalog_builder/src/catalog/sources_lock.dart';
import 'package:catalog_builder/src/commentary/commentaries_lock.dart';
import 'package:catalog_builder/src/commentary/commentary_build.dart';
import 'package:catalog_builder/src/commentary/commentary_ids.dart';
import 'package:catalog_builder/src/crosswire/crosswire_build.dart';
import 'package:catalog_builder/src/ebible/translations_csv.dart';
import 'package:catalog_builder/src/edition/edition_build.dart';
import 'package:catalog_builder/src/edition/editions_lock.dart';
import 'package:catalog_builder/src/text_helpers.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;

/// Больше файлов в выпуске сборка не кладёт: у GitHub предел 1000.
const int releaseFileLimit = 900;

/// Сколько раз выкладка файла повторяется после неудачи.
const int uploadRetries = 3;

/// Больше стольких неудачных выкладок — прогон не берёт новых сборок
/// и завершается с тем, что успел.
const int uploadFailureLimit = 20;

/// Меньше стольких отзывов за прогон — не массовый отзыв, каким бы ни был
/// каталог.
const int massWithdrawalMinimum = 20;

/// Больше такой доли каталога, в процентах, и больше
/// [massWithdrawalMinimum] модулей прогон без `allowMassWithdrawal`
/// не отзывает.
const int massWithdrawalPercent = 5;

/// Значение `source` записи указателя для модуля издания.
const editionSource = 'edition';

/// Значение `source` записи указателя для модуля автора.
const authorSource = 'author';

/// Сколько раз прогон качает архив автора, прежде чем сдаться.
const int authorFetchAttempts = 3;

/// Каким должен быть `translationId`, чтобы стать именем файла и выпуска.
final translationIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');

/// Каким должен быть `UpdateDate`: `YYYY-MM-DD`.
final updateDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Адрес архива USFM перевода [translationId] на eBible.org.
Uri ebibleSourceUrl(String translationId) =>
    Uri.parse('https://ebible.org/Scriptures/${translationId}_usfm.zip');

/// Итог прогона сборки: новый указатель, список исходников, отчёт и файлы
/// выпусков к удалению.
final class CatalogRun {
  /// Создаёт итог прогона.
  const CatalogRun({
    required this.index,
    required this.lock,
    required this.report,
    this.deletions = const [],
    this.editionDigests = const {},
    this.authorLocks = const {},
    this.numbering = const {},
    this.numberingHeld = const {},
  });

  /// Новый указатель.
  final CatalogIndex index;

  /// Новый список своих копий исходников.
  final SourcesLock lock;

  /// Отчёт прогона.
  final BuildReport report;

  /// Файлы выпусков к удалению следующим прогоном: на них новый указатель
  /// и список исходников больше не ссылаются, плюс прежние удаления, которые
  /// не удались. Пишутся в `sources/pending-deletions.json` рядом
  /// с указателем.
  final List<ReleaseAsset> deletions;

  /// Новые отпечатки для `sources/editions.lock.json`: id → `editionDigest`
  /// папки издания или sha256 архива толкования, из которых собран модуль
  /// в указателе.
  final Map<String, String> editionDigests;

  /// Новые записи модулей авторов для того же файла: id → из чего собран
  /// модуль в указателе.
  final Map<String, AuthorLock> authorLocks;

  /// Новые записи для `sources/numbering.lock.json`: как считают стихи
  /// Библии указателя, а с ними — и отозванные.
  final Map<String, NumberingRecord> numbering;

  /// Версии для `sources/numbering-held.json`, которые не вышли: они считают
  /// стихи не так, как выпущенные.
  final Map<String, HeldNumbering> numberingHeld;
}

/// Собирает каталог из переводов [translations] поверх прежнего указателя
/// [previous] и списка исходников [lock].
///
/// Порядок — раздел «Каталог: репозиторий, сборка, выпуски» плана:
/// 0. Удаляются файлы [pending], записанные прошлым прогоном, кроме тех,
///    на которые снова ссылается [previous] или [lock]: к этому времени
///    указатель без них давно отправлен, и кэш raw.githubusercontent.com
///    его уже отдаёт. Неудачные удаления переходят в
///    [CatalogRun.deletions].
/// 1. Сначала [publishFonts] по [fonts]: шрифт с чужой sha256 —
///    [CatalogBuildException], и модули не трогаются.
/// 2. Берутся переводы с `Redistributable` и `downloadable`, кроме
///    `exclude` [overrides], по `translationId`. Строка, чей `translationId`
///    не подходит под [translationIdPattern] или `UpdateDate` — под
///    [updateDatePattern] или не настоящая дата (`2026-02-30`,
///    [moduleVersionDate]), пропускается и попадает в
///    [BuildReport.skipped]; прежние запись и копия такого перевода
///    остаются как есть.
/// 3. Перевод, чья версия в [previous] (её дата, [moduleVersionDate])
///    и копия в [lock] того же `UpdateDate`, остаётся без изменений, если
///    его id нет в [rebuild].
/// 4. Новый или обновлённый: исходник — своя копия из [lock] того же
///    `UpdateDate` (sha256 сверяется) или архив eBible, который
///    выкладывается в `sources-<дата>` (pre-release) и попадает в [lock];
///    копия прежней даты тогда идёт к удалению. Затем [buildModule]:
///    [Built] — файл в `build-<дата>`, запись в указателе, файл прежней
///    версии идёт к удалению; [BuildFailed] или исходник не получен —
///    прежняя запись остаётся, причина в отчёте. Версия модуля — сам
///    `UpdateDate`; если в [previous] уже версия той же даты, она
///    остаётся, а для id из [rebuild] становится следующей правкой:
///    `<дата>` → `<дата>.1` → `<дата>.2`. [rebuildBefore] делает так
///    с переводами, чей модуль в [previous] собран до этой даты. Файл модуля —
///    `<id>-<версия>.hb`. Id из [rebuild], который прогон не взял,
///    попадает в [BuildReport.failed].
/// 5. Был в [previous], а сейчас не взят — уходит в `withdrawn` с датой
///    [now]; его файлы модуля и исходника идут к удалению, запись —
///    из [lock]. Собранный снова уходит из `withdrawn`. Если так уходят
///    больше [massWithdrawalMinimum] модулей и больше
///    [massWithdrawalPercent] % [previous], а [allowMassWithdrawal] нет,
///    никто не отзывается и ничего не идёт к удалению, а
///    [BuildReport.withdrawalRefused] говорит почему.
///
/// Сначала идут id из [rebuild], потом новые и обновлённые, потом те,
/// чья копия в [lock] уже того же `UpdateDate`, а сборка в прошлый раз
/// не прошла: вечно несобираемые не съедают [limit]. Id из [rebuild],
/// которые прогон так и не собрал (не взял, сборка не прошла или ждёт
/// следующего прогона), названы в [BuildReport.rebuildMissed]. [limit] —
/// не больше стольких сборок за прогон; остальные ждут следующего
/// и названы в [BuildReport.waiting]. В выпуске не больше
/// [releaseFileLimit] файлов: дальше `build-<дата>-2`, `-3`…
///
/// Неудачная выкладка повторяется до [uploadRetries] раз с паузой [pause]
/// 2, 4, 8 секунд. Не вышло — перевод не собран, причина в отчёте,
/// прежняя запись остаётся; невыложенный исходник не попадает в [lock].
/// Больше [uploadFailureLimit] таких неудач — остальные ждут следующего
/// прогона, а прогон завершается как обычно. Выпуск для файла узнаётся
/// (`assetCount`) под теми же повторами. [RateLimitException] не
/// повторяется: перевод не собран, остальные ждут следующего прогона.
/// После [deadline] по часам [clock] новые переводы тоже не берутся.
/// Любая другая ошибка сборки перевода — тоже только его неудача: прогон
/// всегда доходит до указателя, списка исходников и отчёта.
///
/// Модули толкований CrossWire — записи [crosswire]
/// (`sources/crosswire.lock.json`): id в каталоге — [crosswireCatalogId],
/// идут первыми, в [limit] не считаются и таблицы переводов не ждут.
/// Архив каждый прогон качается с CrossWire и сверяется с записью; другая
/// sha256 или архив не получен — неудача модуля, прежняя запись остаётся.
/// Новый архив прогон не принимает никогда: его принимает команда
/// `--crosswire <модуль> <out.hb> --accept-new-source`. Своя копия архива —
/// в [lock] под тем же id, `updateDate` — `SwordVersionDate`, файл
/// `<id>-<дата>.zip`. Модуль без изменений, если версия в [previous] той же
/// даты, что запись, а копия — того же архива. Версия — `SwordVersionDate`;
/// та же дата с другим архивом, id из [rebuild] или модуль, собранный
/// до [rebuildBefore], — следующая правка. Копия выкладывается, только если
/// выложился и модуль. Модуль, чьей записи в [crosswire] больше нет,
/// отзывается, как перевод.
///
/// Свои издания — [editions] из `editions/<id>/`: идут первыми, раньше
/// CrossWire, в [limit] не считаются. Строка таблицы переводов с id издания
/// не берётся вовсе: модуль издания встаёт на место модуля eBible с тем же
/// id и не отзывается, когда eBible этот перевод убирает. Модуль без
/// изменений, если прежняя запись — из издания, а `editionDigest` папки
/// равен записанному в [editionDigests]; иначе, для id из [rebuild] и для
/// модуля, собранного до [rebuildBefore], — сборка. Версия — дата прогона,
/// а если у прежней записи та же дата — следующая правка. Прежний файл
/// модуля и копия исходника eBible с тем же id идут к удалению, когда
/// модуль издания встал. Сборка не удалась — прежняя запись (и отпечаток)
/// остаётся, причины в отчёте. Так же — для папок [brokenEditions] (id →
/// почему издание не читается) и для id, который объявили две папки:
/// ни одна не собирается, строка eBible с этим id не берётся и id
/// не отзывается. Новые отпечатки — в
/// [CatalogRun.editionDigests].
///
/// Толкования из своих архивов — [commentaries]
/// (`sources/commentaries.lock.json`): идут сразу за изданиями и живут
/// по их правилам — в [limit] не считаются, строку таблицы переводов с тем же
/// id не берут, отзываются, только когда их записи больше нет, а несобранное
/// названо среди несобранных изданий. Толкование, чей id держит другой
/// источник, не собирается и чужой записи не трогает; архив с пометкой
/// `private` не собирается. Отпечаток — sha256 архива; он тот же —
/// архив и не качается. Версия — версия архива, а если у прежней записи дата
/// та же или позже — её следующая правка. Копии архива нет: он и так лежит
/// в выпуске, и [pending] его не удаляет, пока он назван в [commentaries].
///
/// Модули авторов — [authors] из `authors/<id>.json`: идут после CrossWire,
/// в [limit] не считаются, строка таблицы переводов с их id не берётся.
/// Архив каждый прогон качается с сайта автора, до [authorFetchAttempts]
/// раз с паузой [pause] 2 и 4 секунды. Модуль без изменений, если
/// `authorDigest` настроек и архива равен записанному в [authorLocks]; id
/// из [rebuild], модуль чужого `generator` или собранный до [rebuildBefore]
/// пересобирается. Архив, который каталог уже сменил, и архив, чья последняя
/// дата изменений раньше записанной, — неудача, пока его sha256 не стоит
/// в `allowOlder` настроек. Версия — как у издания. Своя копия архива —
/// в [lock] под тем же id, файл `<id>-<версия>.zip`; выкладывается, только
/// если выложился и модуль. Неудача, нечитаемые настройки [brokenAuthors]
/// (id → причина) — прежние запись, отпечаток и копия остаются, причины
/// в отчёте. Id, занятый изданием, толкованием или CrossWire, остаётся
/// за ними, а модуль автора — неудача. Новые записи —
/// в [CatalogRun.authorLocks].
///
/// Собранная Библия — перевод eBible, издание или модуль автора — до выкладки
/// сверяется с записью [numbering] о выпущенной версии ([NumberingCheck]).
/// Считает она стихи иначе или записи нет, хотя Библия есть в [previous] или
/// среди отозванных, — версия не выходит: прежняя запись указателя остаётся,
/// чтение новой версии встаёт в [CatalogRun.numberingHeld], а перемены —
/// в [BuildReport.numberingHeld]. Издание из [numberingHeld], чью перемену
/// подтвердили, прогон собирает первым, без [limit] и даже без новой даты,
/// и выпускает, если других перемен в нём нет.
///
/// Удаления этого прогона не делаются сразу: они — в
/// [CatalogRun.deletions], для следующего прогона. Файлы прогона лежат
/// в [work]: `sources/`, `modules/`, `fonts/`; без [keepFiles] архив
/// исходника удаляется из [work] после сборки, а файл модуля — сразу
/// после выкладки.
Future<CatalogRun> runCatalogBuild({
  required List<EbibleTranslation> translations,
  required CatalogIndex previous,
  required SourcesLock lock,
  required Overrides overrides,
  required Fetcher fetcher,
  required Publisher publisher,
  required Directory work,
  required DateTime now,
  FontsLock fonts = FontsLock.empty,
  List<ReleaseAsset> pending = const [],
  Map<String, CrossWireSource> crosswire = const {},
  List<Edition> editions = const [],
  Map<String, String> brokenEditions = const {},
  Map<String, String> editionDigests = const {},
  Map<String, CommentarySource> commentaries = const {},
  List<AuthorSource> authors = const [],
  Map<String, String> brokenAuthors = const {},
  Map<String, AuthorLock> authorLocks = const {},
  Map<String, NumberingRecord> numbering = const {},
  Map<String, HeldNumbering> numberingHeld = const {},
  int? limit,
  Set<String> rebuild = const {},
  String? rebuildBefore,
  bool allowMassWithdrawal = false,
  DateTime? deadline,
  DateTime Function() clock = _utcNow,
  bool keepFiles = false,
  Future<void> Function(Duration) pause = _sleep,
}) async {
  final date = isoDate(now);
  if (rebuildBefore != null && rebuildBefore.compareTo(date) > 0) {
    // Пересобранный модуль получает выпуск `build-<сегодня>`: если дата
    // позже, он всё ещё «раньше» и каждый прогон пересобирал бы его снова.
    throw ArgumentError.value(
      rebuildBefore,
      'rebuildBefore',
      'is after the run date $date; the rebuild would never finish',
    );
  }
  final cleanup = await _applyPending(
    pending,
    publisher,
    usedAssets(previous, lock, commentaries),
  );
  final fontSection = await publishFonts(
    fonts,
    fetcher: fetcher,
    publisher: publisher,
    work: work,
  );
  final editionIds = {
    for (final edition in editions) edition.id,
    ...brokenEditions.keys,
  };
  final authorIds = {
    for (final author in authors) author.id,
    ...brokenAuthors.keys,
  };
  final crosswireIds = {
    for (final module in crosswire.keys) crosswireCatalogId(module),
  };
  final before = {for (final module in previous.modules) module.id: module};
  // Толкования, чей id держит другой источник: они не собираются, а модуль,
  // его отпечаток и файлы остаются за тем, кто id держит. Толкование, которое
  // уже в каталоге, держит id само.
  final tableIds = {for (final t in translations) t.translationId};
  String? holderOf(String id) => commentaryIdHolder(
    id,
    index: previous,
    editionIds: editionIds,
    authorIds: authorIds,
    tableIds: tableIds,
  );

  final refusedCommentaries = {
    for (final id in commentaries.keys)
      if (holderOf(id) case final holder?)
        id: '$commentariesLockPath: the id $id belongs to $holder',
  };
  final ownCommentaries = {
    for (final MapEntry(:key, :value) in commentaries.entries)
      if (!refusedCommentaries.containsKey(key)) key: value,
  };
  // Модули из этого репозитория: издания и толкования из своих архивов.
  final ownIds = {...editionIds, ...ownCommentaries.keys};
  final taken = <String, EbibleTranslation>{};
  final skipped = <String, String>{};
  for (final t in translations) {
    // Перевод с id своего модуля или модуля автора собирается из них, строка
    // eBible не нужна.
    if (ownIds.contains(t.translationId) ||
        authorIds.contains(t.translationId)) {
      continue;
    }
    if (!t.redistributable ||
        !t.downloadable ||
        overrides.exclude.contains(t.translationId)) {
      continue;
    }
    if (_rowProblem(t) case final problem?) {
      skipped[t.translationId] = problem;
    } else {
      taken.putIfAbsent(t.translationId, () => t);
    }
  }
  // Пропущенный перевод не отзывается: его прежние запись и копия ждут
  // исправленной строки.
  final held = {
    for (final id in skipped.keys)
      if (!taken.containsKey(id)) id,
  };
  final numberingCheck = NumberingCheck(
    records: numbering,
    held: numberingHeld,
    known: knownBibles(previous),
  );
  // Издания с подтверждённой переменой счёта собираются, как из `rebuild`.
  final allowed = numberingCheck.allowed;
  final requestedIds = {...rebuild, ...allowed};
  final run = _Run(
    numbering: numberingCheck,
    fetcher: fetcher,
    publisher: publisher,
    work: work,
    overrides: overrides,
    now: now,
    entries: Map.of(lock.entries),
    keepFiles: keepFiles,
    pause: pause,
  );
  final modules = <String, IndexModule>{};
  final withdrawn = {
    for (final module in previous.withdrawn) module.id: module,
  };
  final built = <String>[];
  final unchanged = <String>[];
  final waiting = <String>[];
  final failed = <String, List<String>>{};
  final warnings = <String, List<String>>{};
  final requested = <EbibleTranslation>[];
  final fresh = <EbibleTranslation>[];
  final retries = <EbibleTranslation>[];
  // Взятые переводы, чей модуль собран до `rebuildBefore`, есть у них своя
  // копия исходника или нет (без копии новый файл ушёл бы под прежней
  // версией): идут последними, ждут своей очереди без ошибки и не попадают
  // в `rebuildMissed`.
  final aged = <EbibleTranslation>[];
  // Модули, собранные другой версией сборщика (`generator`): встают в ту же
  // очередь [aged], есть у них своя копия исходника или нет, и выходят
  // следующей правкой; издания и толкования CrossWire сюда же, но в очередь
  // не идут — собираются первыми, как при `forced`.
  final staleIds = <String>{};
  final agedIds = <String>{};
  for (final id in taken.keys.toList()..sort()) {
    final t = taken[id]!;
    final old = before[id];
    final copied = run.entries[id]?.updateDate == t.updateDate;
    final current =
        old != null && moduleVersionDate(old.version) == t.updateDate;
    final outdated =
        current &&
        rebuildBefore != null &&
        _builtBefore(old.url, rebuildBefore);
    final stale = current && old.generator != currentGenerator;
    if (requestedIds.contains(id)) {
      requested.add(t);
    } else if (outdated || stale) {
      aged.add(t);
      if (outdated) {
        agedIds.add(id);
      }
      if (stale) {
        staleIds.add(id);
      }
    } else if (current && copied) {
      modules[id] = old;
      unchanged.add(id);
    } else {
      (copied ? retries : fresh).add(t);
    }
  }
  // Издание, толкование и модуль автора чужой версии сборщика: стоят
  // в `staleIds` и собираются как `forced`.
  for (final id in {...ownIds, ...crosswireIds, ...authorIds}) {
    if (before[id]?.generator != currentGenerator && before[id] != null) {
      staleIds.add(id);
    }
  }
  for (final id in rebuild.toList()..sort()) {
    if (!taken.containsKey(id) &&
        !crosswireIds.contains(id) &&
        !ownIds.contains(id) &&
        !authorIds.contains(id)) {
      failed[id] = [
        'cannot rebuild $id: the run did not take it from translations.csv',
      ];
    }
  }
  for (final id in held) {
    if (before[id] case final old?) {
      modules[id] = old;
    }
  }
  String? stopped;
  String? stopReason() =>
      run.stopReason() ??
      (deadline != null && !clock().isBefore(deadline)
          ? 'Stopped at the deadline'
          : null);
  // Кладёт итог сборки [outcome] модуля [id] с прежней записью [old];
  // `true` — собран.
  bool settle(
    String id,
    IndexModule? old,
    (IndexModule?, List<String>) outcome,
  ) {
    final (module, notes) = outcome;
    if (module == null) {
      if (old != null) {
        modules[id] = old;
      }
      if (!run.held.containsKey(id)) {
        failed[id] = notes;
      }

      return false;
    }
    modules[id] = module;
    built.add(id);
    if (notes.isNotEmpty) {
      warnings[id] = notes;
    }
    final file = old == null ? null : releaseAssetOf(old.url);
    if (file != null && old!.url != module.url) {
      run.deletions.add(file);
    }

    return true;
  }

  final digests = {
    for (final id in ownIds)
      if (editionDigests[id] case final digest?) id: digest,
  };
  final editionLines = <String, ({String summary, List<String> warnings})>{};
  final editionsFailed = <String>{};
  // Издание не собрано: прежняя запись остаётся, причины — в `Failed`
  // и под строкой издания, прогон краснеет.
  void editionFailed(String id, List<String> reasons) {
    settle(id, before[id], (null, reasons));
    editionLines[id] = (summary: 'not built', warnings: reasons);
    editionsFailed.add(id);
  }

  // Id нечитаемой папки и id, который объявили две папки: ни одна
  // не собирается. Нечитаемая папка с id годной — тоже не собирается.
  final folders = <String, List<String>>{};
  for (final edition in editions) {
    (folders[edition.id] ??= []).add(p.basename(edition.dir.path));
  }
  for (final id in editionIds.toList()..sort()) {
    final reasons = [
      if (brokenEditions[id] case final broken?)
        'cannot read the edition $id: $broken',
      if (folders[id] case final names? when names.length > 1)
        'folders ${names.join(', ')} of editions/ declare the same id $id',
      if (ownCommentaries.containsKey(id)) 'the id $id belongs to a commentary',
    ];
    if (reasons.isNotEmpty) {
      editionFailed(id, reasons);
    }
  }
  for (final edition in editions) {
    final id = edition.id;
    if (editionLines.containsKey(id)) {
      continue;
    }
    final old = before[id];
    final String digest;
    try {
      digest = editionDigest(edition.dir);
    } on Object catch (e) {
      editionFailed(id, ['cannot read the edition $id: $e']);
      continue;
    }
    final forced =
        requestedIds.contains(id) ||
        staleIds.contains(id) ||
        (rebuildBefore != null &&
            old != null &&
            _builtBefore(old.url, rebuildBefore));
    if (old != null &&
        old.source == editionSource &&
        digests[id] == digest &&
        !forced) {
      modules[id] = old;
      unchanged.add(id);
      continue;
    }
    stopped ??= stopReason();
    if (stopped != null) {
      if (old != null) {
        modules[id] = old;
      }
      waiting.add(id);
      continue;
    }
    (IndexModule?, List<String>, EditionOutcome?) outcome;
    try {
      outcome = await run.edition(edition, _datedVersion(old, date));
    } on Object catch (e) {
      outcome = (null, ['unexpected error: $e'], null);
    }
    final (module, notes, result) = outcome;
    if (run.held.containsKey(id)) {
      settle(id, old, (null, notes));
      editionLines[id] = (summary: _heldSummary, warnings: const []);
    } else if (module == null || result == null) {
      editionFailed(id, notes);
    } else {
      settle(id, old, (module, notes));
      digests[id] = digest;
      editionLines[id] = (
        summary: result.summary(books: false),
        warnings: result.warnings,
      );
    }
  }
  // Встало издание — копия исходника eBible с тем же id больше не нужна.
  for (final id in editionIds) {
    if (modules[id]?.source == editionSource) {
      if (run.entries.remove(id) case final copy?) {
        run.deletions.add((release: copy.release, asset: copy.asset));
      }
    }
  }

  for (final id in ownCommentaries.keys.toList()..sort()) {
    final locked = ownCommentaries[id]!;
    final old = before[id];
    final forced =
        requestedIds.contains(id) ||
        staleIds.contains(id) ||
        (rebuildBefore != null &&
            old != null &&
            _builtBefore(old.url, rebuildBefore));
    if (old != null &&
        old.source == commentarySource &&
        digests[id] == locked.digest &&
        !forced) {
      modules[id] = old;
      unchanged.add(id);
      continue;
    }
    stopped ??= stopReason();
    if (stopped != null) {
      if (old != null) {
        modules[id] = old;
      }
      waiting.add(id);
      continue;
    }
    (IndexModule?, List<String>) outcome;
    try {
      outcome = await run.commentary(
        id,
        locked,
        _datedVersion(old, locked.version),
      );
    } on Object catch (e) {
      outcome = (null, ['unexpected error: $e']);
    }
    if (outcome case (null, final reasons)) {
      editionFailed(id, reasons);
    } else {
      settle(id, old, outcome);
      digests[id] = locked.digest;
    }
  }

  for (final module in crosswire.keys.toList()..sort()) {
    final id = crosswireCatalogId(module);
    final old = before[id];
    stopped ??= stopReason();
    if (stopped != null) {
      if (old != null) {
        modules[id] = old;
      }
      waiting.add(id);
      continue;
    }
    (IndexModule?, List<String>)? outcome;
    try {
      outcome = await run.crossWire(
        module,
        crosswire[module]!,
        old,
        rebuild:
            requestedIds.contains(id) ||
            staleIds.contains(id) ||
            (rebuildBefore != null &&
                old != null &&
                _builtBefore(old.url, rebuildBefore)),
      );
    } on Object catch (e) {
      outcome = (null, ['unexpected error: $e']);
    }
    if (outcome == null) {
      modules[id] = old!;
      unchanged.add(id);
    } else {
      settle(id, old, outcome);
    }
  }

  // Пока издание с тем же id не собрано, запись модуля автора остаётся:
  // без неё прежний архив снова вышел бы обновлением. Отпечаток собранного
  // издания лежит в том же файле под тем же id, и место — его.
  final locks = {
    for (final id in authorIds)
      if (!digests.containsKey(id))
        if (authorLocks[id] case final locked?) id: locked,
  };
  final authorLines = <String, ({String summary, List<String> warnings})>{};
  final authorsFailed = <String>{};
  // Причины несобранного модуля автора — под его строкой в отчёте.
  void authorFailed(String id, List<String> reasons) {
    authorLines[id] = (summary: 'not built', warnings: reasons);
    authorsFailed.add(id);
  }

  final sources = {for (final author in authors) author.id: author};
  for (final id in authorIds.toList()..sort()) {
    if (ownIds.contains(id) || crosswireIds.contains(id)) {
      // Запись указателя — того, кто id держит; её эта неудача не трогает.
      final reason =
          'the id $id belongs to '
          '${ownCommentaries.containsKey(id)
              ? 'a commentary'
              : editionIds.contains(id)
              ? 'an edition'
              : 'a CrossWire module'}';
      failed[id] = [...?failed[id], reason];
      authorFailed(id, [reason]);
      continue;
    }
    final old = before[id];
    if (brokenAuthors[id] case final broken?) {
      final reasons = ['cannot read the settings of $id: $broken'];
      settle(id, old, (null, reasons));
      authorFailed(id, reasons);
      continue;
    }
    stopped ??= stopReason();
    if (stopped != null) {
      if (old != null) {
        modules[id] = old;
      }
      waiting.add(id);
      continue;
    }
    _AuthorResult? outcome;
    try {
      outcome = await run.author(
        sources[id]!,
        old,
        locks[id],
        version: _datedVersion(old, date),
        rebuild:
            requestedIds.contains(id) ||
            staleIds.contains(id) ||
            (rebuildBefore != null &&
                old != null &&
                _builtBefore(old.url, rebuildBefore)),
      );
    } on Object catch (e) {
      outcome = _AuthorResult.failed(['unexpected error: $e']);
    }
    if (outcome == null) {
      modules[id] = old!;
      unchanged.add(id);
    } else if (settle(id, old, (outcome.module, outcome.reasons))) {
      locks[id] = outcome.lock!;
      authorLines[id] = (summary: outcome.summary, warnings: const []);
    } else if (run.held.containsKey(id)) {
      authorLines[id] = (summary: _heldSummary, warnings: const []);
    } else {
      authorFailed(id, outcome.reasons);
    }
  }

  var attempts = 0;
  var agedRebuilt = 0;
  for (final t in [
    ...requested.where((t) => allowed.contains(t.translationId)),
    ...requested.where((t) => !allowed.contains(t.translationId)),
    ...fresh,
    ...retries,
    ...aged,
  ]) {
    final id = t.translationId;
    final free = allowed.contains(id);
    final old = before[id];
    stopped ??= stopReason();
    if ((limit != null && attempts >= limit && !free) || stopped != null) {
      if (old != null) {
        modules[id] = old;
      }
      if (!agedIds.contains(id) && !staleIds.contains(id)) {
        waiting.add(id);
      }
      continue;
    }
    if (!free) {
      attempts++;
    }
    (IndexModule?, List<String>) outcome;
    try {
      outcome = await run.build(
        t,
        _versionOf(
          t,
          old,
          rebuild:
              requestedIds.contains(id) ||
              agedIds.contains(id) ||
              staleIds.contains(id),
        ),
      );
    } on Object catch (e) {
      // Ошибка, которой сборка не ждала, валит только этот перевод.
      outcome = (null, ['unexpected error: $e']);
    }
    if (settle(id, old, outcome) && agedIds.contains(id)) {
      agedRebuilt++;
    }
  }
  stopped ??= run.stopReason();
  bool leaving(String id) =>
      !taken.containsKey(id) &&
      !held.contains(id) &&
      !crosswireIds.contains(id) &&
      !ownIds.contains(id) &&
      !authorIds.contains(id);
  final leavers = [
    for (final old in previous.modules)
      if (leaving(old.id)) old,
  ];
  final withdrawalLimit = math.max(
    massWithdrawalMinimum,
    previous.modules.length * massWithdrawalPercent ~/ 100,
  );
  String? withdrawalRefused;
  final gone = <String>[];
  if (leavers.length > withdrawalLimit && !allowMassWithdrawal) {
    withdrawalRefused =
        'Withdrawal refused: ${leavers.length} modules would leave the '
        'catalog, more than the limit of $withdrawalLimit, so they all stay '
        'and nothing of theirs is deleted. If eBible really withdrew them, '
        'run the build again with --allow-mass-withdrawal';
    for (final old in leavers) {
      modules[old.id] = old;
    }
  } else {
    for (final old in leavers) {
      gone.add(old.id);
      withdrawn[old.id] = WithdrawnModule(
        id: old.id,
        abbreviation: old.abbreviation,
        name: old.name,
        since: date,
      );
      final file = releaseAssetOf(old.url);
      if (file != null) {
        run.deletions.add(file);
      }
    }
    numberingCheck.held.removeWhere((id, _) => leaving(id));
    for (final id in run.entries.keys.toList()..sort()) {
      if (leaving(id)) {
        final source = run.entries.remove(id)!;
        run.deletions.add((release: source.release, asset: source.asset));
      }
    }
  }
  withdrawn.removeWhere((id, _) => modules.containsKey(id));
  final deletions = {...cleanup.failed, ...run.deletions}.toList();
  // После всех сборок: у id может быть своя строка — того, кто его держит.
  refusedCommentaries.forEach((id, reason) {
    failed[id] = [...?failed[id], reason];
    editionLines[id] = (
      summary: editionLines[id]?.summary ?? 'not built',
      warnings: [...?editionLines[id]?.warnings, reason],
    );
    editionsFailed.add(id);
  });

  return CatalogRun(
    index: _indexOf(
      previous,
      date: date,
      modules: [for (final id in modules.keys.toList()..sort()) modules[id]!],
      fonts: fontSection,
      withdrawn: [
        for (final id in withdrawn.keys.toList()..sort()) withdrawn[id]!,
      ],
    ),
    lock: SourcesLock(Map.unmodifiable(run.entries)),
    report: BuildReport(
      date: date,
      built: built..sort(),
      unchanged: unchanged,
      withdrawn: gone..sort(),
      failed: failed,
      warnings: warnings,
      waiting: waiting..sort(),
      skipped: skipped,
      deletions: [
        for (final (:release, :asset) in deletions) '$release/$asset',
      ],
      deleted: cleanup.deleted,
      deletionProblems: cleanup.problems,
      stopped: stopped,
      withdrawalRefused: withdrawalRefused,
      rebuildBefore: rebuildBefore,
      agedRebuilt: agedRebuilt,
      agedLeft: agedIds.length - agedRebuilt,
      staleRebuilt: staleIds.where(built.contains).length,
      staleLeft: staleIds.where((id) => !built.contains(id)).length,
      xtLinked: run.xtLinked,
      xtByHref: run.xtByHref,
      xtUnresolved: run.xtUnresolved,
      commentaries: run.commentaries,
      editions: editionLines,
      editionsFailed: editionsFailed.toList()..sort(),
      authors: authorLines,
      authorsFailed: authorsFailed.toList()..sort(),
      rebuildMissed: [
        for (final id in rebuild.toList()..sort())
          if (!built.contains(id) && !run.held.containsKey(id)) id,
      ],
      numberingHeld: run.held,
    ),
    deletions: List.unmodifiable(deletions),
    editionDigests: Map.unmodifiable(digests),
    authorLocks: Map.unmodifiable(locks),
    numbering: Map.unmodifiable(numberingCheck.records),
    numberingHeld: Map.unmodifiable(numberingCheck.held),
  );
}

// Итог издания или модуля автора, чья версия задержана.
const _heldSummary = 'held, see Numbering changed';

// Версия модуля издания, толкования или автора при прежней записи [old]
// и новой версии [version] — дате прогона или версии архива: [version],
// а если дата [old] — та же или позже — следующая правка [old]: версия
// не идёт назад, иначе приложение не увидит обновления. Прежняя
// версия с датой eBible (`2022-11-25.2`) обычно раньше даты прогона.
String _datedVersion(IndexModule? old, String version) {
  final oldDate = old == null ? null : moduleVersionDate(old.version);

  return oldDate != null && oldDate.compareTo(moduleVersionDate(version)!) >= 0
      ? _nextRevision(old!.version)
      : version;
}

final _buildRelease = RegExp(r'^build-(\d{4}-\d{2}-\d{2})(?:-\d+)?$');

// Модуль по адресу [url] собран раньше даты [cutoff] (`YYYY-MM-DD`): дата —
// в имени выпуска `build-<дата>` или `build-<дата>-<часть>`. Адрес, из
// которого дату не прочесть, — собран «раньше».
bool _builtBefore(String url, String cutoff) {
  final release = releaseAssetOf(url)?.release;
  final date = release == null ? null : _buildRelease.firstMatch(release)?[1];

  return date == null || date.compareTo(cutoff) < 0;
}

// Версия, с которой выйдет модуль перевода [t] при прежней записи [old]:
// `UpdateDate`, а если у [old] та же дата — её версия или, для [rebuild],
// следующая правка. Номер правки, который не читается как `int`, —
// [FormatException]: сборка перевода тогда не удаётся.
String _versionOf(
  EbibleTranslation t,
  IndexModule? old, {
  required bool rebuild,
}) {
  if (old == null || moduleVersionDate(old.version) != t.updateDate) {
    return t.updateDate;
  }
  if (!rebuild) {
    return old.version;
  }

  return _nextRevision(old.version);
}

// Следующая правка версии [version]: `<дата>` → `<дата>.1`, `<дата>.1` →
// `<дата>.2`. Номер правки, который не читается как `int`, —
// [FormatException].
String _nextRevision(String version) {
  final dot = version.indexOf('.');
  if (dot < 0) {
    return '$version.1';
  }
  final revision = int.parse(version.substring(dot + 1));

  return '${version.substring(0, dot)}.${revision + 1}';
}

// Что не так со строкой перевода [t], которую сборка взяла бы, или `null`.
String? _rowProblem(EbibleTranslation t) {
  if (!translationIdPattern.hasMatch(t.translationId)) {
    return 'translationId "${t.translationId}" is not letters, digits, '
        '_ and -';
  }
  if (!updateDatePattern.hasMatch(t.updateDate) ||
      moduleVersionDate(t.updateDate) == null) {
    return 'UpdateDate "${t.updateDate}" is not a YYYY-MM-DD date';
  }

  return null;
}

// Новый указатель; если модули, шрифты и отозванные те же, что в
// [previous], дата `updated` остаётся прежней: у файла тот же ETag, и
// приложения не качают его заново.
CatalogIndex _indexOf(
  CatalogIndex previous, {
  required String date,
  required List<IndexModule> modules,
  required Map<String, IndexFont> fonts,
  required List<WithdrawnModule> withdrawn,
}) {
  CatalogIndex index(String updated) => CatalogIndex(
    format: catalogIndexFormat,
    catalog: 'hisbible',
    name: 'HisBible',
    updated: updated,
    modules: modules,
    fonts: fonts,
    withdrawn: withdrawn,
  );
  if (previous.updated.isNotEmpty) {
    final same = index(previous.updated);
    if (same.toJson() == previous.toJson()) {
      return same;
    }
  }

  return index(date);
}

// Итог удаления файлов прошлого прогона.
typedef _Cleanup = ({
  List<String> deleted,
  List<String> problems,
  List<ReleaseAsset> failed,
});

/// Файлы выпусков, на которые ссылаются указатель [index], записи исходников
/// [lock] и архивы толкований [commentaries].
Set<ReleaseAsset> usedAssets(
  CatalogIndex index,
  SourcesLock lock,
  Map<String, CommentarySource> commentaries,
) => {
  for (final module in index.modules) ?releaseAssetOf(module.url),
  for (final font in index.fonts.values) ?releaseAssetOf(font.url),
  for (final source in lock.entries.values)
    (release: source.release, asset: source.asset),
  for (final archive in commentaries.values) archive.asset,
};

// Удаляет файлы [pending], кроме нужных [used]: удалённые, причины неудач
// и неудавшиеся файлы. Файл, который снова нужен, не удаляется и из списка
// уходит.
Future<_Cleanup> _applyPending(
  List<ReleaseAsset> pending,
  Publisher publisher,
  Set<ReleaseAsset> used,
) async {
  final deleted = <String>[];
  final problems = <String>[];
  final failed = <ReleaseAsset>[];
  for (final file in {...pending}) {
    if (used.contains(file)) {
      continue;
    }
    try {
      await publisher.deleteAsset(file.release, file.asset);
      deleted.add('${file.release}/${file.asset}');
    } on Exception catch (e) {
      problems.add('cannot delete ${file.asset} from ${file.release}: $e');
      failed.add(file);
    }
  }

  return (deleted: deleted, problems: problems, failed: failed);
}

// Итог модуля автора: запись указателя, запись отпечатков и строка отчёта
// или причины неудачи.
final class _AuthorResult {
  const _AuthorResult({
    required IndexModule this.module,
    required AuthorLock this.lock,
    required this.summary,
  }) : reasons = const [];

  const _AuthorResult.failed(this.reasons)
    : module = null,
      lock = null,
      summary = '';

  final IndexModule? module;
  final AuthorLock? lock;
  final String summary;
  final List<String> reasons;
}

// Состояние одного прогона: выпуски, исходники и файлы к удалению.
final class _Run {
  _Run({
    required this.numbering,
    required this.fetcher,
    required this.publisher,
    required this.work,
    required this.overrides,
    required this.now,
    required this.entries,
    required this.keepFiles,
    required this.pause,
  }) : _sources = _Releases(publisher, 'sources-${isoDate(now)}'),
       _builds = _Releases(publisher, 'build-${isoDate(now)}');

  // Сверка счёта стихов с выпущенными версиями.
  final NumberingCheck numbering;

  // Задержанные ею версии этого прогона: id → строки отчёта.
  final held = <String, List<String>>{};

  final Fetcher fetcher;
  final Publisher publisher;
  final Directory work;
  final Overrides overrides;
  final DateTime now;

  // Оставлять ли в [work] архивы и модули после выкладки.
  final bool keepFiles;

  // Пауза перед повтором выкладки.
  final Future<void> Function(Duration) pause;

  // Сколько файлов не выложилось и после повторов.
  int uploadFailures = 0;

  // Ссылки из `\xt` в модулях, которые прогон собрал и выложил.
  int xtLinked = 0;
  int xtByHref = 0;
  int xtUnresolved = 0;

  // Собранные модули толкований: id → числа толкований, статей и ссылок.
  final commentaries = <String, String>{};

  // GitHub ответил, что предел запросов исчерпан.
  bool rateLimited = false;

  // Почему прогон больше не берёт переводов, или `null`.
  String? stopReason() {
    if (rateLimited) {
      return 'Stopped: the GitHub API rate limit is exhausted';
    }
    if (uploadFailures > uploadFailureLimit) {
      return 'Stopped early: $uploadFailures uploads failed';
    }

    return null;
  }

  // Исходники по id; меняются по ходу прогона.
  final Map<String, LockedSource> entries;

  // Файлы выпусков, на которые больше ничто не ссылается.
  final deletions = <ReleaseAsset>[];

  final _Releases _sources;
  final _Releases _builds;

  // Собирает и выкладывает модуль перевода [t] с версией [version]:
  // запись указателя и предупреждения либо `null` и причины.
  Future<(IndexModule?, List<String>)> build(
    EbibleTranslation t,
    String version,
  ) async {
    final id = t.translationId;
    final asset = '$id-${t.updateDate}_usfm.zip';
    final source = File(p.join(work.path, 'sources', asset));
    final locked = entries[id];
    final own = locked != null && locked.updateDate == t.updateDate;
    final List<int> bytes;
    try {
      bytes = await fetcher.get(
        own
            ? releaseAssetUrl(locked.release, locked.asset)
            : ebibleSourceUrl(id),
      );
    } on Exception catch (e) {
      return (null, ['cannot fetch the source of $id: $e']);
    }
    final sha256 = crypto.sha256.convert(bytes).toString();
    if (own && sha256 != locked.sha256) {
      final copy = '${locked.release}/${locked.asset}';

      return (
        null,
        ['source copy $copy: sha256 $sha256, expected ${locked.sha256}'],
      );
    }
    source.parent.createSync(recursive: true);
    source.writeAsBytesSync(bytes);
    if (!own) {
      final (:release, :url, :problem) = await _upload(
        _sources,
        source,
        prerelease: true,
      );
      if (release == null || url == null) {
        _remove(source);

        return (null, [problem]);
      }
      if (locked != null &&
          (locked.release != release || locked.asset != asset)) {
        deletions.add((release: locked.release, asset: locked.asset));
      }
      entries[id] = LockedSource(
        id: id,
        updateDate: t.updateDate,
        sha256: sha256,
        release: release,
        asset: asset,
        fetched: isoDate(now),
      );
    }
    final outcome = buildModule(
      t,
      source,
      p.join(work.path, 'modules', '$id-$version$moduleExtension'),
      overrides: overrides,
      now: now,
      version: version,
    );
    // Архив выложен или уже лежит в выпуске; после сборки он не нужен.
    _remove(source);
    switch (outcome) {
      case BuildFailed(:final reasons):
        return (null, reasons);
      case Built():
        final file = File(outcome.path);
        final moduleFormat = readModuleFormat(outcome.path);
        final reading = _reading(id, file);
        if (reading == null) {
          return (null, held[id]!);
        }
        final (:url, :problem, release: _) = await _upload(_builds, file);
        _remove(file);

        if (url == null) {
          return (null, [problem]);
        }
        numbering.released(id, version, reading);
        xtLinked += outcome.xtLinked;
        xtByHref += outcome.xtByHref;
        xtUnresolved += outcome.xtUnresolved;

        return (
          _entry(t, outcome, url, version, moduleFormat),
          outcome.warnings,
        );
    }
  }

  // Собирает и выкладывает модуль толкований CrossWire [module] по записи
  // [locked] при прежней записи указателя [old]: запись указателя или
  // `null` и причины; `null` вместо итога — модуль без изменений.
  // [rebuild] — собрать следующей правкой, даже если архив тот же.
  Future<(IndexModule?, List<String>)?> crossWire(
    String module,
    CrossWireSource locked,
    IndexModule? old, {
    required bool rebuild,
  }) async {
    final id = crosswireCatalogId(module);
    final List<int> bytes;
    try {
      bytes = await fetcher.get(crosswireUrl(module));
    } on Exception catch (e) {
      return (null, ['cannot fetch the CrossWire archive of $module: $e']);
    }
    final sha256 = crypto.sha256.convert(bytes).toString();
    if (sha256 != locked.sha256) {
      final reason =
          'the CrossWire archive of $module changed: sha256 $sha256, locked '
          '${locked.sha256}; check it, take it with --crosswire $module '
          '<out.hb> --accept-new-source and commit $crosswireLockPath';

      return (null, [reason]);
    }
    final copy = entries[id];
    final copied = copy != null && copy.sha256 == sha256;
    final current =
        old != null && moduleVersionDate(old.version) == locked.version;
    if (current && copied && !rebuild) {
      return null;
    }
    // Та же дата: другой архив или пересборка — следующая правка; копия
    // потеряна — та же версия.
    final version = !current
        ? locked.version
        : rebuild || copy != null
        ? _nextRevision(old.version)
        : old.version;
    final asset = '$id-${locked.version}.zip';
    final source = File(p.join(work.path, 'sources', asset));
    source.parent.createSync(recursive: true);
    source.writeAsBytesSync(bytes);
    final file = File(
      p.join(work.path, 'modules', '$id-$version$moduleExtension'),
    );
    final CrossWireOutcome outcome;
    try {
      outcome = buildCrossWire(
        bytes,
        module,
        file.path,
        now: now,
        version: version,
        catalogId: id,
      );
    } on Object catch (e) {
      _remove(source);

      return (null, ['cannot build $module: $e']);
    }
    final moduleFormat = readModuleFormat(file.path);
    final (:url, :problem, :size, sha256: moduleSha256) = await _uploadPair(
      id: id,
      source: source,
      sourceSha256: sha256,
      updateDate: locked.version,
      module: file,
    );
    if (url == null) {
      return (null, [problem]);
    }
    commentaries[id] =
        'comments ${outcome.comments}, '
        'book articles ${outcome.bookArticles}, '
        'chapter articles ${outcome.chapterArticles}, '
        'links ${outcome.links}, unresolved ${outcome.unresolved}';
    final meta = outcome.meta;

    return (
      IndexModule(
        id: id,
        type: 'commentaries',
        source: 'crosswire',
        abbreviation: meta.abbreviation,
        name: meta.name,
        description: meta.description,
        language: meta.language,
        languageName: crosswireLanguageName,
        languageNameEnglish: crosswireLanguageName,
        script: meta.script ?? 'Latn',
        direction: meta.direction,
        license: meta.license,
        copyright: meta.copyright,
        books: outcome.books,
        size: size,
        sha256: moduleSha256,
        url: url.toString(),
        version: version,
        moduleFormat: moduleFormat,
        generator: currentGenerator,
      ),
      const <String>[],
    );
  }

  // Собирает из архива [locked] и выкладывает модуль толкования [id] с
  // версией [version]: запись указателя или `null` и причины.
  Future<(IndexModule?, List<String>)> commentary(
    String id,
    CommentarySource locked,
    String version,
  ) async {
    final List<int> bytes;
    try {
      bytes = await fetcher.get(Uri.parse(locked.url));
    } on Exception catch (e) {
      return (null, ['cannot fetch the archive of $id: $e']);
    }
    final sha256 = crypto.sha256.convert(bytes).toString();
    if (sha256 != locked.sha256) {
      return (
        null,
        ['${locked.url}: sha256 $sha256, expected ${locked.sha256}'],
      );
    }
    final file = File(
      p.join(work.path, 'modules', '$id-$version$moduleExtension'),
    );
    final CommentaryOutcome outcome;
    try {
      outcome = buildCommentary(bytes, file.path, now: now, version: version);
    } on FormatException catch (e) {
      return (null, ['cannot build $id: ${e.message}']);
    }
    if (outcome.private) {
      _remove(file);

      return (null, ['the archive of $id is private: true']);
    }
    if (outcome.id != id || outcome.archiveVersion != locked.version) {
      _remove(file);

      final reason =
          'the archive of $id is of ${outcome.id} ${outcome.archiveVersion}, '
          'expected ${locked.version}';

      return (null, [reason]);
    }
    final back = locked.withdrawn.toSet().difference(outcome.withdrawn.toSet());
    if (back.isNotEmpty) {
      _remove(file);

      final reason =
          '$commentariesLockPath names ${back.join(', ')} withdrawn, but the '
          'archive of $id does not';

      return (null, [reason]);
    }
    final size = file.lengthSync();
    final moduleSha256 = crypto.sha256
        .convert(file.readAsBytesSync())
        .toString();
    final moduleFormat = readModuleFormat(file.path);
    final (:url, :problem, release: _) = await _upload(_builds, file);
    _remove(file);
    if (url == null) {
      return (null, [problem]);
    }
    commentaries[id] =
        'comments ${outcome.comments}, '
        'book articles ${outcome.bookArticles}, '
        'chapter articles ${outcome.chapterArticles}, '
        'links ${outcome.links}';
    final meta = outcome.meta;

    return (
      IndexModule(
        id: id,
        type: 'commentaries',
        source: commentarySource,
        abbreviation: meta.abbreviation,
        name: meta.name,
        description: meta.description,
        language: meta.language,
        languageName: outcome.languageName,
        languageNameEnglish: outcome.languageNameEnglish,
        script: meta.script!,
        direction: meta.direction,
        license: meta.license,
        copyright: meta.copyright,
        books: outcome.books,
        size: size,
        sha256: moduleSha256,
        url: url.toString(),
        version: version,
        moduleFormat: moduleFormat,
        generator: currentGenerator,
      ),
      const <String>[],
    );
  }

  // Выкладывает модуль [module] и, если своей копии его исходника [source]
  // с SHA-256 [sourceSha256] ещё нет, сперва её. Копия встаёт в [entries],
  // только если выложился и модуль; прежняя тогда идёт к удалению. Файлы
  // удаляются. Не вышло — `url` `null` и причина.
  Future<({Uri? url, String problem, int size, String sha256})> _uploadPair({
    required String id,
    required File source,
    required String sourceSha256,
    required String updateDate,
    required File module,
  }) async {
    final size = module.lengthSync();
    final sha256 = crypto.sha256.convert(module.readAsBytesSync()).toString();
    final copy = entries[id];
    LockedSource? fresh;
    if (copy == null || copy.sha256 != sourceSha256) {
      final (:release, :url, :problem) = await _upload(
        _sources,
        source,
        prerelease: true,
      );
      if (release == null || url == null) {
        _remove(source);
        _remove(module);

        return (url: null, problem: problem, size: size, sha256: sha256);
      }
      fresh = LockedSource(
        id: id,
        updateDate: updateDate,
        sha256: sourceSha256,
        release: release,
        asset: p.basename(source.path),
        fetched: isoDate(now),
      );
    }
    _remove(source);
    final (:url, :problem, release: _) = await _upload(_builds, module);
    _remove(module);
    if (fresh != null) {
      if (url == null) {
        // Копия без модуля не нужна: следующий прогон выложит её снова.
        deletions.add((release: fresh.release, asset: fresh.asset));
      } else {
        if (copy != null &&
            (copy.release != fresh.release || copy.asset != fresh.asset)) {
          deletions.add((release: copy.release, asset: copy.asset));
        }
        entries[id] = fresh;
      }
    }

    return (url: url, problem: problem, size: size, sha256: sha256);
  }

  // Собирает и выкладывает модуль автора [source] с версией [version] при
  // прежней записи указателя [old] и записи отпечатков [locked]; `null` —
  // модуль без изменений. [rebuild] — собрать, даже если всё то же.
  Future<_AuthorResult?> author(
    AuthorSource source,
    IndexModule? old,
    AuthorLock? locked, {
    required String version,
    required bool rebuild,
  }) async {
    final id = source.id;
    if (!translationIdPattern.hasMatch(id)) {
      return _AuthorResult.failed([
        'author id "$id" is not letters, digits, _ and -',
      ]);
    }
    List<int>? bytes;
    for (var attempt = 1; bytes == null; attempt++) {
      try {
        bytes = await fetcher.get(source.archiveUrl);
      } on Exception catch (e) {
        if (attempt >= authorFetchAttempts) {
          return _AuthorResult.failed(['cannot fetch the archive of $id: $e']);
        }
        await pause(Duration(seconds: 1 << attempt));
      }
    }
    final sha256 = crypto.sha256.convert(bytes).toString();
    final digest = authorDigest(source, sha256);
    if (old != null &&
        old.source == authorSource &&
        locked?.digest == digest &&
        !rebuild) {
      return null;
    }
    // Архив, который уже сменили, или старше выпущенного: на сайте автора
    // снова лежит прежний файл. Выпускается только с `allowOlder`.
    final mayBeOlder =
        locked == null ||
        sha256 == locked.archive ||
        sha256 == source.allowOlder;
    String older(String why) =>
        'the archive of $id is older than the one in the catalog: $why; '
        'if the author took the text back on purpose, set allowOlder in '
        '$authorsDir/$id.json to $sha256';
    if (!mayBeOlder && locked.replaced.contains(sha256)) {
      return _AuthorResult.failed([
        older('sha256 $sha256 was already replaced'),
      ]);
    }
    final file = File(
      p.join(work.path, 'modules', '$id-$version$moduleExtension'),
    );
    final String revised;
    final AuthorOutcome outcome;
    try {
      final archive = AuthorArchive.read(
        bytes,
        strongPrefix: source.strongPrefix,
        interlinear: source.interlinear,
      );
      revised = archive.revised;
      if (!mayBeOlder && revised.compareTo(locked.revised) < 0) {
        return _AuthorResult.failed([
          older('last changed $revised, the released one ${locked.revised}'),
        ]);
      }
      outcome = buildAuthor(
        source,
        archive,
        file.path,
        version: version,
        now: now,
      );
    } on FormatException catch (e) {
      return _AuthorResult.failed([
        'cannot build the author module $id:',
        ...e.message.split('\n'),
      ]);
    }
    final reading = _reading(id, file);
    if (reading == null) {
      return _AuthorResult.failed(held[id]!);
    }
    final copy = File(p.join(work.path, 'sources', '$id-$version.zip'))
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    final moduleFormat = readModuleFormat(file.path);
    final (:url, :problem, :size, sha256: moduleSha256) = await _uploadPair(
      id: id,
      source: copy,
      sourceSha256: sha256,
      updateDate: version,
      module: file,
    );
    if (url == null) {
      return _AuthorResult.failed([problem]);
    }
    numbering.released(id, version, reading);
    final meta = outcome.meta;

    return _AuthorResult(
      module: IndexModule(
        id: id,
        type: 'bible',
        source: authorSource,
        abbreviation: meta.abbreviation,
        name: meta.name,
        description: meta.description,
        language: meta.language,
        languageName: source.languageName,
        languageNameEnglish: source.languageNameEnglish,
        script: source.script,
        extraScripts: source.extraScripts,
        direction: meta.direction,
        license: meta.license,
        copyright: meta.copyright,
        books: outcome.books,
        size: size,
        sha256: moduleSha256,
        url: url.toString(),
        version: version,
        moduleFormat: moduleFormat,
        generator: currentGenerator,
      ),
      lock: AuthorLock(
        digest: digest,
        archive: sha256,
        revised: revised,
        replaced: {...?locked?.replaced, ?locked?.archive}..remove(sha256),
      ),
      summary: outcome.summary,
    );
  }

  // Собирает и выкладывает модуль издания [edition] с версией [version]:
  // запись указателя и итог сборки либо `null` и причины. Несобранное
  // издание — причины из [FormatException] [buildEdition], по строке.
  Future<(IndexModule?, List<String>, EditionOutcome?)> edition(
    Edition edition,
    String version,
  ) async {
    final id = edition.id;
    if (!translationIdPattern.hasMatch(id)) {
      return (null, ['edition id "$id" is not letters, digits, _ and -'], null);
    }
    final file = File(
      p.join(work.path, 'modules', '$id-$version$moduleExtension'),
    );
    final EditionOutcome outcome;
    try {
      outcome = await buildEdition(
        edition,
        file.path,
        version: version,
        now: now,
      );
    } on FormatException catch (e) {
      return (
        null,
        ['cannot build the edition $id:', ...e.message.split('\n')],
        null,
      );
    }
    final reading = _reading(id, file);
    if (reading == null) {
      return (null, held[id]!, null);
    }
    final size = file.lengthSync();
    final moduleFormat = readModuleFormat(file.path);
    final moduleSha256 = crypto.sha256
        .convert(file.readAsBytesSync())
        .toString();
    final (:url, :problem, release: _) = await _upload(_builds, file);
    _remove(file);
    if (url == null) {
      return (null, [problem], null);
    }
    numbering.released(id, version, reading);
    xtLinked += outcome.links.linked;
    xtByHref += outcome.links.byHref;
    xtUnresolved += outcome.links.unresolved;
    final meta = outcome.meta;

    return (
      IndexModule(
        id: id,
        type: 'bible',
        source: editionSource,
        abbreviation: meta.abbreviation,
        name: meta.name,
        description: meta.description,
        language: meta.language,
        languageName: edition.languageName,
        languageNameEnglish: edition.languageNameEnglish,
        script: meta.script ?? edition.script,
        direction: meta.direction,
        license: meta.license,
        copyright: meta.copyright,
        books: outcome.books,
        size: size,
        sha256: moduleSha256,
        url: url.toString(),
        version: version,
        moduleFormat: moduleFormat,
        generator: currentGenerator,
      ),
      const <String>[],
      outcome,
    );
  }

  // Выкладывает [file] в очередной выпуск [releases]; выпуск узнаётся
  // и файл выкладывается с повторами до [uploadRetries] раз. Удалось —
  // выпуск и адрес; нет — `null` и причина. [RateLimitException]
  // не повторяется и ставит [rateLimited].
  Future<({String? release, Uri? url, String problem})> _upload(
    _Releases releases,
    File file, {
    bool prerelease = false,
  }) async {
    String? release;
    for (var attempt = 0; ; attempt++) {
      try {
        release ??= await releases.next();

        return (
          release: release,
          url: await publisher.upload(release, file, prerelease: prerelease),
          problem: '',
        );
      } on Exception catch (e) {
        final problem =
            'cannot upload ${p.basename(file.path)} to '
            '${release ?? releases.current}: $e';
        if (e is RateLimitException) {
          rateLimited = true;

          return (release: null, url: null, problem: problem);
        }
        if (attempt >= uploadRetries) {
          uploadFailures++;

          return (release: null, url: null, problem: problem);
        }
        await pause(Duration(seconds: 2 << attempt));
      }
    }
  }

  // Как собранная Библия [id] в [file] считает стихи; `null` — не так, как
  // выпущенная: версия задержана, причины — в [held], файл удалён.
  Numbering? _reading(String id, File file) {
    final reading = Numbering.ofFile(file.path);
    final reasons = numbering.refusal(id, reading);
    if (reasons == null) {
      return reading;
    }
    held[id] = reasons;
    _remove(file);

    return null;
  }

  void _remove(File file) {
    if (!keepFiles && file.existsSync()) {
      file.deleteSync();
    }
  }
}

// Запись указателя для собранного модуля [built] перевода [t] по адресу
// [url] с версией [version] и номером формата файла [moduleFormat].
IndexModule _entry(
  EbibleTranslation t,
  Built built,
  Uri url,
  String version,
  int moduleFormat,
) {
  final meta = built.meta;

  return IndexModule(
    id: t.translationId,
    type: 'bible',
    source: 'ebible',
    abbreviation: meta.abbreviation,
    name: meta.name,
    description: meta.description,
    language: meta.language,
    languageName: t.languageName,
    languageNameEnglish: t.languageNameInEnglish,
    script: meta.script ?? 'Zyyy',
    direction: meta.direction,
    license: meta.license,
    copyright: meta.copyright,
    books: built.books,
    size: built.size,
    sha256: built.sha256,
    url: url.toString(),
    version: version,
    moduleFormat: moduleFormat,
    generator: currentGenerator,
  );
}

// Выпуски одного вида за прогон: `<base>`, `<base>-2`, `<base>-3`…
// по [releaseFileLimit] файлов.
final class _Releases {
  _Releases(this._publisher, this._base);

  final Publisher _publisher;
  final String _base;

  var _part = 1;

  // Файлов в текущем выпуске: что там было плюс что добавил прогон.
  int? _count;

  String get _name => _part == 1 ? _base : '$_base-$_part';

  // Выпуск, в который идёт следующий файл, если в нём есть место.
  String get current => _name;

  // Выпуск для следующего файла.
  Future<String> next() async {
    while (true) {
      final count = _count ??= await _publisher.assetCount(_name);
      if (count < releaseFileLimit) {
        _count = count + 1;

        return _name;
      }
      _part++;
      _count = null;
    }
  }
}

Future<void> _sleep(Duration duration) => Future<void>.delayed(duration);

DateTime _utcNow() => DateTime.now().toUtc();
