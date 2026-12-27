import 'dart:io';

import 'package:hisbible_format/src/books/book_catalog.dart';
import 'package:hisbible_format/src/module/module_meta.dart';
import 'package:hisbible_format/src/module/schema.dart';
import 'package:hisbible_format/src/module_type.dart';
import 'package:hisbible_format/src/problems.dart';
import 'package:sqlite3/sqlite3.dart';

// Код SQLITE_NOTADB: файл не база SQLite.
const int _notADatabase = 26;

/// Проверяет файл модуля HisBible; `null` — модуль в порядке.
///
/// Проверяются подпись и версия формата, обязательные ключи `meta`, таблицы
/// типа модуля и их столбцы по версии файла (у Библии ещё необязательных
/// `intros`, `verse_labels`, `verse_numbers` и `chapter_schemes`,
/// а у толкований `intros`, если они есть), а у Библии — хотя бы один стих
/// книги из `books`; у толкований и ссылок — хотя бы одна запись с известной
/// книгой.
/// В файле только таблицы и их индексы, иначе — [UnsupportedSchemaObject]
/// до любого запроса к `meta`. У Библии глава больше [maxChapterNumber],
/// стих больше [maxVerseNumber] или `verse_end` больше `verse` больше чем
/// на [maxVerseEndSpan] — [VerseOutOfRange]. В файле версии 1 `verse_end`,
/// который заходит на следующий стих главы, файл не портит: читатель считает
/// такой стих одним. В файле версии 2 куски проверяются строже — [BadPiece]:
/// часть не одна буква `[a-zа-я]`, `part_end` без `verse_end`, конец куска
/// не после его начала, `verse_end`, который заходит на следующий по номерам
/// кусок главы (куски сравниваются по паре (стих, часть), пустая часть
/// раньше любой буквы).
/// Исключений наружу не бросает: любой отказ — это [ModuleProblem].
ModuleProblem? checkModuleFile(String path) {
  final Database db;
  try {
    db = openModuleReadOnly(path);
  } on ModuleOpenException catch (e) {
    return e.problem;
  }
  try {
    final meta = readCheckedMeta(db);
    final version = moduleFormatVersion(db);
    for (final table in tablesOf(meta.type, version: version).skip(1)) {
      final columns = _columnsOf(db, table.name);
      if (columns.isEmpty) {
        return MissingTable(table.name);
      }
      for (final column in table.columns) {
        if (!columns.contains(column)) {
          return MissingColumn(table.name, column);
        }
      }
    }
    // Необязательные таблицы: старый читатель их пропускает, а этот
    // проверяет столбцы, только если таблица есть.
    for (final table in optionalTablesOf(meta.type, version)) {
      final columns = _columnsOf(db, table.name);
      if (columns.isEmpty) {
        continue;
      }
      for (final column in table.columns) {
        if (!columns.contains(column)) {
          return MissingColumn(table.name, column);
        }
      }
    }
    if (!_hasReadableContent(db, meta.type)) {
      return const EmptyModule();
    }

    if (meta.type != ModuleType.bible) {
      return null;
    }

    return _verseProblem(db) ?? (version >= 2 ? _pieceProblem(db) : null);
  } on ModuleOpenException catch (e) {
    return e.problem;
  } on SqliteException catch (e) {
    return problemOfSqlite(e);
  } finally {
    db.close();
  }
}

/// Открывает модуль типа [type] для чтения: файл проверен [checkModuleFile].
///
/// Негодный файл — [ModuleOpenException] с причиной, модуль другого типа —
/// с [UnsupportedType] (имя его типа). Базу закрывает вызвавший.
(Database, ModuleMeta) openTypedModule(String path, ModuleType type) {
  final problem = checkModuleFile(path);
  if (problem != null) {
    throw ModuleOpenException(problem);
  }
  final db = openModuleReadOnly(path);
  try {
    final meta = readCheckedMeta(db);
    if (meta.type != type) {
      throw ModuleOpenException(UnsupportedType(typeValue(meta.type)));
    }

    return (db, meta);
  } on SqliteException catch (e) {
    db.close();
    throw ModuleOpenException(problemOfSqlite(e));
  } on Object {
    db.close();
    rethrow;
  }
}

