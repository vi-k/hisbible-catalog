import 'dart:math';

import 'package:hisbible_format/hisbible_format.dart';

/// Названия книг для разбора ссылок в тексте `\xt`: имя → номер книги
/// справочника.
///
/// Имена сравниваются без учёта регистра, без точки на конце и без
/// различия пробела и неразрывного пробела; имя с пробелами узнаётся
/// и без них (`1 Кор` и `1Кор`), а имя без пробела после цифры — и с ним
/// (`2Sam` и `2 Sam`).
final class RefBooks {
  /// Создаёт список из [names]: имя → номер книги. Имена из [fallback]
  /// (книги, которых нет в модуле) добавляются после всех [names] и
  /// уступают им: имя, которое уже есть, остаётся за своей книгой.
  RefBooks(
    Map<String, int> names, {
    Map<String, int> fallback = const {},
    this.localize,
  }) : _names = _normalized(names, fallback),
       _otherBooks = {...fallback.values} {
    _longestFirst = _names.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
  }

  /// Список имён книг модуля: короткое, полное и строки `\toc2`, `\toc3`.
  /// [others] — названия книг, которых в модуле нет (номер книги →
  /// названия): имена модуля главнее.
  RefBooks.of(
    Iterable<
      ({
        int number,
        String shortName,
        String longName,
        String? toc2,
        String? toc3,
      })
    >
    books, {
    Map<int, List<String>> others = const {},
    RefRange? Function(RefRange place)? localize,
  }) : this(
         _namesOf(books),
         localize: localize,
         fallback: {
           for (final MapEntry(:key, :value) in others.entries)
             for (final name in value) name: key,
         },
       );

  final Map<String, int> _names;

  // Книги из `fallback`: их нет в модуле.
  final Set<int> _otherBooks;

  /// Переводит место на книгу, которой нет в модуле, из нумерации языка
  /// таблицы в нумерацию Библии; `null` — места нет, оно остаётся текстом.
  /// Без него места на такие книги не проверяются и не переводятся.
  final RefRange? Function(RefRange place)? localize;

  /// Книга [book] — из названий `fallback`, а не из самого модуля.
  bool isOther(int book) => _otherBooks.contains(book);

  // Нормализованные имена от длинных к коротким: так самое длинное
  // совпадение начала находится первым.
  late final List<String> _longestFirst;

  /// Номер книги по имени [name] или `null`.
  int? book(String name) => _names[_normalize(name)];

  /// Книга, имя которой стоит в [text] с позиции [start]: самое длинное
  /// совпадение, после которого не идёт буква. `end` в ответе — позиция
  /// сразу за именем; необязательная точка за ним не входит.
  ({int book, int end})? matchAt(String text, int start) {
    for (final name in _longestFirst) {
      final end = start + name.length;
      if (end > text.length) {
        continue;
      }
      final candidate = text
          .substring(start, end)
          .replaceAll(_nonBreaking, ' ')
          .toLowerCase();
      if (candidate != name) {
        continue;
      }
      if (end < text.length && _letter.hasMatch(text[end])) {
        continue;
      }

      return (book: _names[name]!, end: end);
    }

    return null;
  }
}

/// Сколько `\xt` стало ссылками: счётчики к [resolveXtLinks].
final class XtStats {
  /// `\xt`, в которых есть хотя бы одна ссылка, в том числе по `link-href`.
  int linked = 0;

  /// `\xt` с местом из `link-href`.
  int byHref = 0;

  /// `\xt`, из текста которых не вышло ни одной ссылки.
  int unresolved = 0;
}

// Имя → номер книги по всем названиям [books].
Map<String, int> _namesOf(
  Iterable<
    ({
      int number,
      String shortName,
      String longName,
      String? toc2,
      String? toc3,
    })
  >
  books,
) {
  final names = <String, int>{};
  final plain = <String, int>{};
  for (final book in books) {
    for (final name in [book.shortName, book.longName, book.toc2, book.toc3]) {
      if (name != null && name.trim().isNotEmpty) {
        names.putIfAbsent(name, () => book.number);
        // «Exodus [Names]» узнаётся и как «Exodus».
        final bare = name
            .replaceAll(_bracketNote, ' ')
            .replaceAll(_spaces, ' ')
            .trim();
        if (bare.isNotEmpty && bare != name) {
          plain.putIfAbsent(bare, () => book.number);
        }
      }
    }
  }
  // Имена без пометок слабее всех настоящих названий модуля.
  for (final MapEntry(:key, :value) in plain.entries) {
    names.putIfAbsent(key, () => value);
  }

  return names;
}

