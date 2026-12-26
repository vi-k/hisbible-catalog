import 'dart:convert';
import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const russyn = IndexModule(
    id: 'russyn',
    type: 'bible',
    source: 'edition',
    abbreviation: 'russyn',
    name: 'Синодальный перевод',
    description: 'Русская Библия',
    language: 'ru',
    languageName: 'Русский',
    languageNameEnglish: 'Russian',
    script: 'Cyrl',
    extraScripts: ['Ethi'],
    direction: WritingDirection.ltr,
    license: 'PD',
    copyright: 'Public Domain',
    books: (ot: 39, nt: 27, dc: 0),
    size: 4567890,
    sha256: 'aa',
    url:
        'https://github.com/vi-k/hisbible-catalog/releases/download/'
        'build-2026-11-01/russyn-2025-03-04.hb',
    version: '2025-03-04',
    moduleFormat: 1,
    generator: 'catalog_builder 0.3.0',
  );
  const arb = IndexModule(
    id: 'arb-vd',
    type: 'bible',
    source: 'ebible',
    abbreviation: 'AVD',
    name: 'Van Dyck',
    language: 'ar',
    languageName: 'العربية',
    languageNameEnglish: 'Arabic',
    script: 'Arab',
    direction: WritingDirection.rtl,
    license: 'redistributable',
    books: (ot: 39, nt: 27, dc: 7),
    size: 1,
    sha256: 'bb',
    url: 'https://example.org/arb-vd.hb',
    version: '2024-01-02',
    moduleFormat: 1,
  );
  const index = CatalogIndex(
    format: 1,
    catalog: 'hisbible',
    name: 'HisBible',
    updated: '2026-11-01',
    modules: [arb, russyn],
    fonts: {
      'Ethi': IndexFont(
        family: 'Noto Sans Ethiopic',
        license: 'OFL-1.1',
        size: 512345,
        sha256: 'cc',
        url:
            'https://github.com/vi-k/hisbible-catalog/releases/download/'
            'fonts/NotoSansEthiopic-Regular.ttf',
      ),
    },
    withdrawn: [
      WithdrawnModule(
        id: 'xyz',
        abbreviation: 'xyz',
        name: 'Gone',
        since: '2026-12-01',
      ),
    ],
  );

  test('index round trips', () {
    final json = index.toJson();

    expect(CatalogIndex.parse(json), index);
    expect(CatalogIndex.parse(json).toJson(), json);
    expect(json, startsWith('{\n  "format": 1,\n  "catalog": "hisbible",'));
    expect(json, endsWith('}\n'));
    final unsorted = CatalogIndex(
      format: 1,
      catalog: 'hisbible',
      name: 'HisBible',
      updated: '2026-11-01',
      modules: const [russyn, arb],
      fonts: index.fonts,
      withdrawn: index.withdrawn,
    );
    expect(unsorted.toJson(), json, reason: 'modules are sorted by id');

    final root = jsonDecode(json) as Map<String, Object?>;
    expect(root.keys, [
      'format',
      'catalog',
      'name',
      'updated',
      'modules',
      'fonts',
      'withdrawn',
    ]);
    final modules = root['modules']! as List<Object?>;
    expect((modules.last! as Map<String, Object?>).keys, [
      'id',
      'type',
      'source',
      'abbreviation',
      'name',
      'description',
      'language',
      'languageName',
      'languageNameEnglish',
      'script',
      'extraScripts',
      'direction',
      'license',
      'copyright',
      'books',
      'size',
      'sha256',
      'url',
      'version',
      'moduleFormat',
      'generator',
    ]);
    final first = modules.first! as Map<String, Object?>;
    expect(first['direction'], 'rtl');
    expect(first.containsKey('extraScripts'), isFalse);
    expect(first['books'], {'ot': 39, 'nt': 27, 'dc': 7});
    expect(
      first.containsKey('description'),
      isFalse,
      reason: 'an empty field is not written',
    );
  });

  test('index round trips generator', () {
    final parsed = CatalogIndex.parse(index.toJson());

    expect(parsed.modules.last.generator, 'catalog_builder 0.3.0');
    expect(parsed.modules.first.generator, isNull);
    final root = jsonDecode(index.toJson()) as Map<String, Object?>;
    final modules = root['modules']! as List<Object?>;
    expect(
      (modules.first! as Map<String, Object?>).containsKey('generator'),
      isFalse,
    );
    expect(
      parsed.modules.last,
      isNot(
        CatalogIndex.parse(index.toJson().replaceAll('0.3.0', '0.2.0'))
            .modules
            .last,
      ),
      reason: 'the generator is part of equality',
    );
  });

  test('index parse skips unknown fields', () {
    final root = jsonDecode(index.toJson()) as Map<String, Object?>;
    root['future'] = {'x': 1};
    final modules = root['modules']! as List<Object?>;
    (modules.first! as Map<String, Object?>)['stars'] = 5;
    final fonts = root['fonts']! as Map<String, Object?>;
    (fonts['Ethi']! as Map<String, Object?>)['weight'] = 400;
    final withdrawn = root['withdrawn']! as List<Object?>;
    (withdrawn.first! as Map<String, Object?>)['why'] = 'gone';

    expect(
      CatalogIndex.parse(jsonEncode(root)),
      CatalogIndex.parse(index.toJson()),
    );
  });

  test('index without fonts and withdrawn reads them empty', () {
    final parsed = CatalogIndex.parse(
      '{"format": 1, "catalog": "hisbible", "name": "HisBible", '
      '"updated": "2026-11-01", "modules": []}',
    );

    expect(parsed.modules, isEmpty);
    expect(parsed.fonts, isEmpty);
    expect(parsed.withdrawn, isEmpty);
    expect(
      CatalogIndex.parse(CatalogIndex.empty().toJson()),
      CatalogIndex.empty(),
    );
  });

  test('old index without source reads as ebible', () {
    String module(String id) =>
        '{"id": "$id", "type": "bible", "abbreviation": "A", "name": "N", '
        '"language": "en", "languageName": "English", '
        '"languageNameEnglish": "English", "script": "Latn", '
        '"direction": "ltr", "license": "PD", '
        '"books": {"ot": 1, "nt": 0, "dc": 0}, "size": 1, "sha256": "aa", '
        '"url": "https://example.org/$id.hb", "version": "2022-11-25", '
        '"moduleFormat": 1}';
    final parsed = CatalogIndex.parse(
      '{"format": 1, "catalog": "hisbible", "name": "HisBible", '
      '"updated": "2026-11-01", '
      '"modules": [${module('russyn')}, ${module('crosswire-clarke')}]}',
    );

    expect(parsed.modules.map((m) => m.source), ['ebible', 'crosswire']);
    expect(
      jsonDecode(parsed.toJson()),
      containsPair('modules', everyElement(containsPair('source', anything))),
      reason: 'source is always written',
    );
  });

  test('index of another shape is a FormatException', () {
    expect(() => CatalogIndex.parse('[]'), throwsFormatException);
    expect(() => CatalogIndex.parse('{"format": 1}'), throwsFormatException);
    expect(
      () => CatalogIndex.parse(
        '{"format": 1, "catalog": "c", "name": "n", "updated": "u", '
        '"modules": [{"id": "x"}]}',
      ),
      throwsFormatException,
    );
  });

  test('sources lock round trips', () {
    const lock = SourcesLock({
      'b': LockedSource(
        id: 'b',
        updateDate: '2026-01-02',
        sha256: 'bb',
        release: 'sources-2026-11-01',
        asset: 'b-2026-01-02_usfm.zip',
        fetched: '2026-11-01',
      ),
      'a': LockedSource(
        id: 'a',
        updateDate: '2025-01-02',
        sha256: 'aa',
        release: 'sources-2026-11-01-2',
        asset: 'a-2025-01-02_usfm.zip',
        fetched: '2026-11-01',
      ),
    });
    final json = lock.toJson();

    expect(SourcesLock.parse(json), lock);
    expect(json.indexOf('"a"'), lessThan(json.indexOf('"b"')));
    expect(json, startsWith('{\n  "sources": {\n    "a": {\n'));
    expect(SourcesLock.parse('{"sources": {}, "x": 1}').entries, isEmpty);
    expect(() => SourcesLock.parse('{"sources": []}'), throwsFormatException);
  });

  test('fonts lock reads the scripts', () {
    const sha =
        'cc0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcd';
    final lock = FontsLock.parse('''
{"fonts": {"Ethi": {
  "family": "Noto Sans Ethiopic",
  "sourceUrl": "https://example.org/NotoSansEthiopic.zip",
  "file": "NotoSansEthiopic/unhinted/ttf/NotoSansEthiopic-Regular.ttf",
  "sha256": "$sha", "license": "OFL-1.1",
  "asset": "NotoSansEthiopic-Regular-cc012345.ttf", "note": "skipped"},
 "Copt": {
  "family": "Noto Sans Coptic",
  "sourceUrl": "https://example.org/NotoSansCoptic-Regular.ttf",
  "sha256": "$sha", "license": "OFL-1.1",
  "asset": "NotoSansCoptic-Regular-cc012345.ttf"}}}
''');

    expect(lock.fonts.keys, ['Ethi', 'Copt']);
    final font = lock.fonts['Ethi']!;
    expect(font.script, 'Ethi');
    expect(font.family, 'Noto Sans Ethiopic');
    expect(font.sourceUrl, 'https://example.org/NotoSansEthiopic.zip');
    expect(
      font.file,
      'NotoSansEthiopic/unhinted/ttf/NotoSansEthiopic-Regular.ttf',
    );
    expect(font.sha256, sha);
    expect(font.license, 'OFL-1.1');
    expect(font.asset, 'NotoSansEthiopic-Regular-cc012345.ttf');
    expect(lock.fonts['Copt']!.file, isNull);
    expect(FontsLock.parse('{"fonts": {}}').fonts, isEmpty);
    expect(() => FontsLock.parse('{"fonts": 1}'), throwsFormatException);
  });

  test('fonts lock asset carries the short sha256', () {
    const sha =
        'cc0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcd';
    String lock(String asset, {String sha256 = sha}) =>
        '''
{"fonts": {"Ethi": {
  "family": "Noto Sans Ethiopic",
  "sourceUrl": "https://example.org/NotoSansEthiopic-Regular.ttf",
  "sha256": "$sha256", "license": "OFL-1.1", "asset": "$asset"}}}
''';

    expect(
      FontsLock.parse(lock('NotoSansEthiopic-Regular-cc012345.ttf')).fonts,
      hasLength(1),
    );
    for (final asset in [
      'NotoSansEthiopic-Regular.ttf',
      'NotoSansEthiopic-Regular-dd012345.ttf',
      'NotoSansEthiopic-Regular-cc01234.ttf',
      'cc012345.ttf',
    ]) {
      expect(() => FontsLock.parse(lock(asset)), throwsFormatException);
    }
    // sha256 — 64 строчные шестнадцатеричные цифры.
    expect(
      () => FontsLock.parse(lock('A-Regular-cc.ttf', sha256: 'cc')),
      throwsFormatException,
    );
    expect(
      () => FontsLock.parse(
        lock('A-Regular-CC012345.ttf', sha256: sha.toUpperCase()),
      ),
      throwsFormatException,
    );
  });

  test('fonts lock of the repository is valid', () {
    final file = File(p.join('..', '..', 'fonts', 'fonts.lock.json'));
    final lock = FontsLock.parse(file.readAsStringSync());

    expect(lock.fonts, isNotEmpty);
    for (final font in lock.fonts.values) {
      expect(font.license, 'OFL-1.1', reason: font.script);
      expect(font.family, startsWith('Noto '), reason: font.script);
      expect(
        font.sourceUrl,
        startsWith('https://github.com/notofonts/'),
        reason: font.script,
      );
      expect(font.sourceUrl, contains('/releases/download/'));
      expect(font.file, endsWith('-Regular.ttf'), reason: font.script);
    }
  });
}