/// Читает `meta` модуля любого типа; негодный файл — [ModuleOpenException].
ModuleMeta readModuleMeta(String path) {
  final db = openModuleReadOnly(path);
  try {
    return readCheckedMeta(db);
  } on SqliteException catch (e) {
    throw ModuleOpenException(problemOfSqlite(e));
  } finally {
    db.close();
  }
}

/// Версия формата файла модуля [path]; негодный файл — [ModuleOpenException].
int readModuleFormat(String path) {
  final db = openModuleReadOnly(path);
  try {
    readCheckedMeta(db);

    return db.select('PRAGMA user_version').single.columnAt(0)! as int;
  } on SqliteException catch (e) {
    throw ModuleOpenException(problemOfSqlite(e));
  } finally {
    db.close();
  }
}

/// Открывает файл только на чтение; негодный файл — [ModuleOpenException].
///
/// Подпись формата здесь не проверяется: это делает [readCheckedMeta].
/// Файл чужой, поэтому SQLite не доверяет его схеме (`trusted_schema = OFF`:
/// представления и триггеры файла не зовут функций с побочными действиями)
/// и не пишет в него (`query_only = ON`).
Database openModuleReadOnly(String path) {
  if (!File(path).existsSync()) {
    throw ModuleOpenException(const Unreadable('file not found'));
  }
  final Database db;
  try {
    db = sqlite3.open(path, mode: OpenMode.readOnly);
  } on SqliteException catch (e) {
    throw ModuleOpenException(problemOfSqlite(e));
  }
  try {
    db
      ..execute('PRAGMA trusted_schema = OFF')
      ..execute('PRAGMA query_only = ON')
      // Заголовок файла проверяется на первом запросе, а не при открытии.
      ..select('SELECT 1 FROM sqlite_master LIMIT 1');
  } on SqliteException catch (e) {
    db.close();
    throw ModuleOpenException(problemOfSqlite(e));
  }

  return db;
}

/// Причина отказа по ошибке SQLite.
ModuleProblem problemOfSqlite(SqliteException e) =>
    e.resultCode == _notADatabase ? const NotSqlite() : Unreadable(e.message);

/// Проверяет подпись и версию формата, объекты схемы и читает `meta`
/// открытой базы.
///
/// Чужая база — [NotHisbibleModule], версия новее [formatVersion] —
/// [NewerFormat], что-то кроме таблиц и их индексов —
/// [UnsupportedSchemaObject], без таблицы `meta` — [MissingTable]; всё это
/// в [ModuleOpenException].
ModuleMeta readCheckedMeta(Database db) {
  final applicationId = db.select('PRAGMA application_id').single.columnAt(0);
  final version = db.select('PRAGMA user_version').single.columnAt(0);
  if (applicationId != formatApplicationId || version is! int || version < 1) {
    throw ModuleOpenException(const NotHisbibleModule());
  }
  if (version > formatVersion) {
    throw ModuleOpenException(NewerFormat(version));
  }
  if (_unsupportedObject(db) case final problem?) {
    throw ModuleOpenException(problem);
  }

  return ModuleMeta.fromValues(readMetaValues(db));
}

// Первый объект схемы, кроме таблиц и их индексов, или `null`. Чтение
// `sqlite_master` разбирает схему, но не выполняет ни представлений, ни
// триггеров.
UnsupportedSchemaObject? _unsupportedObject(Database db) {
  for (final row in db.select(
    'SELECT type, name, sql FROM sqlite_master ORDER BY rowid',
  )) {
    final type = '${row.columnAt(0)}';
    final sql = row.columnAt(2);
    final virtual =
        sql is String &&
        sql.trimLeft().toUpperCase().startsWith('CREATE VIRTUAL');
    if (virtual || (type != 'table' && type != 'index')) {
      return UnsupportedSchemaObject(
        virtual ? 'virtual table' : type,
        '${row.columnAt(1)}',
      );
    }
  }

  return null;
}

