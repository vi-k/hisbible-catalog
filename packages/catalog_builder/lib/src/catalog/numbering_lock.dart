import 'dart:convert';

import 'package:catalog_builder/src/catalog/catalog_index.dart';
import 'package:catalog_builder/src/catalog/numbering.dart';

/// Как считают стихи выпущенные Библии каталога: id → версия и её чтение.
/// Пишет прогон каталога.
const numberingLockPath = 'sources/numbering.lock.json';

/// Собранные версии, которые не вышли: они считают стихи не так, как
/// выпущенные, и ждут `--accept-numbering`.
const numberingHeldPath = 'sources/numbering-held.json';

/// Чтение выпущенной версии.
final class NumberingRecord {
  /// Создаёт запись версии [version].
  const NumberingRecord(this.version, this.numbering);

  /// Версия модуля в указателе.
  final String version;

  /// Как она считает стихи.
  final Numbering numbering;
}

/// Чтение задержанной версии.
final class HeldNumbering {
  /// Создаёт запись задержанной версии.
  const HeldNumbering({
    required this.fingerprint,
    required this.numbering,
    this.allowed = false,
  });

  /// Отпечаток перемены: выпущенное чтение и это.
  final String fingerprint;

  /// Как она считает стихи.
  final Numbering numbering;

  /// Подтверждена ли перемена.
  final bool allowed;

  /// Та же версия с подтверждённой переменой.
  HeldNumbering allow() => HeldNumbering(
    fingerprint: fingerprint,
    numbering: numbering,
    allowed: true,
  );
}

/// Читает `numbering.lock.json`: `{"<id>": {"version": …, "books": {…}}}`.
/// Другой вид — [FormatException].
Map<String, NumberingRecord> parseNumberingLock(String json) => {
  for (final MapEntry(:key, :value) in _entries(
    json,
    'numbering.lock.json',
  ).entries)
    key: switch (value) {
      {'version': final String version, 'books': final Object? books} =>
        NumberingRecord(
          version,
          Numbering.fromJson(books, 'numbering.lock.json: $key'),
        ),
      _ => throw FormatException(
        'numbering.lock.json: $key has no version and books',
      ),
    },
};

/// Читает `numbering-held.json`: `{"<id>": {"fingerprint": …,
/// "allowed": …, "books": {…}}}`. Другой вид — [FormatException].
Map<String, HeldNumbering> parseNumberingHeld(String json) => {
  for (final MapEntry(:key, :value) in _entries(
    json,
    'numbering-held.json',
  ).entries)
    key: switch (value) {
      {
        'fingerprint': final String fingerprint,
        'allowed': final bool allowed,
        'books': final Object? books,
      } =>
        HeldNumbering(
          fingerprint: fingerprint,
          numbering: Numbering.fromJson(books, 'numbering-held.json: $key'),
          allowed: allowed,
        ),
      _ => throw FormatException(
        'numbering-held.json: $key has no fingerprint, allowed and books',
      ),
    },
};

Map<String, Object?> _entries(String json, String file) {
  final Object? root;
  try {
    root = jsonDecode(json);
  } on FormatException catch (e) {
    throw FormatException('$file is not JSON: ${e.message}');
  }

  return root is Map<String, Object?>
      ? root
      : throw FormatException('$file: not an object');
}

/// JSON записей [records]: по id, книга на строку, перевод строки в конце.
String numberingLockToJson(Map<String, NumberingRecord> records) => _encode(
  records,
  (record) => {'version': record.version, 'books': record.numbering.toJson()},
);

/// JSON задержанных версий [held]: по id, книга на строку, перевод строки
/// в конце.
String numberingHeldToJson(Map<String, HeldNumbering> held) => _encode(
  held,
  (version) => {
    'fingerprint': version.fingerprint,
    'allowed': version.allowed,
    'books': version.numbering.toJson(),
  },
);

String _encode<T>(Map<String, T> items, Map<String, Object?> Function(T) of) {
  final sorted = {
    for (final id in items.keys.toList()..sort()) id: of(items[id] as T),
  };

  return '${const JsonEncoder.withIndent('  ').convert(sorted)}\n';
}

/// Версии Библий, которые в каталоге [index] есть, по id, и все отозванные —
/// `null`: ни вида, ни версии отозванного модуля указатель не помнит.
Map<String, String?> knownBibles(CatalogIndex index) => {
  for (final module in index.withdrawn) module.id: null,
  for (final module in index.modules)
    if (module.type == 'bible') module.id: module.version,
};

/// Сверка счёта собранных Библий с выпущенными.
final class NumberingCheck {
  /// Создаёт сверку с записями [records] и задержанными версиями [held];
  /// [known] — Библии, которые в каталоге есть или были ([knownBibles]):
  /// без записи о выпущенной версии они не выходят.
  NumberingCheck({
    required Map<String, NumberingRecord> records,
    required Map<String, HeldNumbering> held,
    required Map<String, String?> known,
  }) : known = {...known},
       records = {...records},
       held = {...held};

  /// Записи выпущенных версий; меняются по ходу прогона.
  final Map<String, NumberingRecord> records;

  /// Задержанные версии; меняются по ходу прогона.
  final Map<String, HeldNumbering> held;

  /// Версии Библий, которые в каталоге есть или были, по id.
  final Map<String, String?> known;

  /// Счёт выпущенной версии издания [id]; `null` — записи нет или она
  /// о другой версии, не о той, что у читателей.
  Numbering? releasedNumbering(String id) {
    final record = records[id];
    final version = known[id];

    return record == null || (version != null && version != record.version)
        ? null
        : record.numbering;
  }

  /// Id задержанных версий, чью перемену подтвердили.
  Set<String> get allowed => {
    for (final MapEntry(:key, :value) in held.entries)
      if (value.allowed) key,
  };

  /// Почему версию издания [id], которая считает стихи как [next], нельзя
  /// выпустить, строками отчёта; `null` — можно. Версия, которую нельзя,
  /// встаёт в [held].
  ///
  /// Сверяется она всегда с выпущенной. Подтверждение разрешает только те
  /// перемены, которые видел человек: пришла версия с другой — она снова
  /// задержана.
  List<String>? refusal(String id, Numbering next) {
    final released = releasedNumbering(id);
    if (released == null && !known.containsKey(id)) {
      return null;
    }
    final seen = held[id];
    final changes = released == null ? null : numberingChanges(released, next);
    if (changes == null) {
      if (seen != null &&
          seen.allowed &&
          numberingChanges(seen.numbering, next).isEmpty) {
        return null;
      }
    } else {
      final allowed = seen == null || !seen.allowed
          ? const <Object>{}
          : {
              for (final change in numberingChanges(released!, seen.numbering))
                change.target,
            };
      if (changes.every((change) => allowed.contains(change.target))) {
        return null;
      }
    }
    final fingerprint = numberingFingerprint(released, next);
    held[id] = HeldNumbering(fingerprint: fingerprint, numbering: next);

    const forgotten =
        'the catalog does not remember how the version it released counts '
        'verses; a released module is read by --fill-numbering';
    final command =
        'if this is right: dart run catalog_builder:build '
        '--accept-numbering $id $fingerprint';

    return [
      if (released == null) forgotten else ...describeNumbering(released, next),
      command,
    ];
  }

  /// Версия [version] издания [id], которая считает стихи как [numbering],
  /// вышла.
  void released(String id, String version, Numbering numbering) {
    records[id] = NumberingRecord(version, numbering);
    known[id] = version;
    held.remove(id);
  }
}
