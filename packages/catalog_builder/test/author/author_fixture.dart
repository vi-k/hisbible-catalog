import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:catalog_builder/catalog_builder.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Id модуля автора в тестах.
const authorId = 'author-lxx';

/// Адрес архива автора в тестах.
const authorArchive = 'https://example.org/author/LXX.zip';

/// Стих модуля автора: книга, глава, стих, текст.
typedef AuthorVerse = (int, int, int, String);

/// Сноска модуля автора: книга, глава, стих, знак, текст.
typedef AuthorNote = (int, int, int, String, String);

/// Заголовок модуля автора: книга, глава, стих, текст.
typedef AuthorStory = (int, int, int, String);

/// Стихи по умолчанию: Бытие 1 и 2, Даниил по LXX (книга вне справочника).
const defaultVerses = <AuthorVerse>[
  (10, 1, 1, 'Сперва<S>746</S> зажгли<S>4160</S> све́т<f>[1]</f><S>5457</S>.'),
  (
    10,
    1,
    2,
    'Дом<S>3624</S> стоит<S>2476</S>. <h>О саде</h>(2a) Сад<S>2779</S> '
        'цветёт<f>[1]</f>, '
        '(2c) а река<S>4215</S> течёт<S>4482</S>.',
  ),
  (10, 1, 3, ''),
  (10, 2, 1, 'Это —<S>1510</S> конец<S>5056</S>,<S>5055</S> глава вторая.'),
  (341, 1, 1, 'Царь<S>935</S> пришёл<S>2064</S>.'),
];

/// Сноски по умолчанию.
const defaultNotes = <AuthorNote>[
  (10, 1, 1, '[1]', '«свет» — или: «огонь»'),
  (10, 1, 2, '[1]', '«цветёт» — или: «растёт»'),
];

/// Заголовки по умолчанию.
const defaultStories = <AuthorStory>[(10, 1, 1, 'Начало'), (341, 1, 1, 'Царь')];

/// Книги по умолчанию: номер, короткое и полное название, порядок.
const defaultBooks = <(int, String, String, int)>[
  (341, 'ДанLXX', 'Даниила (по LXX)', 341),
  (10, 'Быт', 'Бытие', 10),
];

/// Сведения по умолчанию.
const defaultInfo = <String, String>{
  'strong_numbers_prefix': 'G',
  'chapter_string': 'Глава',
  'chapter_string_ps': 'Псалом',
  'history_of_changes':
      '2026-12-20 — Обновлено.\n2026-12-23 — Обновлено.\n2026-12-01 — Начало.',
};

/// Архив модуля автора; [textSql] и [notesSql] — ещё команды к его базам,
/// [extra] — ещё файлы архива.
List<int> authorZip({
  List<AuthorVerse> verses = defaultVerses,
  List<AuthorNote> notes = defaultNotes,
  List<AuthorStory> stories = defaultStories,
  List<(int, String, String, int)> books = defaultBooks,
  Map<String, String> info = defaultInfo,
  List<String> textSql = const [],
  List<String> notesSql = const [],
  Map<String, List<int>> extra = const {},
  Set<String> without = const {},
}) {
  final dir = Directory.systemTemp.createTempSync('author_fixture');
  try {
    final text = File(p.join(dir.path, 'LXX.SQLite3'));
    final comments = File(p.join(dir.path, 'LXX.commentaries.SQLite3'));
    final db = sqlite3.open(text.path);
    try {
      db.execute('''
CREATE TABLE info (name TEXT, value TEXT);
CREATE TABLE books (book_number NUMERIC, book_color TEXT, short_name TEXT, long_name TEXT, sorting_order NUMERIC);
CREATE TABLE verses (book_number NUMERIC, chapter NUMERIC, verse NUMERIC, text TEXT);
CREATE TABLE stories (book_number NUMERIC, chapter NUMERIC, verse NUMERIC, order_if_several NUMERIC, title TEXT);
''');
      for (final MapEntry(:key, :value) in info.entries) {
        db.execute('INSERT INTO info VALUES (?, ?)', [key, value]);
      }
      for (final (number, short, long, order) in books) {
        db.execute("INSERT INTO books VALUES (?, '#fff', ?, ?, ?)", [
          number,
          short,
          long,
          order,
        ]);
      }
      for (final (book, chapter, verse, value) in verses) {
        db.execute('INSERT INTO verses VALUES (?, ?, ?, ?)', [
          book,
          chapter,
          verse,
          value,
        ]);
      }
      for (final (book, chapter, verse, title) in stories) {
        db.execute('INSERT INTO stories VALUES (?, ?, ?, 0, ?)', [
          book,
          chapter,
          verse,
          title,
        ]);
      }
      textSql.forEach(db.execute);
    } finally {
      db.close();
    }
    final second = sqlite3.open(comments.path);
    try {
      second.execute('''
CREATE TABLE commentaries (book_number NUMERIC, chapter_number_from NUMERIC, verse_number_from NUMERIC, chapter_number_to NUMERIC, verse_number_to NUMERIC, is_preceding NUMERIC, marker TEXT, text TEXT);
''');
      for (final (book, chapter, verse, marker, value) in notes) {
        second.execute(
          'INSERT INTO commentaries VALUES (?, ?, ?, NULL, NULL, 0, ?, ?)',
          [book, chapter, verse, marker, value],
        );
      }
      notesSql.forEach(second.execute);
    } finally {
      second.close();
    }
    final archive = Archive();
    for (final file in [text, comments]) {
      final name = p.basename(file.path);
      if (!without.contains(name)) {
        archive.add(ArchiveFile.bytes(name, file.readAsBytesSync()));
      }
    }
    for (final MapEntry(:key, :value) in extra.entries) {
      archive.add(ArchiveFile.bytes(key, value));
    }

    // Время файлов — одно и то же: иначе два одинаковых архива, созданных
    // в разные две секунды, получили бы разные отпечатки.
    return ZipEncoder().encodeBytes(archive, modified: DateTime(2026, 12, 23));
  } finally {
    dir.deleteSync(recursive: true);
  }
}