// Пометка в квадратных скобках в названии книги: `Exodus [Names]`.
final _bracketNote = RegExp(r'\s*\[[^\]]*\]');

final _nonBreaking = RegExp(' ');
final _letter = RegExp(r'\p{L}', unicode: true);
final _spaces = RegExp(r'\s+');

String _normalize(String name) {
  var text = name.replaceAll(_spaces, ' ').trim().toLowerCase();
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1).trimRight();
  }

  return text;
}

final _romanPrefix = RegExp('^(?:i{1,3}|iv) ');
final _digitThenLetter = RegExp(r'^(\d)(\p{L}.*)$', unicode: true);

// Нормализует имена: к имени с пробелами добавляется вариант без них,
// к имени с цифрой вплотную к слову — вариант с пробелом. Сначала
// [names], потом [fallback]: совпавшее имя остаётся за первым.
Map<String, int> _normalized(
  Map<String, int> names,
  Map<String, int> fallback,
) {
  final out = <String, int>{};
  for (final source in [names, fallback]) {
    for (final MapEntry(:key, :value) in source.entries) {
      final name = _normalize(key);
      if (name.isEmpty) {
        continue;
      }
      out.putIfAbsent(name, () => value);
      // Без пробела не пишут римскую цифру: `I Sa` стало бы `Isa`.
      if (name.contains(' ') && !_romanPrefix.hasMatch(name)) {
        out.putIfAbsent(name.replaceAll(' ', ''), () => value);
      }
      if (_digitThenLetter.firstMatch(name) case final match?) {
        out.putIfAbsent('${match[1]} ${match[2]}', () => value);
      }
    }
  }

  return out;
}

/// Заменяет `CrossrefLink(null, …)` ссылками, разобранными из текста,
/// остальные узлы не трогает.
///
/// [book] и [chapter] — книга и глава сноски. Текст `\xt` делится по `;`;
/// кусок — `[Книга] Г:С[-С|-Г:С]`, после запятой в куске — `С[-С]` той же
/// главы или `Г:С`. Кусок без книги берёт книгу прошлого куска того же
/// `\xt`, а первый — [book]. Одинокий номер стиха без книги и главы
/// остаётся текстом, поэтому [chapter] пока не нужна. Не разобранное
/// остаётся текстом; в ссылку идёт всё место вместе с названием книги,
/// знаки между местами остаются снаружи.
///
/// [exists] проверяет место по схеме книги модуля: `false` — место
/// остаётся текстом; без него места не проверяются. Места из `link-href`
/// не проверяются. Счётчики пишутся в [stats].
///
/// [prose] — текст с прозой, как в описании главы `\cd`: место с названием
/// книги берётся и посреди прозы, в начале любого слова, а название с одной
/// главой («1 Sam 22») задаёт книгу для мест без названия дальше.
List<MarkupNode> resolveXtLinks(
  List<MarkupNode> nodes,
  RefBooks books, {
  required int book,
  required int chapter,
  bool Function(RefRange place)? exists,
  XtStats? stats,
  bool prose = false,
}) => [
  for (final node in nodes)
    ..._resolveNode(node, books, book, exists, stats, prose),
];

/// Места в источниках цитат стиха: [resolveXtLinks] только внутри
/// `StyledSpan(MarkupStyle.quoteSource)`; прочие узлы, в том числе `\xt`
/// без `link-href` в тексте стиха, остаются как есть.
List<MarkupNode> resolveQuoteSources(
  List<MarkupNode> nodes,
  RefBooks books, {
  required int book,
  required int chapter,
  bool Function(RefRange place)? exists,
  XtStats? stats,
}) => [
  for (final node in nodes)
    if (node case StyledSpan(style: MarkupStyle.quoteSource, :final children))
      StyledSpan(
        MarkupStyle.quoteSource,
        resolveXtLinks(
          children,
          books,
          book: book,
          chapter: chapter,
          exists: exists,
          stats: stats,
        ),
      )
    else if (node case StyledSpan(:final style, :final children))
      StyledSpan(
        style,
        resolveQuoteSources(
          children,
          books,
          book: book,
          chapter: chapter,
          exists: exists,
          stats: stats,
        ),
      )
    else
      node,
];

