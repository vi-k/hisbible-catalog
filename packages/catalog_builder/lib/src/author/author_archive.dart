import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Больше стольких байтов распакованный архив автора не читается.
const authorUnpackedLimit = 200 * 1024 * 1024;

/// Место стиха в модуле автора: номер книги справочника, глава, стих.
typedef AuthorPlace = (int book, int chapter, int verse);

/// Книга в модуле автора.
typedef AuthorBookName = ({int number, String shortName, String longName});

/// Сноска модуля автора: знак вида `[1]` и текст.
typedef AuthorFootnote = ({String marker, String text});

/// Прочитанный архив модуля автора — как есть, без разбора разметки.
final class AuthorArchive {
  const AuthorArchive._({
    required this.sha256,
    required this.revised,
    required this.books,
    required this.verses,
    required this.headings,
    required this.footnotes,
    required this.chapterWord,
    required this.chapterWordPsalms,
  });

  /// Читает архив [zip]: ровно два файла — `*.SQLite3` с текстом
  /// и `*.commentaries.SQLite3` со сносками; у подстрочника ([interlinear])
  /// второго может не быть.
  ///
  /// Номера Стронга в модуле — [strongPrefix]: `G` или `H`. Другая приставка
  /// в самом модуле — [FormatException]; без приставки MyBible считает
  /// номера Ветхого Завета еврейскими, поэтому такой модуль годен для `H`.
  ///
  /// Лишний или повторённый файл, чужая контрольная сумма, нет таблицы,
  /// представление вместо таблицы, значение другого типа, повтор стиха, нет
  /// даты в `history_of_changes` — [FormatException]. Файлы распаковываются
  /// во временную папку и удаляются.
  factory AuthorArchive.read(
    List<int> zip, {
    String strongPrefix = 'G',
    bool interlinear = false,
  }) {
    final (:text, :footnotes) = _unpack(zip, interlinear: interlinear);
    final dir = Directory.systemTemp.createTempSync('catalog_author');
    try {
      final verses = File(p.join(dir.path, 'text'))..writeAsBytesSync(text);
      final notes = footnotes == null
          ? null
          : (File(p.join(dir.path, 'notes'))..writeAsBytesSync(footnotes));

      return _read(
        crypto.sha256.convert(zip).toString(),
        verses,
        notes,
        strongPrefix,
      );
    } on SqliteException catch (e) {
      throw FormatException('the archive does not read: ${e.message}');
    } finally {
      dir.deleteSync(recursive: true);
    }
  }

  /// SHA-256 архива.
  final String sha256;

  /// Последняя дата истории изменений модуля, `YYYY-MM-DD`.
  final String revised;

  /// Книги в порядке автора.
  final List<AuthorBookName> books;

  /// Стихи по порядку; пустой текст — стиха в переводе нет.
  final Map<AuthorPlace, String> verses;

  /// Заголовки над стихами, по порядку.
  final Map<AuthorPlace, List<String>> headings;

  /// Сноски стихов в порядке автора.
  final Map<AuthorPlace, List<AuthorFootnote>> footnotes;

  /// Слово «глава» на языке перевода; `null` — автор не указал.
  final String? chapterWord;

  /// Слово «псалом»; `null` — автор не указал.
  final String? chapterWordPsalms;
}

({List<int> text, List<int>? footnotes}) _unpack(
  List<int> zip, {
  required bool interlinear,
}) {
  final decoder = ZipDecoder();
  final Archive archive;
  try {
    archive = decoder.decodeBytes(zip);
  } on Exception catch (e) {
    throw FormatException('the archive does not unpack: $e');
  }
  final files = [
    for (final file in archive)
      if (file.isFile) file,
  ];
  // Имена — по оглавлению: из файлов с одним именем `Archive` держит только
  // первый.
  final names = [
    for (final header in decoder.directory.fileHeaders)
      if (!header.filename.endsWith('/')) header.filename,
  ]..sort();
  final footnotes = [
    for (final file in files)
      if (file.name.endsWith('.commentaries.SQLite3')) file,
  ];
  final text = [
    for (final file in files)
      if (file.name.endsWith('.SQLite3') && !footnotes.contains(file)) file,
  ];
  final whole = names.length == 2 && footnotes.length == 1 && text.length == 1;
  if (!whole && !(interlinear && names.length == 1 && text.length == 1)) {
    throw FormatException(
      'the archive must have a .SQLite3 and a .commentaries.SQLite3, '
      'it has: ${names.join(', ')}',
    );
  }
  final size = files.fold(0, (sum, file) => sum + file.size);
  if (size > authorUnpackedLimit) {
    throw FormatException('the archive unpacks to $size bytes');
  }

  return (
    text: _content(text.single),
    footnotes: whole ? _content(footnotes.single) : null,
  );
}

