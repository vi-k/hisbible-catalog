import 'dart:io';

import 'package:hisbible_format/src/books/book_catalog.dart';
import 'package:hisbible_format/src/module/bible_module.dart';
import 'package:hisbible_format/src/module/crossref_module.dart';
import 'package:hisbible_format/src/module/module_check.dart'
    show hasFootnoteRanges;
import 'package:hisbible_format/src/module/module_meta.dart';
import 'package:hisbible_format/src/module/schema.dart';
import 'package:hisbible_format/src/module_type.dart';
import 'package:hisbible_format/src/versification/book_schemes.dart';
import 'package:sqlite3/sqlite3.dart';

// Начало тега `<g t>`: в тексте `<` записан сущностью.
// Читатель регистра тега не различает.
final _glossTag = RegExp(r'<g\s', caseSensitive: false);

// Размер страницы файла подстрочника. Стих с переводами слов и номерами
// Стронга занимает около килобайта, а на странице SQLite в 4 КБ строка
// длиннее ~1000 байт таблицы `WITHOUT ROWID` уходит на свои страницы, почти
// пустые: греческий подстрочник был бы 85 МБ вместо 40.
const _glossPageSize = 16384;

/// Пишет файл модуля HisBible.
///
/// Книги, стихи, заголовки, вступления и сноски (Библия), толкования или ссылки
/// добавляются в одной транзакции; файл готов после [finish]. Запись другого
/// типа, чем у модуля, — [StateError]. Номера книг — номера справочника,
/// в файл идут их коды ([BookCatalog.codeOf]). Ошибка записи —
/// [SqliteException]; после неё зовут [abort].
final class ModuleWriter {
  ModuleWriter._(this._path, this._db, this._type);

  /// Создаёт файл [path] с подписью формата, таблицами типа и [meta].
  ///
  /// Существующий файл заменяется.
  // Статический метод, а не конструктор: создание пишет файл.
  // ignore: prefer_constructors_over_static_methods
  static ModuleWriter create(String path, ModuleMeta meta) {
    _delete(path);
    final db = sqlite3.open(path);
    try {
      db
        ..execute('PRAGMA application_id = $formatApplicationId')
        ..execute('PRAGMA user_version = $baseFormatVersion')
        ..execute('PRAGMA journal_mode = MEMORY')
        ..execute('BEGIN');
      for (final table in tablesOf(meta.type)) {
        db.execute(table.create);
      }
      final insert = db.prepare('INSERT INTO meta VALUES (?, ?)');
      try {
        for (final MapEntry(:key, :value) in meta.toValues().entries) {
          insert.execute([key, value]);
        }
      } finally {
        insert.close();
      }
    } on Object {
      db.close();
      _delete(path);
      rethrow;
    }

    return ModuleWriter._(path, db, meta.type);
  }

  final String _path;
  final Database _db;
  final ModuleType _type;
  final Map<String, PreparedStatement> _statements = {};
  // Следующее место куска в каждой главе.
  final Map<(String, int), int> _versePositions = {};
  // Следующий номер заголовка над каждым куском.
  final Map<(String, int, int, String), int> _headingPositions = {};
  // Следующий номер части вступления в каждой книге.
  final Map<String, int> _introPositions = {};
  bool _introsCreated = false;
  bool _verseLabelsCreated = false;
  bool _verseNumbersCreated = false;
  bool _footnoteRangesCreated = false;
  bool _chapterSchemesCreated = false;
  int _bookPosition = 0;
  bool _paragraphs = false;
  bool _glosses = false;
  bool _closed = false;

  /// Добавляет книгу [number]; порядок книг — порядок вызовов.
  ///
  /// [chapterSchemes] — главы, которые считают стихи не так, как книга:
  /// глава → схема; глава со схемой книги [scheme] строки не получает.
  /// Таблицу `chapter_schemes` файл получает при первой такой главе. Цвет
  /// книги в файл не пишется: столбец `color` остаётся пустым. Схема, которой
  /// в файлах нет ([VerseScheme.inFiles]), — [ArgumentError].
  void addBook({
    required int number,
    required String shortName,
    required String longName,
    String? title,
    required VerseScheme scheme,
    Map<int, VerseScheme> chapterSchemes = const {},
  }) {
    _checkType(ModuleType.bible);
    for (final used in [scheme, ...chapterSchemes.values]) {
      if (!used.inFiles) {
        throw ArgumentError.value(used.name, 'scheme', 'not a file scheme');
      }
    }
    _bookPosition++;
    final code = BookCatalog.codeOf(number);
    _statement('INSERT INTO books VALUES (?, ?, ?, ?, ?, ?, ?)').execute([
      _bookPosition,
      code,
      shortName,
      longName,
      title,
      scheme.name,
      null,
    ]);
    for (final MapEntry(key: chapter, value: own) in chapterSchemes.entries) {
      if (own == scheme) {
        continue;
      }
      if (!_chapterSchemesCreated) {
        _db.execute(chapterSchemesTable.create);
        _chapterSchemesCreated = true;
      }
      _statement(
        'INSERT INTO chapter_schemes (book, chapter, scheme) VALUES (?, ?, ?)',
      ).execute([code, chapter, own.name]);
    }
  }

