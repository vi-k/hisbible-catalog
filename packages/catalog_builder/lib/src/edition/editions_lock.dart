import 'dart:convert';

/// Отпечатки того, из чего собраны свои модули каталога: id издания →
/// `editionDigest` его папки на момент сборки модуля, id толкования → sha256
/// его архива. Там же — записи модулей авторов ([AuthorLock]). Пишет прогон
/// каталога.
const editionsLockPath = 'sources/editions.lock.json';

/// Запись модуля автора в `editions.lock.json`: из чего собран модуль
/// каталога и какие архивы он уже сменил.
final class AuthorLock {
  /// Создаёт запись.
  const AuthorLock({
    required this.digest,
    required this.archive,
    required this.revised,
    this.replaced = const {},
  });

  /// Отпечаток настроек и архива, из которых собран модуль
  /// (`authorDigest`).
  final String digest;

  /// SHA-256 архива, из которого собран модуль.
  final String archive;

  /// Последняя дата истории изменений в этом архиве, `YYYY-MM-DD`.
  final String revised;

  /// SHA-256 архивов, которые каталог выпускал раньше: снова оказавшись
  /// на сайте автора, они не выходят обновлением.
  final Set<String> replaced;

  Map<String, Object?> _toJson() => {
    'digest': digest,
    'archive': archive,
    'revised': revised,
    'replaced': replaced.toList()..sort(),
  };
}

/// Читает отпечатки изданий из `editions.lock.json`:
/// `{"<id>": {"digest": "<sha256>"}}`; записи модулей авторов — с полем
/// `archive` — пропускает, их читает [parseAuthorLocks]. Другой вид —
/// [FormatException].
Map<String, String> parseEditionsLock(String json) => {
  for (final MapEntry(:key, :value) in _entries(json))
    if (!_isAuthor(value))
      key: switch (value) {
        {'digest': final String digest} => digest,
        _ => throw FormatException(
          'editions.lock.json: $key has no string digest',
        ),
      },
};

/// Читает записи модулей авторов из `editions.lock.json`: id → `digest`,
/// `archive`, `revised` и `replaced`. Другой вид — [FormatException].
Map<String, AuthorLock> parseAuthorLocks(String json) => {
  for (final MapEntry(:key, :value) in _entries(json))
    if (_isAuthor(value))
      key: switch (value) {
        {
          'digest': final String digest,
          'archive': final String archive,
          'revised': final String revised,
          'replaced': final List<Object?> replaced,
        }
            when replaced.every((sha256) => sha256 is String) =>
          AuthorLock(
            digest: digest,
            archive: archive,
            revised: revised,
            replaced: {...replaced.cast<String>()},
          ),
        _ => throw FormatException(
          'editions.lock.json: $key is not an author module',
        ),
      },
};

bool _isAuthor(Object? value) =>
    value is Map<String, Object?> && value.containsKey('archive');

Iterable<MapEntry<String, Object?>> _entries(String json) {
  final Object? root;
  try {
    root = jsonDecode(json);
  } on FormatException catch (e) {
    throw FormatException('editions.lock.json is not JSON: ${e.message}');
  }
  if (root is! Map<String, Object?>) {
    throw const FormatException('editions.lock.json: not an object');
  }

  return root.entries;
}

/// JSON `editions.lock.json` с отпечатками изданий [digests] и записями
/// модулей авторов [authors]: по id, с отступом в два пробела и переводом
/// строки в конце.
String editionsLockToJson(
  Map<String, String> digests, {
  Map<String, AuthorLock> authors = const {},
}) {
  final ids = {...digests.keys, ...authors.keys}.toList()..sort();

  return '${const JsonEncoder.withIndent('  ').convert({
    for (final id in ids) id: authors[id]?._toJson() ?? {'digest': digests[id]},
  })}\n';
}