// Содержимое файла архива; контрольная сумма не сошлась — [FormatException].
// `ZipDecoder` её не сверяет и с `verify: true`: проверка там отключена.
List<int> _content(ArchiveFile file) {
  final List<int> content;
  try {
    content = file.content;
  } on Exception catch (e) {
    throw FormatException('${file.name} does not unpack: $e');
  }
  if (getCrc32(content) != file.crc32) {
    throw FormatException('${file.name} is damaged: its checksum differs');
  }

  return content;
}

AuthorArchive _read(
  String sha256,
  File text,
  File? notes,
  String strongPrefix,
) {
  final db = _open(text, const ['info', 'books', 'verses', 'stories']);
  try {
    final info = {
      for (final row in db.select('SELECT name, value FROM info'))
        _text(row, 'name'): _text(row, 'value'),
    };
    final prefix = info['strong_numbers_prefix'];
    if (prefix != strongPrefix && !(prefix == null && strongPrefix == 'H')) {
      throw FormatException(
        'strong_numbers_prefix is $prefix, not $strongPrefix',
      );
    }
    final verses = <AuthorPlace, String>{};
    for (final row in db.select(
      'SELECT book_number, chapter, verse, text FROM verses '
      'ORDER BY book_number, chapter, verse',
    )) {
      final place = _place(row, 'chapter', 'verse');
      if (verses.containsKey(place)) {
        throw FormatException('${authorPlaceName(place)} is there twice');
      }
      verses[place] = _text(row, 'text');
    }
    final headings = <AuthorPlace, List<String>>{};
    for (final row in db.select(
      'SELECT book_number, chapter, verse, title FROM stories '
      'ORDER BY book_number, chapter, verse, order_if_several',
    )) {
      (headings[_place(row, 'chapter', 'verse')] ??= []).add(
        _text(row, 'title'),
      );
    }

    return AuthorArchive._(
      sha256: sha256,
      revised: _revised(info['history_of_changes']),
      books: [
        for (final row in db.select(
          'SELECT book_number, short_name, long_name FROM books '
          'ORDER BY sorting_order, book_number',
        ))
          (
            number: _book(row),
            shortName: _text(row, 'short_name').trim(),
            longName: _text(row, 'long_name').trim(),
          ),
      ],
      verses: verses,
      headings: headings,
      footnotes: notes == null ? const {} : _readFootnotes(notes),
      chapterWord: info['chapter_string'],
      chapterWordPsalms: info['chapter_string_ps'],
    );
  } finally {
    db.close();
  }
}

Map<AuthorPlace, List<AuthorFootnote>> _readFootnotes(File file) {
  final db = _open(file, const ['commentaries']);
  try {
    final footnotes = <AuthorPlace, List<AuthorFootnote>>{};
    // Порядок сносок стиха — порядок строк: знак `[1]` в стихе с частями
    // повторяется.
    for (final row in db.select(
      'SELECT book_number, chapter_number_from, verse_number_from, '
      'chapter_number_to, verse_number_to, marker, text FROM commentaries '
      'ORDER BY rowid',
    )) {
      final place = _place(row, 'chapter_number_from', 'verse_number_from');
      if (row['chapter_number_to'] != null || row['verse_number_to'] != null) {
        throw FormatException(
          '${authorPlaceName(place)}: a footnote to several verses',
        );
      }
      (footnotes[place] ??= []).add((
        marker: _text(row, 'marker'),
        text: _text(row, 'text'),
      ));
    }

    return footnotes;
  } finally {
    db.close();
  }
}

// Открывает базу [file] только для чтения; каждая из [tables] в ней —
// таблица, а не представление со своим запросом.
Database _open(File file, List<String> tables) {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    db.execute('PRAGMA trusted_schema = OFF');
    for (final table in tables) {
      final rows = db.select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ? "
        "AND sql NOT LIKE 'CREATE VIRTUAL%'",
        [table],
      );
      if (rows.isEmpty) {
        throw FormatException('no table $table');
      }
    }
  } on Object {
    db.close();
    rethrow;
  }

  return db;
}

String _text(Row row, String column) => switch (row[column]) {
  final String text => text,
  final other => throw FormatException('$column is not text: $other'),
};

int _number(Row row, String column) => switch (row[column]) {
  final int number => number,
  final other => throw FormatException('$column is not a number: $other'),
};

int _book(Row row) => BookCatalog.normalize(_number(row, 'book_number'));

AuthorPlace _place(Row row, String chapter, String verse) =>
    (_book(row), _number(row, chapter), _number(row, verse));

/// Место [place] для сообщений: `GEN 1:2`.
String authorPlaceName(AuthorPlace place) =>
    '${BookCatalog.codeOf(place.$1)} ${place.$2}:${place.$3}';

final _historyDate = RegExp(r'^\s*(\d{4}-\d{2}-\d{2})', multiLine: true);

// Последняя дата истории изменений [history]: строки начинаются с даты.
String _revised(String? history) {
  final dates = [
    for (final match in _historyDate.allMatches(history ?? ''))
      if (moduleVersionDate(match[1]!) != null) match[1]!,
  ]..sort();
  if (dates.isEmpty) {
    throw const FormatException('no dates in history_of_changes');
  }

  return dates.last;
}
