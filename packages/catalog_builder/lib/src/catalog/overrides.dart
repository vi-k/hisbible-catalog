import 'dart:convert';

import 'package:hisbible_format/hisbible_format.dart';

/// Глава исходника — код книги в файле (`1MA`) и номер — или несколько подряд,
/// до `last`; у одной главы `last` — она сама.
typedef SourceChapters = ({String book, int chapter, int last});

/// Поправка текста USFM: кусок `from` становится `to`.
typedef SourceFix = ({String from, String to});

/// Ручные поправки каталога из `overrides.json`.
final class Overrides {
  /// Создаёт поправки; без аргументов — поправок нет.
  const Overrides({
    this.abbreviations = const {},
    this.exclude = const {},
    this.books = const {},
    this.schemes = const {},
    this.copyrights = const {},
    this.fixes = const {},
  });

  /// Читает `{"abbreviations": {"<id>": "<аббревиатура>"}, "exclude":
  /// ["<id>"], "books": {"<id>": {"<код в файле>": "<код книги>"}}, "schemes":
  /// {"<id>": {"<код книги>": "<схема>"}}, "copyrights": {"<id>": "<строка
  /// о правах>"}, "fixes": {"<id>": {"<код в файле> <глава>": [["<было>",
  /// "<стало>"]]}}}`; все ключи необязательны. Глав поправки бывает несколько
  /// подряд: `GEN 36-37`. Код книги — код SIL (`TOB`),
  /// схема — имя [VerseScheme] (`org`).
  ///
  /// Не JSON, другая форма, неизвестный код книги или схема, две книги
  /// с одним новым кодом, книга другого Завета, пустая строка о правах,
  /// поправка без куска «было» или без перемены — [FormatException].
  factory Overrides.parse(String json) {
    final root = jsonDecode(json);
    if (root is! Map<String, Object?>) {
      throw const FormatException('overrides.json is not an object');
    }
    final abbreviations = root['abbreviations'] ?? const <String, Object?>{};
    final exclude = root['exclude'] ?? const <Object?>[];
    final books = root['books'] ?? const <String, Object?>{};
    final schemes = root['schemes'] ?? const <String, Object?>{};
    final copyrights = root['copyrights'] ?? const <String, Object?>{};
    final fixes = root['fixes'] ?? const <String, Object?>{};
    if (abbreviations is! Map<String, Object?> ||
        abbreviations.values.any((value) => value is! String)) {
      throw const FormatException(
        'overrides.json: abbreviations is not a map of strings',
      );
    }
    if (exclude is! List<Object?> || exclude.any((id) => id is! String)) {
      throw const FormatException(
        'overrides.json: exclude is not a list of strings',
      );
    }

    if (books is! Map<String, Object?>) {
      throw const FormatException('overrides.json: books is not a map');
    }
    if (schemes is! Map<String, Object?>) {
      throw const FormatException('overrides.json: schemes is not a map');
    }
    if (fixes is! Map<String, Object?>) {
      throw const FormatException('overrides.json: fixes is not a map');
    }
    if (copyrights is! Map<String, Object?> ||
        copyrights.values.any(
          (value) => value is! String || value.trim().isEmpty,
        )) {
      throw const FormatException(
        'overrides.json: copyrights is not a map of non-empty strings',
      );
    }

    return Overrides(
      abbreviations: Map.unmodifiable(abbreviations.cast<String, String>()),
      exclude: Set.unmodifiable(exclude.cast<String>()),
      books: Map.unmodifiable({
        for (final MapEntry(key: id, value: codes) in books.entries)
          id: _bookCodes(id, codes),
      }),
      schemes: Map.unmodifiable({
        for (final MapEntry(key: id, value: books) in schemes.entries)
          id: _bookSchemes(id, books),
      }),
      copyrights: Map.unmodifiable(copyrights.cast<String, String>()),
      fixes: Map.unmodifiable({
        for (final MapEntry(key: id, value: chapters) in fixes.entries)
          id: _sourceFixes(id, chapters),
      }),
    );
  }

  static final _chapterKey = RegExp(
    r'^([A-Z0-9]{3}) ([1-9]\d*)(?:-([1-9]\d*))?$',
  );

