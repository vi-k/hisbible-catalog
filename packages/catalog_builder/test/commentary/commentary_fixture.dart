import 'dart:convert';

import 'package:archive/archive.dart';

const _about = <String, Object?>{
  'format': 1,
  'id': 'lopukhin',
  'abbreviation': 'Лоп',
  'name': 'Толковая Библия Лопухина',
  'description': 'Толкование.',
  'language': 'ru',
  'languageName': 'русский',
  'languageNameEnglish': 'Russian',
  'script': 'Cyrl',
  'license': 'unknown',
  'copyright': 'А. П. Лопухин и его преемники.',
  'numbering': 'rso',
  'version': '2026-12-23',
};

/// Архив толкования с книгами [books]: код → статьи. [about] меняет поля
/// `commentary.json`, [extra] — лишние файлы.
List<int> commentaryZip(
  Map<String, List<Map<String, Object?>>> books, {
  Map<String, Object?> about = const {},
  Map<String, String> extra = const {},
}) {
  final archive = Archive();
  void add(String name, String text) =>
      archive.addFile(ArchiveFile.bytes(name, utf8.encode(text)));
  add(
    'commentary.json',
    jsonEncode({
      ..._about,
      'books': {for (final e in books.entries) e.key: e.value.length},
      ...about,
    }),
  );
  for (final MapEntry(:key, :value) in books.entries) {
    add('$key.jsonl', value.map(jsonEncode).join('\n'));
  }
  extra.forEach(add);

  return ZipEncoder().encodeBytes(archive);
}