  /// Добавляет кусок стиха в разметке формата: от [verse] с частью [part]
  /// до [verseEnd] с частью [partEnd].
  ///
  /// Пустая часть — стих целиком; без [verseEnd] кусок в одном стихе. Место
  /// куска в главе (`position`) — порядок вызовов в ней, с 0.
  void addVerse(
    int book,
    int chapter,
    int verse,
    String text, {
    int? verseEnd,
    String part = '',
    String partEnd = '',
  }) {
    _checkType(ModuleType.bible);
    if (!_paragraphs && text.contains('<p/>')) {
      _paragraphs = true;
    }
    _noteMarkup(text);
    final code = BookCatalog.codeOf(book);
    final key = (code, chapter);
    final position = _versePositions[key] ?? 0;
    _versePositions[key] = position + 1;
    _statement(
      'INSERT INTO verses (book, chapter, position, verse, part, verse_end, '
      'part_end, text) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
    ).execute([code, chapter, position, verse, part, verseEnd, partEnd, text]);
  }

  /// Добавляет заголовок над куском, который начинается стихом [verse]
  /// с частью [part]; порядок над одним куском — порядок вызовов.
  void addHeading(
    int book,
    int chapter,
    int verse,
    HeadingKind kind,
    int level,
    String text, {
    String part = '',
  }) {
    _checkType(ModuleType.bible);
    _noteMarkup(text);
    final code = BookCatalog.codeOf(book);
    final key = (code, chapter, verse, part);
    final position = _headingPositions[key] ?? 0;
    _headingPositions[key] = position + 1;
    _statement(
      'INSERT INTO headings (book, chapter, verse, part, position, kind, '
      'level, text) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
    ).execute([code, chapter, verse, part, position, kind.name, level, text]);
  }

  /// Добавляет часть вступления книги [book]; порядок внутри книги — порядок
  /// вызовов, с 0.
  ///
  /// Таблицу `intros` файл получает при первом вступлении.
  void addIntro(int book, IntroKind kind, String text) {
    _checkType(ModuleType.bible);
    _addIntroRow(BookCatalog.codeOf(book), kind, text);
  }

  /// Добавляет часть предисловия модуля — вводных страниц издания перед
  /// всеми книгами; порядок — порядок вызовов, с 0.
  ///
  /// Предисловие лежит в `intros` под книгой [prefaceBookCode]; таблицу
  /// файл получает при первой части, как у [addIntro]. Предисловие бывает
  /// у Библии и у толкований.
  void addPreface(IntroKind kind, String text) {
    if (_type != ModuleType.commentaries) {
      _checkType(ModuleType.bible);
    }
    _addIntroRow(prefaceBookCode, kind, text);
  }

  void _addIntroRow(String code, IntroKind kind, String text) {
    _noteMarkup(text);
    if (!_introsCreated) {
      _db.execute(introsTable.create);
      _introsCreated = true;
    }
    final position = _introPositions[code] ?? 0;
    _introPositions[code] = position + 1;
    _statement('INSERT INTO intros VALUES (?, ?, ?, ?)')
        .execute([code, position, kind.name, text]);
  }

  /// Даёт куску, который начинается стихом [verse] с частью [part] главы
  /// [chapter] книги [book], метку [label] вместо номера; пустая метка —
  /// у куска ни номера, ни метки.
  ///
  /// Таблицу `verse_labels` файл получает при первой метке.
  void addVerseLabel(
    int book,
    int chapter,
    int verse,
    String label, {
    String part = '',
  }) {
    _checkType(ModuleType.bible);
    if (!_verseLabelsCreated) {
      _db.execute(verseLabelsTable.create);
      _verseLabelsCreated = true;
    }
    _statement(
      'INSERT INTO verse_labels (book, chapter, verse, part, label) '
      'VALUES (?, ?, ?, ?, ?)',
    ).execute([BookCatalog.codeOf(book), chapter, verse, part, label]);
  }

