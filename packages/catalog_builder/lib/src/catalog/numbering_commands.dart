import 'dart:io';

import 'package:catalog_builder/src/catalog/catalog_index.dart';
import 'package:catalog_builder/src/catalog/fetcher.dart';
import 'package:catalog_builder/src/catalog/numbering.dart';
import 'package:catalog_builder/src/catalog/numbering_lock.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:path/path.dart' as p;

/// Записи `sources/numbering.lock.json` репозитория [root]; нет файла —
/// пусто.
Map<String, NumberingRecord> readNumberingLock(Directory root) =>
    _read(root, numberingLockPath, parseNumberingLock) ?? const {};

/// Задержанные версии `sources/numbering-held.json` репозитория [root]; нет
/// файла — пусто.
Map<String, HeldNumbering> readNumberingHeld(Directory root) =>
    _read(root, numberingHeldPath, parseNumberingHeld) ?? const {};

/// Задержанные версии пробной сборки (`--dry-run`).
const dryRunNumberingHeldPath = 'out/dry-run/numbering-held.json';

T? _read<T>(Directory root, String path, T Function(String json) parse) {
  final file = File(p.join(root.path, path));

  return file.existsSync() ? parse(file.readAsStringSync()) : null;
}

void _write(Directory root, String path, String json) {
  File(p.join(root.path, path))
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(json);
}

/// Подтверждает перемену счёта задержанной версии издания [id] с отпечатком
/// [fingerprint]: ставит в `sources/numbering-held.json` репозитория [root]
/// отметку, с которой следующая сборка версию выпустит.
///
/// Версию, которую задержала пробная сборка (`--dry-run`), берёт
/// из [dryRunNumberingHeldPath]. Запись о выпущенной версии остаётся: она
/// о том, что у читателей. Нет такой версии или отпечаток другой — код 1
/// и ничего не пишется.
int acceptNumbering(
  Directory root,
  String id,
  String fingerprint, {
  required StringSink out,
  required StringSink err,
}) {
  final held = readNumberingHeld(root);
  final seen = [
    ?held[id],
    ?_read(root, dryRunNumberingHeldPath, parseNumberingHeld)?[id],
  ];
  if (seen.isEmpty) {
    err.writeln('no held version of $id in $numberingHeldPath');

    return 1;
  }
  final version = seen
      .where((version) => version.fingerprint == fingerprint)
      .firstOrNull;
  if (version == null) {
    err.writeln(
      'the held version of $id is ${seen.first.fingerprint}, not $fingerprint: '
      'read the report of the last build',
    );

    return 1;
  }
  _write(
    root,
    numberingHeldPath,
    numberingHeldToJson({...held, id: version.allow()}),
  );
  final index = _read(root, 'index/index.json', CatalogIndex.parse);
  final released = NumberingCheck(
    records: readNumberingLock(root),
    held: held,
    known: index == null ? const {} : knownBibles(index),
  ).releasedNumbering(id);
  final lines = released == null
      ? const ['the first record of how it counts verses']
      : describeNumbering(released, version.numbering);
  for (final line in lines) {
    out.writeln('allowed: $id: $line');
  }
  out.writeln('commit $numberingHeldPath; the next build releases $id');

  return 0;
}

/// Пересчитывает записи репозитория [root] сегодняшними правилами чтения
/// и печатает, какие главы стали считать стихи иначе.
///
/// У задержанной версии пересчитывается и отпечаток, а подтверждение
/// остаётся, пока перемены в ней те же.
int rereadNumbering(Directory root, {required StringSink out}) {
  final records = readNumberingLock(root);
  final held = readNumberingHeld(root);
  final next = <String, NumberingRecord>{};
  var rewritten = 0;
  var changed = 0;
  for (final MapEntry(key: id, value: record) in records.entries) {
    final reading = record.numbering.reread();
    if ('${reading.toJson()}' == '${record.numbering.toJson()}') {
      next[id] = record;
      continue;
    }
    rewritten++;
    next[id] = NumberingRecord(record.version, reading);
    final lines = describeNumbering(record.numbering, reading);
    if (lines.isNotEmpty) {
      changed++;
    }
    for (final line in lines) {
      out.writeln('$id: $line');
    }
  }
  _write(root, numberingLockPath, numberingLockToJson(next));
  if (held.isNotEmpty) {
    _write(
      root,
      numberingHeldPath,
      numberingHeldToJson({
        for (final MapEntry(key: id, value: version) in held.entries)
          id: _rereadHeld(
            version,
            before: records[id]?.numbering,
            after: next[id]?.numbering,
          ),
      }),
    );
  }
  out.writeln(
    'read again ${records.length}, rewritten $rewritten, of them count '
    'verses differently $changed',
  );

  return 0;
}