List<MarkupNode> _resolveNode(
  MarkupNode node,
  RefBooks books,
  int book,
  bool Function(RefRange place)? exists,
  XtStats? stats,
  bool prose,
) {
  List<MarkupNode> walk(List<MarkupNode> children) => [
    for (final child in children)
      ..._resolveNode(child, books, book, exists, stats, prose),
  ];

  switch (node) {
    case CrossrefLink(target: null, :final children):
      if (children.every((child) => child is TextRun)) {
        final text = children.map((child) => (child as TextRun).text).join();
        final (:nodes, :links) = _scan(text, books, book, exists, prose);
        if (links > 0) {
          stats?.linked++;

          return nodes;
        }
      }
      stats?.unresolved++;

      return children;
    case CrossrefLink(:final children):
      stats
        ?..linked += 1
        ..byHref += 1;

      return [CrossrefLink(node.target, walk(children))];
    case StyledSpan(:final style, :final children):
      return [StyledSpan(style, walk(children))];
    case TaggedWord(:final children, :final strong, :final morph):
      return [TaggedWord(walk(children), strong: strong, morph: morph)];
    case TextRun() ||
        FootnoteRef() ||
        LineBreak() ||
        ParagraphBreak() ||
        TableRow() ||
        TableCell():
      return [node];
  }
}

// Глава и стих: `3:16` или `3.16`, с буквой части стиха после номера;
// между началом и концом — дефис, неразрывный дефис или тире.
const _letterPart = r'(?:[a-zа-я](?![\p{L}\d]))?';
const _dash = r'\s*[-‐‑–—]\s*';
final _chapterVerse = RegExp(
  r'(\d{1,4})[:.](\d{1,4})(?!\d)'
  '$_letterPart'
  '(?:$_dash'
  r'(\d{1,4})(?!\d)(?:[:.](\d{1,4})(?!\d))?'
  '$_letterPart)?',
  unicode: true,
);
// Название, которого разбор не узнал, перед числом: слово с большой
// буквы или письма без регистра, с частями через апостроф или дефис
// и со словами за ним через пробел — «Daniel 9», «Pa je 65», «E'sotas 20».
// Перед словом может стоять вплотную номер книги в 1–3 цифры — «1Sa 8»,
// «2Klo 13». Строчное слово само по себе («cap. 3», «см. 3») не в счёт.
final _unknownName = RegExp(
  r'(?<![\p{L}\p{M}\d])\d{0,3}[\p{Lu}\p{Lt}\p{Lo}][\p{L}\p{M}]*'
  r"(?:['’ʼ-][\p{L}\p{M}]+)*"
  r"(?: [\p{L}\p{M}]+(?:['’ʼ-][\p{L}\p{M}]+)*)*"
  r'\.?\s*\d',
  unicode: true,
);
final _wordAfter = RegExp(r'\s+\p{Lu}', unicode: true);
final _verseOnly = RegExp(
  r'(\d{1,4})(?![\d:]|\.\d)'
  '$_letterPart'
  '(?:$_dash'
  r'(\d{1,4})(?![\d:]|\.\d)'
  '$_letterPart)?',
  unicode: true,
);

// Открывающие скобки перед местом: `(Мк 1:1–8; Лк 3:1–9)`.
const _opening = '([';

// Разобранное место: оно же, позиция за ним, книга и глава для
// следующего.
typedef _Place = ({RefRange range, int end, int book, int chapter});