  /// Даёт куску, который начинается стихом [verse] с частью [part] главы
  /// [chapter] книги [book], номер [number], как его печатает издание,
  /// когда его не построить из концов куска: текст показывает его вместо
  /// своего номера.
  ///
  /// Таблицу `verse_numbers` файл получает при первом номере.
  void addVerseNumber(
    int book,
    int chapter,
    int verse,
    String number, {
    String part = '',
  }) {
    _checkType(ModuleType.bible);
    if (!_verseNumbersCreated) {
      _db.execute(verseNumbersTable.create);
      _verseNumbersCreated = true;
    }
    _statement(
      'INSERT INTO verse_numbers (book, chapter, verse, part, number) '
      'VALUES (?, ?, ?, ?, ?)',
    ).execute([BookCatalog.codeOf(book), chapter, verse, part, number]);
  }

  /// Добавляет сноску [id] к стиху; на неё ссылается `<f id>` в тексте.
  ///
  /// [range] — отрывок, к которому дана сноска; негодный не пишется. Таблицу
  /// `footnote_ranges` файл получает при первом отрывке.
  void addFootnote(
    int id,
    int book,
    int chapter,
    int verse,
    FootnoteKind kind,
    String caller,
    String text, {
    FootnoteRange? range,
  }) {
    _checkType(ModuleType.bible);
    _noteMarkup(text);
    _statement('INSERT INTO footnotes VALUES (?, ?, ?, ?, ?, ?, ?)').execute(
      _footnoteRow(Footnote(id, book, chapter, verse, kind, caller, text)),
    );
    if (range == null || !range.isValid) {
      return;
    }
    if (!_footnoteRangesCreated) {
      _db.execute(footnoteRangesTable.create);
      _footnoteRangesCreated = true;
    }
    _statement(_insertFootnoteRange).execute(_rangeRow(id, range, text));
  }

  /// Добавляет сноску [id] предисловия модуля: книга [prefaceBookCode],
  /// глава и стих 0. Номер [id] не повторяет номера сносок книг.
  void addPrefaceFootnote(
    int id,
    FootnoteKind kind,
    String caller,
    String text,
  ) {
    _checkType(ModuleType.bible);
    _noteMarkup(text);
    _statement('INSERT INTO footnotes VALUES (?, ?, ?, ?, ?, ?, ?)')
        .execute([id, prefaceBookCode, 0, 0, kind.name, caller, text]);
  }

  /// Добавляет толкование [html] к месту книги [book] (только толкования).
  ///
  /// Место — от [chapter]:[verse] до [chapterEnd]:[verseEnd]; без конца это
  /// один стих, а [verseEnd] без [chapterEnd] — стихи одной главы. Номера
  /// толкований идут по порядку вызовов.
  void addComment(
    int book,
    int chapter,
    int verse,
    String html, {
    int? chapterEnd,
    int? verseEnd,
  }) {
    _checkType(ModuleType.commentaries);
    _statement(
      'INSERT INTO comments (book, chapter, verse, chapter_end, verse_end, '
      'text) VALUES (?, ?, ?, ?, ?, ?)',
    ).execute([
      BookCatalog.codeOf(book),
      chapter,
      verse,
      chapterEnd,
      verseEnd,
      html,
    ]);
  }

  /// Добавляет перекрёстную ссылку [ref] (только ссылки).
  void addCrossref(CrossRef ref) {
    _checkType(ModuleType.crossReferences);
    _statement('INSERT INTO crossrefs VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)')
        .execute([
          BookCatalog.codeOf(ref.book),
          ref.chapter,
          ref.verse,
          ref.verseEnd,
          BookCatalog.codeOf(ref.toBook),
          ref.toChapter,
          ref.toVerse,
          ref.toChapterEnd,
          ref.toVerseEnd,
          ref.votes,
        ]);
  }

  // Слово с переводом в [text] поднимает версию формата файла.
  void _noteMarkup(String text) {
    _glosses = _glosses || _glossTag.hasMatch(text);
  }

