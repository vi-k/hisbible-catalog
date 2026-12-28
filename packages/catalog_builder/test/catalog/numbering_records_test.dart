import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

// Записи о счёте стихов самого репозитория.
void main() {
  final root = Directory(p.join('..', '..'));
  final records = readNumberingLock(root);

  test('every Bible of the index has a record of its version', () {
    final index = CatalogIndex.parse(
      File(p.join(root.path, 'index', 'index.json')).readAsStringSync(),
    );

    expect(
      [
        for (final module in index.modules)
          if (module.type == 'bible' &&
              records[module.id]?.version != module.version)
            module.id,
      ],
      isEmpty,
      reason: 'run dart run catalog_builder:build --fill-numbering',
    );
  });

  // Правила чтения действуют и на уже выпущенные модули: их перемену видно
  // по записям, без единой сборки.
  test('the reading rules read the records as they are', () {
    expect(
      {
        for (final MapEntry(key: id, value: record) in records.entries)
          if ('${record.numbering.reread().toJson()}' !=
              '${record.numbering.toJson()}')
            id: describeChanges(
              numberingChanges(record.numbering, record.numbering.reread()),
            ),
      },
      isEmpty,
      reason: 'run dart run catalog_builder:build --accept-numbering --rules',
    );
  });

  test('held versions read back', () {
    final held = readNumberingHeld(root);

    expect(
      numberingHeldToJson(parseNumberingHeld(numberingHeldToJson(held))),
      numberingHeldToJson(held),
    );
  });
}