/// Версия формата открытой базы из `PRAGMA user_version`; файл проверен
/// [readCheckedMeta].
int moduleFormatVersion(Database db) =>
    db.select('PRAGMA user_version').single.columnAt(0) as int;

/// Пары `meta` открытой базы; без таблицы — [MissingTable] в исключении.
Map<String, String> readMetaValues(Database db) {
  if (!_columnsOf(db, metaTable.name).containsAll(metaTable.columns)) {
    throw ModuleOpenException(MissingTable(metaTable.name));
  }

  return {
    for (final row in db.select('SELECT key, value FROM meta'))
      if (row.columnAt(0) case final String key)
        if (row.columnAt(1) case final Object value) key: '$value',
  };
}

/// Номера книг из `books` по их кодам; код, которого справочник не знает,
/// и повтор номера пропускаются.
Map<String, int> readBookCodes(Database db) {
  final codes = <String, int>{};
  final seen = <int>{};
  for (final row in db.select('SELECT code FROM books ORDER BY position')) {
    final code = row.columnAt(0);
    final number = code is String ? BookCatalog.numberOfCode(code) : null;
    if (number != null && seen.add(number)) {
      codes[code as String] = number;
    }
  }

  return codes;
}

/// Есть ли в открытой базе таблица [table].
bool hasModuleTable(Database db, String table) =>
    _columnsOf(db, table).isNotEmpty;

/// Есть ли в [db] годная таблица `footnote_ranges`. Таблица, где номер сноски
/// — не целый первичный ключ, негодна: у одной сноски в ней бывает несколько
/// отрывков.
bool hasFootnoteRanges(Database db) => switch ([
  for (final row in db.select(
    'PRAGMA table_info("${footnoteRangesTable.name}")',
  ))
    if (row['pk'] != 0) (row['name'], row['type']),
]) {
  [(final String name, final String type)] =>
    name.toLowerCase() == 'id' && type.toUpperCase() == 'INTEGER',
  _ => false,
};

// Имена столбцов [table]; пусто, если таблицы нет.
Set<String> _columnsOf(Database db, String table) => {
  for (final row in db.select('PRAGMA table_info("$table")'))
    if (row['name'] case final String name) name.toLowerCase(),
};

// Есть ли в модуле что читать: стих, толкование или ссылка.
bool _hasReadableContent(Database db, ModuleType type) => switch (type) {
  ModuleType.bible => _hasReadableVerse(db),
  ModuleType.commentaries => _hasKnownBook(db, 'comments'),
  ModuleType.crossReferences => _hasKnownBook(db, 'crossrefs'),
};

// Есть ли в [table] запись с книгой, которую знает справочник, главой и
// стихом не меньше 1.
bool _hasKnownBook(Database db, String table) {
  for (final row in db.select(
    'SELECT DISTINCT book FROM $table WHERE chapter >= 1 AND verse >= 1',
  )) {
    final code = row.columnAt(0);
    if (code is String && BookCatalog.numberOfCode(code) != null) {
      return true;
    }
  }

  return false;
}

