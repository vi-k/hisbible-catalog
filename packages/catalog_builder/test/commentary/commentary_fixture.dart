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

/// Архив [zip], в котором файл [name] лежит дважды: вторым — с текстом
/// [text], той же длины имени и со своей контрольной суммой.
List<int> withRepeatedFile(List<int> zip, String name, String text) {
  // Второй файл пишется под именем той же длины, а потом получает [name]
  // в самих байтах: сам `Archive` двух одинаковых имён не держит.
  final other = '~${name.substring(1)}';
  final archive = ZipDecoder().decodeBytes(zip)
    ..addFile(ArchiveFile.bytes(other, utf8.encode(text)));
  final bytes = ZipEncoder().encodeBytes(archive);
  final mark = ascii.encode(other);
  for (var i = 0; i + mark.length <= bytes.length; i++) {
    if (Iterable<int>.generate(mark.length)
        .every((k) => bytes[i + k] == mark[k])) {
      bytes[i] = name.codeUnitAt(0);
    }
  }

  return bytes;
}

/// Архив [zip], у файла [name] которого чужая контрольная сумма: в оглавлении
/// или, при [local], в заголовке самого файла.
List<int> withWrongChecksum(List<int> zip, String name, {bool local = false}) {
  // Запись оглавления: подпись PK\1\2, сумма — с 16-го байта, имя — с 46-го;
  // заголовок файла — PK\3\4, с 14-го и с 30-го.
  final (a, b, sum, start) = local ? (3, 4, 14, 30) : (1, 2, 16, 46);
  final bytes = [...zip];
  final mark = ascii.encode(name);
  for (var i = 0; i + start + mark.length <= bytes.length; i++) {
    if (bytes[i] == 0x50 &&
        bytes[i + 1] == 0x4b &&
        bytes[i + 2] == a &&
        bytes[i + 3] == b &&
        Iterable<int>.generate(mark.length)
            .every((k) => bytes[i + start + k] == mark[k])) {
      bytes[i + sum] ^= 0xff;
    }
  }

  return bytes;
}