({List<MarkupNode> nodes, int links}) _scan(
  String text,
  RefBooks books,
  int initialBook,
  bool Function(RefRange place)? exists,
  bool prose,
) {
  final nodes = <MarkupNode>[];
  var cursor = 0;
  var links = 0;
  var book = initialBook;
  var chapter = 0;
  // Только для прозы: какое-то название книги уже стояло в тексте, и до
  // какой позиции дошло название с одной главой («1 Sam 22»).
  var named = false;
  var unknownFrom = 0;

  // Между последним взятым местом и [at] стоит известное название книги
  // с числом, но места из него не вышло: прежняя книга месту не годится.
  bool afterFailedName(int at) =>
      _knownNameBeforeNumber(text, max(cursor, unknownFrom), at, books);

  // Разобрать место с позиции [at]: сначала с названием книги или с
  // главой и стихом в книге [book], потом, если [verseToo], одним стихом
  // главы [chapter].
  //
  // Между последней взятой ссылкой и [at] стоит непознанное название
  // книги — место без названия не берёт книгу сноски, нужно своё название.
  _Place? placeAt(int at, {required bool verseToo}) {
    if (!verseToo &&
        _unknownName.hasMatch(text.substring(max(cursor, unknownFrom), at))) {
      return _withBook(text, at, books, exists);
    }

    return _withBook(text, at, books, exists) ??
        (afterFailedName(at)
            ? null
            : _withoutBook(text, at, book, books, exists)) ??
        (verseToo
            ? _verseInChapter(text, at, book, chapter, books, exists)
            : null);
  }

  void take(_Place place, int start) {
    if (cursor < start) {
      nodes.add(TextRun(text.substring(cursor, start)));
    }
    nodes.add(
      CrossrefLink(place.range, [TextRun(text.substring(start, place.end))]),
    );
    cursor = place.end;
    links++;
    book = place.book;
    chapter = place.chapter;
    if (prose && books.matchAt(text, start) != null) {
      named = true;
    }
  }

  // После места — места через запятую; возвращает позицию за последним.
  int commas(int from) {
    var pos = from;
    while (true) {
      final comma = _skipSpaces(text, pos);
      if (comma >= text.length || text[comma] != ',') {
        return pos;
      }
      final next = _skipSpaces(text, comma + 1);
      final place = placeAt(next, verseToo: true);
      if (place == null) {
        return pos;
      }
      take(place, next);
      pos = place.end;
    }
  }

  // Проза: места в начале каждого слова от [from] до [to].
  void scanProse(int from, int to) {
    var p = from;
    while (p < to) {
      if (!_isWordStart(text, p)) {
        p++;
        continue;
      }
      var place = _withBook(text, p, books, exists);
      if (place == null &&
          named &&
          !afterFailedName(p) &&
          // Первая цифра места входит в проверку: перед ним может стоять
          // непознанное название («Jnh 1:1»).
          !_unknownName.hasMatch(
            text.substring(max(cursor, unknownFrom), min(p + 1, text.length)),
          )) {
        place = _withoutBook(text, p, book, books, exists);
      }
      if (place != null) {
        take(place, p);
        p = commas(place.end);
        continue;
      }
      if (_bookChapter(text, p, books) case final found?) {
        book = found.book;
        chapter = found.chapter;
        named = true;
        unknownFrom = found.end;
        p = found.end;
        continue;
      }
      p++;
    }
  }

  var pos = 0;
  while (pos < text.length) {
    var start = _skipSpaces(text, pos);
    while (start < text.length && _opening.contains(text[start])) {
      start = _skipSpaces(text, start + 1);
    }
    if (placeAt(start, verseToo: false) case final first?) {
      take(first, start);
      pos = commas(first.end);
    }
    final semicolon = text.indexOf(';', pos);
    if (prose) {
      scanProse(pos, semicolon < 0 ? text.length : semicolon);
    }
    // Остаток куска до `;` — текст.
    if (semicolon < 0) {
      break;
    }
    pos = semicolon + 1;
  }
  if (cursor < text.length) {
    nodes.add(TextRun(text.substring(cursor)));
  }

  return (nodes: nodes, links: links);
}

// Известное название книги, начатое в [from]..[to), с числом за ним
// (точка и пробелы между ними не мешают); число может начинаться в [to].
bool _knownNameBeforeNumber(String text, int from, int to, RefBooks books) {
  for (var i = from; i < to; i++) {
    if (i > 0 && i > from && _wordInner.hasMatch(text[i - 1])) {
      continue;
    }
    final found = books.matchAt(text, i);
    if (found == null) {
      continue;
    }
    var j = found.end;
    if (j < text.length && text[j] == '.') {
      j++;
    }
    j = _skipSpaces(text, j);
    if (j < text.length && _digit.hasMatch(text[j])) {
      return true;
    }
  }

  return false;
}

final _digit = RegExp(r'\d');

// Начало слова: перед ним нет буквы, знака-модификатора и цифры, а сам
// первый знак — заглавная буква, буква без регистра или цифра.
final _wordFirst = RegExp(r'[\p{Lu}\p{Lt}\p{Lo}\d]', unicode: true);
final _wordInner = RegExp(r'[\p{L}\p{M}\d]', unicode: true);

bool _isWordStart(String text, int at) {
  if (!_wordFirst.hasMatch(text[at])) {
    return false;
  }

  return at == 0 || !_wordInner.hasMatch(text[at - 1]);
}

// `Книга Г` без стиха: глава в 1–3 цифры, за ней не цифра, не `:`, не `.`
// с цифрой и не буква. Не место, но задаёт книгу и главу.
final _bareChapter = RegExp(r'(\d{1,3})(?![\d:\p{L}]|\.\d)', unicode: true);

