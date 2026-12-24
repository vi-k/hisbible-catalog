import 'dart:convert';

import 'package:catalog_builder/src/catalog/publisher.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';

/// Архивы толкований, из которых прогон каталога собирает модули: пишет
/// `--publish-commentary`, коммитит человек.
const commentariesLockPath = 'sources/commentaries.lock.json';

/// Выпуск, в котором лежат архивы толкований — все в одном: лишний архив
/// виден по списку его файлов.
const commentaryRelease = 'commentaries';

/// Имя файла архива толкования [id] версии [version].
String commentaryAsset(String id, String version) => '$id-$version.zip';

/// Запись архива толкования в `sources/commentaries.lock.json`.
final class CommentarySource {
  /// Создаёт запись.
  const CommentarySource({
    required this.url,
    required this.sha256,
    required this.version,
    required this.published,
    this.withdrawn = const [],
  });

  /// Адрес архива: файл выпуска этого репозитория.
  final String url;

  /// SHA-256 архива.
  final String sha256;

  /// Версия архива из его `commentary.json`.
  final String version;

  /// Когда архив выложен, `YYYY-MM-DD`.
  final String published;

  /// Коды книг, которые архив называет изъятыми.
  final List<String> withdrawn;

  /// Отпечаток записи: сменился — модуль собирают заново.
  ///
  /// Без изъятых книг — [sha256]. Книга, вписанная в [withdrawn] руками при
  /// прежнем архиве, меняет отпечаток: иначе модуль с ней остался бы
  /// в каталоге без сборки, а с ней и без отказа.
  String get digest => withdrawn.isEmpty
      ? sha256
      : crypto.sha256
            .convert(
              utf8.encode('$sha256\n${([...withdrawn]..sort()).join('\n')}'),
            )
            .toString();

  /// Файл выпуска по адресу [url].
  ReleaseAsset get asset => releaseAssetOf(url)!;
}

/// Читает `commentaries.lock.json`: id модуля → запись архива.
///
/// Не JSON, другая форма, адрес не файла выпуска этого репозитория, версия
/// не [moduleVersionDate] или `withdrawn` не список строк —
/// [FormatException].
Map<String, CommentarySource> parseCommentariesLock(String json) {
  final Object? root;
  try {
    root = jsonDecode(json);
  } on FormatException catch (e) {
    throw FormatException('commentaries.lock.json is not JSON: ${e.message}');
  }
  if (root is! Map<String, Object?>) {
    throw const FormatException('commentaries.lock.json: not an object');
  }

  return {
    for (final MapEntry(key: id, :value) in root.entries)
      id: switch (value) {
        {
          'url': final String url,
          'sha256': final String sha256,
          'version': final String version,
          'published': final String published,
          'withdrawn': final List<Object?> withdrawn,
        }
            when releaseAssetOf(url) != null &&
                moduleVersionDate(version) != null &&
                withdrawn.every((code) => code is String) =>
          CommentarySource(
            url: url,
            sha256: sha256,
            version: version,
            published: published,
            withdrawn: withdrawn.cast<String>(),
          ),
        _ => throw FormatException('commentaries.lock.json: bad entry $id'),
      },
  };
}

/// JSON `commentaries.lock.json` по id, с отступом в два пробела и переводом
/// строки в конце.
String commentariesLockToJson(Map<String, CommentarySource> lock) {
  final ids = lock.keys.toList()..sort();
  Map<String, Object> entry(CommentarySource source) => {
    'url': source.url,
    'sha256': source.sha256,
    'version': source.version,
    'published': source.published,
    'withdrawn': source.withdrawn,
  };

  final entries = {for (final id in ids) id: entry(lock[id]!)};

  return '${const JsonEncoder.withIndent('  ').convert(entries)}\n';
}
