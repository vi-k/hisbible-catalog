import 'dart:io';

import 'package:catalog_builder/src/author/author_source.dart';
import 'package:catalog_builder/src/catalog/catalog_index.dart';
import 'package:catalog_builder/src/catalog/catalog_run.dart';
import 'package:catalog_builder/src/catalog/deletions.dart';
import 'package:catalog_builder/src/catalog/fetcher.dart';
import 'package:catalog_builder/src/catalog/publisher.dart';
import 'package:catalog_builder/src/commentary/commentaries_lock.dart';
import 'package:catalog_builder/src/commentary/commentary_build.dart';
import 'package:catalog_builder/src/commentary/commentary_ids.dart';
import 'package:catalog_builder/src/ebible/translations_csv.dart';
import 'package:catalog_builder/src/edition/edition_build.dart';
import 'package:catalog_builder/src/text_helpers.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;

/// Выкладывает архив толкования [zipPath] в выпуск [commentaryRelease]
/// и пишет его в `sources/commentaries.lock.json` каталога [root]; прежний
/// архив того же id идёт в `sources/pending-deletions.json`.
///
/// Сначала из архива собирается модуль — негодный архив не выкладывается,
/// как и архив с пометкой `private`, архив с чужим id (чей он, говорит
/// [commentaryIdHolder]; таблицу переводов eBible даёт [readTable])
/// и архив не новее записанного. Книга, которую записанный архив назвал
/// изъятой, обязана быть изъятой и в новом: вернуть её можно, только убрав
/// её код из записи руками.
/// Файл с тем же именем в выпуске не заменяется: тот же архив (выкладка
/// прошла, а запись — нет) принимается, другой — отказ. Выложенный файл
/// скачивается по своему адресу и сверяется до записи. Список удалений
/// пишется раньше записи: сорвалось между ними — прежний архив защищён
/// прежней записью, а повтор команды доведёт дело до конца.
///
/// [dryRun] ничего не выкладывает и не пишет. Код выхода: 0 — готово, 1 —
/// нет, причина в [err].
Future<int> publishCommentary(
  String zipPath, {
  required Fetcher fetcher,
  required Publisher publisher,
  required Directory root,
  required Future<String> Function() readTable,
  required DateTime now,
  required bool dryRun,
  required StringSink out,
  required StringSink err,
}) async {
  final temp = Directory.systemTemp.createTempSync('publish_commentary');
  try {
    final bytes = File(zipPath).readAsBytesSync();
    final built = buildCommentary(bytes, p.join(temp.path, 'm.hb'), now: now);
    final id = built.id;
    final version = built.archiveVersion;
    if (!translationIdPattern.hasMatch(id)) {
      throw FormatException('id "$id" is not letters, digits, _ and -');
    }
    if (built.private) {
      throw FormatException('"$id" is private: true in $commentaryAboutFile');
    }
    out.writeln(built.summary());
    final sha256 = crypto.sha256.convert(bytes).toString();

    final indexFile = File(p.join(root.path, 'index', 'index.json'));
    final editions = scanEditions(root);
    final authors = scanAuthors(root);
    final holder = commentaryIdHolder(
      id,
      index: indexFile.existsSync()
          ? CatalogIndex.parse(indexFile.readAsStringSync())
          : CatalogIndex.empty(),
      editionIds: {
        for (final edition in editions.editions) edition.id,
        ...editions.broken.keys,
      },
      authorIds: {
        for (final author in authors.authors) author.id,
        ...authors.broken.keys,
      },
      tableIds: {
        for (final row in parseTranslationsCsv(await readTable()))
          row.translationId,
      },
    );
    if (holder != null) {
      throw FormatException('the id $id belongs to $holder');
    }

    final lockFile = File(p.join(root.path, commentariesLockPath));
    final lock = lockFile.existsSync()
        ? parseCommentariesLock(lockFile.readAsStringSync())
        : <String, CommentarySource>{};
    final old = lock[id];
    if (old != null && old.sha256 == sha256) {
      out.writeln('$id $version is already in $commentariesLockPath');

      return 0;
    }
    if (old != null) {
      final order = _compareVersions(version, old.version);
      if (order < 0) {
        throw FormatException(
          'version $version is older than ${old.version} in '
          '$commentariesLockPath',
        );
      }
      if (order == 0) {
        throw FormatException(
          '$commentariesLockPath names another archive of version $version; '
          'give this one a new version, such as ${_nextVersion(version)}',
        );
      }
      final back = old.withdrawn.toSet().difference(built.withdrawn.toSet());
      if (back.isNotEmpty) {
        throw FormatException(
          '${back.join(', ')} withdrawn before, but not in withdrawn of this '
          'archive; to bring a book back on purpose, take its code out of '
          '$commentariesLockPath first',
        );
      }
    }
    final asset = commentaryAsset(id, version);
    if (dryRun) {
      out.writeln('would upload $commentaryRelease/$asset');
      if (old != null) {
        final (:release, asset: former) = old.asset;
        out.writeln('would delete $release/$former');
      }

      return 0;
    }
    final present = await publisher.assets(commentaryRelease);
    if (!present.containsKey(asset)) {
      final file = File(p.join(temp.path, asset))..writeAsBytesSync(bytes);
      await publisher.upload(commentaryRelease, file, prerelease: true);
    }
    final url = releaseAssetUrl(commentaryRelease, asset);
    final served = crypto.sha256.convert(await fetcher.get(url)).toString();
    if (served != sha256) {
      throw FormatException(
        '$commentaryRelease/$asset holds another archive (sha256 $served); '
        'give this one a new version, such as ${_nextVersion(version)}',
      );
    }

    if (old != null) {
      final pendingFile = File(p.join(root.path, pendingDeletionsPath));
      final pending = pendingFile.existsSync()
          ? parseDeletions(pendingFile.readAsStringSync())
          : const <ReleaseAsset>[];
      pendingFile
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(deletionsToJson({...pending, old.asset}.toList()));
    }
    lock[id] = CommentarySource(
      url: url.toString(),
      sha256: sha256,
      version: version,
      published: isoDate(now),
      withdrawn: built.withdrawn,
    );
    lockFile
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(commentariesLockToJson(lock));
    out.writeln('published $url; commit sources/ and run the catalog build');

    return 0;
  } on Exception catch (e) {
    err.writeln('commentary not published: $e');

    return 1;
  } finally {
    temp.deleteSync(recursive: true);
  }
}

// Правка версии [version]: `2026-12-23.2` — 2, без точки — 0.
int _revision(String version) =>
    int.parse(version.substring(10).replaceFirst('.', '').padLeft(1, '0'));

// Порядок версий архива: по дате, при той же дате — по правке.
int _compareVersions(String a, String b) {
  final byDate = moduleVersionDate(a)!.compareTo(moduleVersionDate(b)!);

  return byDate != 0 ? byDate : _revision(a).compareTo(_revision(b));
}

String _nextVersion(String version) =>
    '${moduleVersionDate(version)}.${_revision(version) + 1}';