  /// Дописывает `paragraphs` в `meta`, строит индексы, сжимает и закрывает
  /// файл. Файл со словами с переводом (`<g t>`) получает версию формата
  /// [formatVersion], прочие остаются с [baseFormatVersion].
  void finish() {
    _checkOpen();
    try {
      if (_paragraphs) {
        _db.execute("INSERT INTO meta VALUES ('paragraphs', '1')");
      }
      if (_glosses) {
        _db.execute('PRAGMA user_version = $formatVersion');
      }
      for (final index in indexesOf(_type)) {
        _db.execute(index);
      }
      _closeStatements();
      _db.execute('COMMIT');
      if (_glosses) {
        // Новый размер страницы вступает в силу в VACUUM.
        _db.execute('PRAGMA page_size = $_glossPageSize');
      }
      _db.execute('VACUUM');
    } on Object {
      abort();
      rethrow;
    }
    _closed = true;
    _db.close();
  }

  /// Закрывает запись и удаляет файл; после [finish] ничего не делает.
  void abort() {
    if (_closed) {
      return;
    }
    _closed = true;
    _closeStatements();
    _db.close();
    _delete(_path);
  }

  PreparedStatement _statement(String sql) {
    _checkOpen();

    return _statements.putIfAbsent(sql, () => _db.prepare(sql));
  }

  void _closeStatements() {
    for (final statement in _statements.values) {
      statement.close();
    }
    _statements.clear();
  }

  void _checkOpen() {
    if (_closed) {
      throw StateError('ModuleWriter is closed');
    }
  }

  void _checkType(ModuleType expected) {
    if (_type != expected) {
      throw StateError(
        'Module of type ${_type.name} takes no ${expected.name}',
      );
    }
  }

  static void _delete(String path) {
    final file = File(path);
    if (file.existsSync()) {
      file.deleteSync();
    }
  }
}

/// Заменяет все сноски файла Библии [path] на [footnotes].
///
/// Нужна для копии модуля, ещё не поставленной на место: поставленный модуль
/// не меняется. Ошибка записи — [SqliteException], файл тогда прежний.
/// Сжатие файла после записи сносок — только уборка: если оно не удалось,
/// сноски уже записаны, а файл остаётся несжатым.
void replaceFootnotes(String path, List<Footnote> footnotes) {
  final db = sqlite3.open(path, mode: OpenMode.readWrite);
  try {
    db.execute('BEGIN');
    try {
      db.execute('DELETE FROM footnotes');
      final insert = db.prepare(
        'INSERT INTO footnotes VALUES (?, ?, ?, ?, ?, ?, ?)',
      );
      try {
        for (final footnote in footnotes) {
          insert.execute(_footnoteRow(footnote));
        }
      } finally {
        insert.close();
      }
      _replaceFootnoteRanges(db, footnotes);
      db.execute('COMMIT');
    } on Object {
      try {
        db.execute('ROLLBACK');
      } on SqliteException {
        // Сбой отката не должен скрыть исходную ошибку.
      }
      rethrow;
    }
    try {
      db.execute('VACUUM');
    } on SqliteException {
      // Сноски уже записаны; несжатый файл читается так же.
    }
  } finally {
    db.close();
  }
}

// Заменяет отрывки сносок открытой базы отрывками [footnotes].
void _replaceFootnoteRanges(Database db, List<Footnote> footnotes) {
  final rows = [
    for (final footnote in footnotes)
      if (footnote.range case final range? when range.isValid)
        _rangeRow(footnote.id, range, footnote.text),
  ];
  if (hasFootnoteRanges(db)) {
    db.execute('DELETE FROM footnote_ranges');
  } else {
    // Негодную таблицу читатель не берёт: её заменяет своя.
    db.execute('DROP TABLE IF EXISTS footnote_ranges');
    if (rows.isNotEmpty) {
      db.execute(footnoteRangesTable.create);
    }
  }
  if (rows.isEmpty) {
    return;
  }
  final insert = db.prepare(_insertFootnoteRange);
  try {
    rows.forEach(insert.execute);
  } finally {
    insert.close();
  }
}

const _insertFootnoteRange =
    'INSERT INTO footnote_ranges '
    '(id, chapter, verse, chapter_end, verse_end, text) '
    'VALUES (?, ?, ?, ?, ?, ?)';

// Строка таблицы footnote_ranges для сноски [id] с текстом [text].
List<Object?> _rangeRow(int id, FootnoteRange range, String text) => [
  id,
  range.chapter,
  range.verse,
  range.chapterEnd,
  range.verseEnd,
  text,
];

// Строка таблицы footnotes для [footnote].
List<Object?> _footnoteRow(Footnote footnote) => [
  footnote.id,
  BookCatalog.codeOf(footnote.book),
  footnote.chapter,
  footnote.verse,
  footnote.kind.name,
  footnote.caller,
  footnote.text,
];