  // Поправки исходника одного перевода: `{"<код> <глава>": [["<было>",
  // "<стало>"]]}`.
  static Map<SourceChapters, List<SourceFix>> _sourceFixes(
    String id,
    Object? chapters,
  ) {
    if (chapters is! Map<String, Object?>) {
      throw FormatException('overrides.json: fixes of $id is not a map');
    }
    final result = <SourceChapters, List<SourceFix>>{};
    for (final MapEntry(key: key, value: pairs) in chapters.entries) {
      final place = _chapterKey.firstMatch(key);
      final chapter = int.parse(place?[2] ?? '0');
      final last = int.parse(place?[3] ?? '0');
      if (place == null ||
          BookCatalog.bySilCode(place[1]!) == null ||
          place[3] != null && last <= chapter) {
        throw FormatException(
          'overrides.json: fixes of $id: not a chapter',
          key,
        );
      }
      if (pairs is! List<Object?> || pairs.isEmpty) {
        throw FormatException(
          'overrides.json: fixes of $id: not a list of pairs',
          key,
        );
      }
      result[(
        book: place[1]!,
        chapter: chapter,
        last: place[3] == null ? chapter : last,
      )] = List.unmodifiable([
        for (final pair in pairs)
          if (pair case [final String from, final String to]
              when from.isNotEmpty && from != to)
            (from: from, to: to)
          else
            throw FormatException(
              'overrides.json: fixes of $id: not a pair of strings',
              key,
            ),
      ]);
    }

    return Map.unmodifiable(result);
  }

  // Настоящие книги одного перевода: `{"<код в файле>": "<код книги>"}`.
  static Map<int, int> _bookCodes(String id, Object? codes) {
    if (codes is! Map<String, Object?>) {
      throw FormatException('overrides.json: books of $id is not a map');
    }
    final result = <int, int>{};
    for (final MapEntry(key: code, value: name) in codes.entries) {
      final from = BookCatalog.bySilCode(code);
      final to = name is String ? BookCatalog.bySilCode(name) : null;
      if (from == null || to == null) {
        throw FormatException(
          'overrides.json: books of $id: unknown book',
          '$code: $name',
        );
      }
      if (_ofNewTestament(from) != _ofNewTestament(to) ||
          result.containsValue(to.number)) {
        throw FormatException(
          'overrides.json: books of $id: another Testament or a second book '
              'with this code',
          '$code: $name',
        );
      }
      result[from.number] = to.number;
    }

    return Map.unmodifiable(result);
  }

  // Каноническая книга Нового Завета: неканонические справочник относит
  // к Новому Завету тоже.
  static bool _ofNewTestament(BookInfo book) =>
      !book.deuterocanonical && book.testament == Testament.newTestament;

  // Схемы книг одного перевода: `{"<код книги>": "<схема>"}`.
  static Map<int, VerseScheme> _bookSchemes(String id, Object? books) {
    if (books is! Map<String, Object?>) {
      throw FormatException('overrides.json: schemes of $id is not a map');
    }
    final result = <int, VerseScheme>{};
    for (final MapEntry(key: code, value: name) in books.entries) {
      final book = BookCatalog.bySilCode(code)?.number;
      final scheme = schemeOfValue(name);
      if (book == null || scheme == null) {
        throw FormatException(
          'overrides.json: schemes of $id: unknown book or scheme',
          '$code: $name',
        );
      }
      result[book] = scheme;
    }

    return Map.unmodifiable(result);
  }

  /// Своя аббревиатура модуля: id перевода → аббревиатура.
  final Map<String, String> abbreviations;

  /// Id переводов, которых в каталоге не будет.
  final Set<String> exclude;

  /// Книги, у которых в исходнике код другой книги: id перевода → номер
  /// книги по коду в файле → номер настоящей книги.
  final Map<String, Map<int, int>> books;

  /// Схема нумерации книг, заданная руками: id перевода → номер книги ([books]
  /// уже учтены) → схема. Она побеждает схему, которую сборка распознала
  /// по длинам глав.
  final Map<String, Map<int, VerseScheme>> schemes;

  /// Строка о правах вместо той, что даёт eBible.org: id перевода → строка.
  /// Лицензия от неё не зависит: её по-прежнему решают `copr.htm` и строка
  /// eBible.org.
  final Map<String, String> copyrights;

  /// Поправки текста USFM до разбора: id перевода → глава или главы подряд →
  /// замены по порядку. Ими стихам возвращают номера, которых исходник
  /// не пометил.
  final Map<String, Map<SourceChapters, List<SourceFix>>> fixes;
}
