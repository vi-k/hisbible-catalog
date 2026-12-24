import 'package:catalog_builder/src/catalog/catalog_index.dart';
import 'package:catalog_builder/src/crosswire/crosswire_build.dart';

/// Значение `source` записи указателя для толкования из своего архива.
const commentarySource = 'commentary';

/// Кто, кроме толкования из своего архива, держит [id] в каталоге; `null` —
/// никто, и толкование с этим id можно выложить и собрать.
///
/// Одно правило на выкладку архива и на прогон каталога: выложенный архив,
/// который прогон откажется собирать, красил бы каждую сборку. Id держат
/// модули CrossWire, издания [editionIds], модули авторов [authorIds],
/// переводы eBible [tableIds] и записи указателя [index] — отозванные тоже:
/// модуль с этим id уже стоит у читателей, и толкование пришло бы им его
/// обновлением. Толкование, которое уже в указателе, держит id само. Чем был
/// отозванный модуль, указатель не помнит, поэтому отказ получает
/// и отозванное толкование: чтобы его вернуть, запись убирают
/// из `withdrawn` руками.
String? commentaryIdHolder(
  String id, {
  required CatalogIndex index,
  required Set<String> editionIds,
  required Set<String> authorIds,
  required Set<String> tableIds,
}) {
  if (isCrosswireCatalogId(id)) {
    return 'a CrossWire module';
  }
  final source = index.modules
      .where((module) => module.id == id)
      .firstOrNull
      ?.source;
  if (source == commentarySource) {
    return null;
  }

  return switch (id) {
    _ when editionIds.contains(id) => 'an edition',
    _ when authorIds.contains(id) => "an author's translation",
    _ when tableIds.contains(id) => 'a translation of eBible.org',
    _ when source != null => 'a module of $source in the index',
    _ when index.withdrawn.any((module) => module.id == id) =>
      'a module withdrawn from the catalog',
    _ => null,
  };
}