// Первый стих книги из `books` с номерами вне границ формата (глава больше
// [maxChapterNumber], стих больше [maxVerseNumber], `verse_end` больше
// `verse` больше чем на [maxVerseEndSpan]) как [VerseOutOfRange]; нет
// такого — `null`.
ModuleProblem? _verseProblem(Database db) {
  final codes = readBookCodes(db).keys.toList();
  if (codes.isEmpty) {
    return null;
  }
  final rows = db.select(
    'SELECT book, chapter, verse FROM verses WHERE book IN '
    '(${List.filled(codes.length, '?').join(', ')}) '
    'AND chapter >= 1 AND verse >= 1 '
    "AND typeof(chapter) = 'integer' AND typeof(verse) = 'integer' "
    'AND (chapter > ? OR verse > ? '
    "OR (typeof(verse_end) = 'integer' AND verse_end - verse > ?)) "
    'ORDER BY book, chapter, verse LIMIT 1',
    [...codes, maxChapterNumber, maxVerseNumber, maxVerseEndSpan],
  );
  if (rows.isEmpty) {
    return null;
  }
  final row = rows.single;

  return VerseOutOfRange(
    row.columnAt(0) as String,
    row.columnAt(1) as int,
    row.columnAt(2) as int,
  );
}

final _partLetter = RegExp(r'^[a-zа-я]?$');

// Первый негодный кусок Библии версии 2 как [BadPiece]; нет такого — `null`.
// Куски главы идут по номерам, (стих, часть); конец куска — (`verse_end`,
// `part_end`), без него — его начало — должен быть строго раньше начала
// следующего куска. Так `1–6` перед `6b` годно, `1–6b` перед `6b` — нет.
// Конец не целое число читатель пропускает, и проверка тоже.
ModuleProblem? _pieceProblem(Database db) {
  final codes = readBookCodes(db).keys.toList();
  if (codes.isEmpty) {
    return null;
  }
  final rows = db.select(
    'SELECT book, chapter, verse, part, verse_end, part_end FROM verses '
    'WHERE book IN (${List.filled(codes.length, '?').join(', ')}) '
    'AND chapter >= 1 AND verse >= 1 '
    "AND typeof(chapter) = 'integer' AND typeof(verse) = 'integer' "
    'AND chapter <= ? AND verse <= ? '
    'ORDER BY book, chapter, verse, part',
    [...codes, maxChapterNumber, maxVerseNumber],
  );
  String? book;
  int? chapter;
  // Конец предыдущего куска главы и его стих.
  (int, String)? previousEnd;
  var previousVerse = 0;
  for (final row in rows) {
    final rowBook = row.columnAt(0) as String;
    final rowChapter = row.columnAt(1) as int;
    final verse = row.columnAt(2) as int;
    final part = row.columnAt(3);
    final verseEnd = row.columnAt(4);
    final partEnd = row.columnAt(5);
    BadPiece bad() => BadPiece(rowBook, rowChapter, verse);
    if (part is! String ||
        partEnd is! String ||
        !_partLetter.hasMatch(part) ||
        !_partLetter.hasMatch(partEnd)) {
      return bad();
    }
    final end = verseEnd is int ? verseEnd : null;
    if (end == null && partEnd.isNotEmpty && verseEnd == null) {
      return bad();
    }
    // Читатель берёт конец, только если он больше стиха начала.
    if (end != null && end <= verse) {
      return bad();
    }
    if (rowBook != book || rowChapter != chapter) {
      book = rowBook;
      chapter = rowChapter;
    } else if (previousEnd case (final endVerse, final endPart)) {
      if (endVerse > verse ||
          (endVerse == verse && endPart.compareTo(part) >= 0)) {
        return BadPiece(rowBook, rowChapter, previousVerse);
      }
    }
    previousEnd = end == null ? (verse, part) : (end, partEnd);
    previousVerse = verse;
  }

  return null;
}

// Есть ли стих книги из `books` с главой и стихом не меньше 1.
bool _hasReadableVerse(Database db) {
  final codes = readBookCodes(db).keys.toList();
  if (codes.isEmpty) {
    return false;
  }

  return db
      .select(
        'SELECT 1 FROM verses WHERE book IN '
        '(${List.filled(codes.length, '?').join(', ')}) '
        'AND chapter >= 1 AND verse >= 1 LIMIT 1',
        codes,
      )
      .isNotEmpty;
}