// Задержанная версия [version] по сегодняшним правилам; выпущенная
// по прежним — [before], по сегодняшним — [after].
HeldNumbering _rereadHeld(
  HeldNumbering version, {
  required Numbering? before,
  required Numbering? after,
}) {
  final reading = version.numbering.reread();
  Set<Object> targets(Numbering? released, Numbering next) => {
    if (released != null)
      for (final change in numberingChanges(released, next)) change.target,
  };

  return HeldNumbering(
    fingerprint: numberingFingerprint(after, reading),
    numbering: reading,
    allowed:
        version.allowed &&
        targets(before, version.numbering).containsAll(targets(after, reading)),
  );
}

// Сколько модулей [fillNumbering] качает разом.
const _downloads = 8;

/// Заводит записи Библиям указателя репозитория [root], у которых записи нет
/// или она о другой версии: качает выпущенный модуль, сверяет sha256
/// и читает его.
///
/// Непрочитанный модуль — строка в [err] и код 1; прочитанные записаны.
Future<int> fillNumbering(
  Directory root, {
  required Fetcher fetcher,
  required StringSink out,
  required StringSink err,
}) async {
  final index = _read(root, 'index/index.json', CatalogIndex.parse);
  final records = {...readNumberingLock(root)};
  final queue = [
    for (final module in index?.modules ?? const <IndexModule>[])
      if (module.type == 'bible' &&
          records[module.id]?.version != module.version)
        module,
  ];
  out.writeln('modules to read: ${queue.length}');
  final work = Directory.systemTemp.createTempSync('fill_numbering');
  var next = 0;
  var read = 0;
  var failed = 0;
  Future<void> take() async {
    while (next < queue.length) {
      final module = queue[next++];
      final id = module.id;
      final file = File(p.join(work.path, '$id.hb'));
      try {
        final bytes = await fetcher.get(Uri.parse(module.url));
        final sha256 = crypto.sha256.convert(bytes).toString();
        if (sha256 != module.sha256) {
          throw FormatException('sha256 $sha256, expected ${module.sha256}');
        }
        file.writeAsBytesSync(bytes);
        final reading = Numbering.ofFile(file.path);
        if (records[id]?.numbering case final old?) {
          for (final line in describeNumbering(old, reading)) {
            out.writeln('$id: $line');
          }
        }
        records[id] = NumberingRecord(module.version, reading);
        read++;
        if (read % 100 == 0) {
          out.writeln('read $read of ${queue.length}');
        }
      } on Exception catch (e) {
        failed++;
        err.writeln('cannot read $id: $e');
      } finally {
        if (file.existsSync()) {
          file.deleteSync();
        }
      }
    }
  }

  try {
    await [for (var i = 0; i < _downloads; i++) take()].wait;
  } finally {
    work.deleteSync(recursive: true);
    _write(root, numberingLockPath, numberingLockToJson(records));
  }
  out.writeln('read $read, failed $failed, records ${records.length}');

  return failed == 0 ? 0 : 1;
}

/// Сверяет счёт модуля [path] издания [id], собранного на своей машине,
/// с выпущенным, по файлам репозитория [root]: так перемену видно
/// и подтверждают до отправки.
///
/// `true` — версия вышла бы. Иначе перемены идут в [out], а чтение —
/// в `sources/numbering-held.json`.
bool checkNumbering(
  Directory root,
  String id,
  String path, {
  required StringSink out,
}) {
  final index = _read(root, 'index/index.json', CatalogIndex.parse);
  if (index == null) {
    return true;
  }
  final held = readNumberingHeld(root);
  final check = NumberingCheck(
    records: readNumberingLock(root),
    held: held,
    known: knownBibles(index),
  );
  final reasons = check.refusal(id, Numbering.ofFile(path));
  if (reasons == null) {
    return true;
  }
  out.writeln('numbering changed, the build will hold this version of $id:');
  for (final reason in reasons) {
    out.writeln('  $reason');
  }
  _write(root, numberingHeldPath, numberingHeldToJson(check.held));

  return false;
}