({int book, int chapter, int end})? _bookChapter(
  String text,
  int at,
  RefBooks books,
) {
  final found = books.matchAt(text, at);
  if (found == null) {
    return null;
  }
  var i = found.end;
  if (i < text.length && text[i] == '.') {
    i++;
  }
  final match = _bareChapter.matchAsPrefix(text, _skipSpaces(text, i));
  if (match == null) {
    return null;
  }

  return (book: found.book, chapter: int.parse(match[1]!), end: match.end);
}

int _skipSpaces(String text, int from) {
  var i = from;
  while (i < text.length && _spaces.hasMatch(text[i])) {
    i++;
  }

  return i;
}

// `Книга Г:С…`: после названия — необязательная точка и пробелы.
_Place? _withBook(
  String text,
  int at,
  RefBooks books,
  bool Function(RefRange place)? exists,
) {
  final found = books.matchAt(text, at);
  if (found == null) {
    return null;
  }
  var i = found.end;
  if (i < text.length && text[i] == '.') {
    i++;
  }

  return _withoutBook(text, _skipSpaces(text, i), found.book, books, exists);
}

// `Г:С[-С|-Г:С]` в книге [book].
_Place? _withoutBook(
  String text,
  int at,
  int book,
  RefBooks books,
  bool Function(RefRange place)? exists,
) {
  final match = _chapterVerse.matchAsPrefix(text, at);
  if (match == null) {
    return null;
  }
  final chapter = int.parse(match[1]!);
  final verse = int.parse(match[2]!);
  final first = match[3] == null ? null : int.parse(match[3]!);
  final second = match[4] == null ? null : int.parse(match[4]!);
  // `-С` — стих той же главы, `-Г:С` — глава и стих.
  final (int endChapter, int? endVerse) = switch ((first, second)) {
    (final c?, final v?) => (c, v),
    (final v?, null) => (chapter, v),
    _ => (chapter, null),
  };

  return _place(
    book,
    (chapter, verse),
    (endChapter, endVerse),
    end: match.end,
    books: books,
    exists: exists,
  );
}

// `С[-С]` в главе [chapter] книги [book]; без прошлого места — `null`.
_Place? _verseInChapter(
  String text,
  int at,
  int book,
  int chapter,
  RefBooks books,
  bool Function(RefRange place)? exists,
) {
  if (chapter == 0) {
    return null;
  }
  final match = _verseOnly.matchAsPrefix(text, at);
  // Номер, за которым идёт слово с большой буквы, — начало названия книги
  // (`2 Kings`, `1 Кор`), а не стих; слово с маленькой (`и 20`, `см.`) стиху
  // не мешает.
  if (match == null || _wordAfter.matchAsPrefix(text, match.end) != null) {
    return null;
  }

  return _place(
    book,
    (chapter, int.parse(match[1]!)),
    (chapter, match[2] == null ? null : int.parse(match[2]!)),
    end: match.end,
    books: books,
    exists: exists,
  );
}

// Собирает место и проверяет границы и [exists]; `null` — не годится.
// Конец раньше начала или за границами формата — место не годится целиком.
_Place? _place(
  int book,
  (int, int) start,
  (int, int?) last, {
  required int end,
  required RefBooks books,
  required bool Function(RefRange place)? exists,
}) {
  bool inBounds(int chapter, int verse) =>
      chapter >= 1 &&
      chapter <= maxChapterNumber &&
      verse >= 1 &&
      verse <= maxVerseNumber;
  final (chapter, verse) = start;
  if (!inBounds(chapter, verse)) {
    return null;
  }
  final (endChapter, endVerse) = last;
  VerseRef? endRef;
  if (endVerse != null) {
    if (!inBounds(endChapter, endVerse) ||
        endChapter < chapter ||
        (endChapter == chapter && endVerse <= verse)) {
      return null;
    }
    endRef = VerseRef(book, endChapter, endVerse);
  }
  var range = RefRange(VerseRef(book, chapter, verse), endRef);
  if (books.isOther(book)) {
    // Книги нет в модуле: место по нумерации языка таблицы переводится
    // в нумерацию, в которой его поймёт приложение.
    final local = books.localize?.call(range);
    if (local == null) {
      return null;
    }
    range = local;
  } else if (exists != null && !exists(range)) {
    return null;
  }

  return (
    range: range,
    end: end,
    book: book,
    chapter: endRef?.chapter ?? chapter,
  );
}