/// Поля файла настроек по умолчанию.
Map<String, Object?> authorJson() => {
  'id': authorId,
  'abbreviation': 'Автор LXX',
  'name': 'Перевод с греческого',
  'citation': 'пер. А. А. Автора',
  'description': 'Описание перевода',
  'language': 'ru',
  'languageName': 'Русский',
  'languageNameEnglish': 'Russian',
  'script': 'Cyrl',
  'direction': 'ltr',
  'license': 'CC-BY-NC-4.0',
  'copyright': '(c) Автор',
  'sourceUrl': 'https://example.org/author/',
  'archiveUrl': authorArchive,
  'counts': <String, Object?>{
    'headings': 3,
    'parts': 2,
    'footnotes': 2,
    'strong': 11,
  },
  'books': <String, Object?>{
    'GEN': <String, Object?>{'scheme': 'rsc', 'letters': 62},
    'H341': <String, Object?>{'scheme': 'eng', 'letters': 10},
  },
};

/// Стихи подстрочника: Бытие и Матфей, слово эфиопским письмом.
const interlinearVerses = <AuthorVerse>[
  (
    10,
    1,
    1,
    'ὁ<S>3588</S> οἶκος<S>3624</S> <n>дом</n> μέγας<S>3173</S>, <n>велик</n> ',
  ),
  (10, 1, 2, 'κῆπος<S>2779</S> <n>сад</n> (2a) ሰላም <n>мир</n>'),
  (10, 1, 3, ''),
  (470, 1, 1, 'ποταμὸς<S>4215</S> <n>река</n> ὧδε<S>5602</S>'),
];

/// Архив подстрочника из одного файла, без сносок.
List<int> interlinearZip({
  List<AuthorVerse> verses = interlinearVerses,
  Map<String, String> info = defaultInfo,
}) => authorZip(
  verses: verses,
  notes: const [],
  stories: const [(10, 1, 1, 'Начало')],
  books: const [(10, 'Быт', 'Бытие', 10), (470, 'Мф', 'Матфей', 470)],
  info: info,
  without: const {'LXX.commentaries.SQLite3'},
);

/// Настройки подстрочника [interlinearZip].
Map<String, Object?> interlinearJson() => {
  ...authorJson(),
  'script': 'Grek',
  'extraScripts': <Object?>['Ethi'],
  'interlinear': true,
  'strongBooks': 'nt',
  'counts': <String, Object?>{
    'headings': 1,
    'parts': 1,
    'footnotes': 0,
    'strong': 2,
    'glosses': 5,
  },
  'books': <String, Object?>{
    'GEN': <String, Object?>{'scheme': 'rsc', 'letters': 19},
    'MAT': <String, Object?>{'scheme': 'org', 'letters': 10},
  },
};

/// Пишет настройки [json] в `authors/<name>.json` папки [root].
File writeAuthor(
  Directory root,
  Map<String, Object?> json, {
  String name = authorId,
}) => File(p.join(root.path, authorsDir, '$name.json'))
  ..createSync(recursive: true)
  ..writeAsStringSync(jsonEncode(json));

/// Склеивает архивы [zips] в один, где их файлы идут подряд, а одинаковые
/// имена повторяются: `ZipEncoder` такого не пишет.
List<int> joinZips(List<List<int>> zips) {
  final data = BytesBuilder();
  final directory = BytesBuilder();
  var entries = 0;
  for (final zip in zips) {
    final view = ByteData.sublistView(Uint8List.fromList(zip));
    // Конец оглавления без комментария — последние 22 байта.
    final end = zip.length - 22;
    final size = view.getUint32(end + 12, Endian.little);
    final start = view.getUint32(end + 16, Endian.little);
    var at = start;
    while (at < start + size) {
      final length =
          46 +
          view.getUint16(at + 28, Endian.little) +
          view.getUint16(at + 30, Endian.little) +
          view.getUint16(at + 32, Endian.little);
      view.setUint32(
        at + 42,
        view.getUint32(at + 42, Endian.little) + data.length,
        Endian.little,
      );
      entries++;
      at += length;
    }
    directory.add(Uint8List.sublistView(view, start, start + size));
    data.add(zip.sublist(0, start));
  }
  final end = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(8, entries, Endian.little)
    ..setUint16(10, entries, Endian.little)
    ..setUint32(12, directory.length, Endian.little)
    ..setUint32(16, data.length, Endian.little);

  return [
    ...data.takeBytes(),
    ...directory.takeBytes(),
    ...Uint8List.sublistView(end),
  ];
}

/// Портит архив [zip]: в оглавлении и в заголовке первого файла стоит чужая
/// контрольная сумма, а сам файл читается.
List<int> withWrongChecksum(List<int> zip) {
  final bytes = Uint8List.fromList(zip);
  final view = ByteData.sublistView(bytes);
  final directory = view.getUint32(bytes.length - 6, Endian.little);
  bytes[14] ^= 0xff;
  bytes[directory + 16] ^= 0xff;

  return bytes;
}
