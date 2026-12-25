import 'dart:io';

import 'package:catalog_builder/src/author/author_archive.dart';
import 'package:catalog_builder/src/author/author_source.dart';
import 'package:catalog_builder/src/author/author_text.dart';
import 'package:catalog_builder/src/author/place_check.dart';
import 'package:catalog_builder/src/build/module_build.dart';
import 'package:catalog_builder/src/text_helpers.dart';
import 'package:hisbible_format/hisbible_format.dart';

/// Меньше такой доли букв книги, в процентах от `letters` настроек, — книга
/// потеряла текст.
const authorBookLettersPercent = 90;

/// Меньше такой доли букв всего перевода — перевод потерял текст.
const authorLettersPercent = 98;

/// Меньше такой доли заголовков, частей стихов, сносок или номеров Стронга,
/// в процентах от `counts` настроек, — перевод потерял разметку.
const authorCountsPercent = 95;

// Сколько причин отказа называет сборка.
const _shownReasons = 20;

/// Итог сборки модуля автора.
final class AuthorOutcome {
  /// Создаёт итог собранного модуля.
  const AuthorOutcome({
    required this.meta,
    required this.books,
    required this.verses,
    required this.parts,
    required this.headings,
    required this.footnotes,
    required this.strong,
    required this.glosses,
    required this.letters,
  });

  /// Описание модуля, записанное в файл.
  final ModuleMeta meta;

  /// Число книг Ветхого, Нового Завета и неканонических.
  final ({int ot, int nt, int dc}) books;

  /// Число стихов с текстом.
  final int verses;

  /// Число частей стихов (`24a`).
  final int parts;

  /// Число заголовков.
  final int headings;

  /// Число сносок.
  final int footnotes;

  /// Число номеров Стронга.
  final int strong;

  /// Число переводов слов; не ноль только у подстрочника.
  final int glosses;

  /// Сколько букв в каждой книге: код книги → число, в порядке модуля.
  final Map<String, int> letters;

  /// Строка итога.
  String get summary =>
      'verses $verses, parts $parts, headings $headings, '
      'footnotes $footnotes, strong numbers $strong, '
      '${glosses == 0 ? '' : 'glosses $glosses, '}'
      'books ${books.ot}/${books.nt}/${books.dc}';
}

/// Собирает модуль Библии [outPath] из архива автора [archive]
/// по настройкам [source].
///
/// Модуль пишется в `<outPath>.part`, читается обратно и сверяется
/// с архивом: текст каждого куска, его переводы, номера Стронга и сноски — и
/// у тех ли слов они стоят, — заголовки, книги, схемы, письменности, номер
/// формата, число букв; каждое место
/// открывается само собой ([reopenedPlace]). Не годен — [FormatException],
/// по причине на строку; файла [outPath] и `.part` после неудачи нет.
AuthorOutcome buildAuthor(
  AuthorSource source,
  AuthorArchive archive,
  String outPath, {
  required String version,
  required DateTime now,
}) {
  final reasons = _Reasons();
  _checkContents(source, archive, reasons);
  reasons.throwIfAny();

  final meta = ModuleMeta(
    type: ModuleType.bible,
    abbreviation: source.abbreviation,
    name: source.name,
    language: source.language,
    direction: source.direction,
    citation: source.citation,
    script: source.script,
    extraScripts: source.extraScripts,
    license: source.license,
    copyright: source.copyright,
    description: source.description,
    source: 'author:${source.id}',
    sourceUrl: source.sourceUrl,
    version: version,
    created: isoDate(now),
    catalog: 'hisbible',
    catalogId: source.id,
    chapterWord: archive.chapterWord,
    chapterWordPsalms: archive.chapterWordPsalms,
    generator: currentGenerator,
  );
  final part = File('$outPath.part');
  var done = false;
  try {
    part.parent.createSync(recursive: true);
    _write(source, archive, part.path, meta, reasons);
    reasons.throwIfAny();
    final outcome = checkAuthorModule(source, archive, part.path);
    part.renameSync(outPath);
    done = true;

    return outcome;
  } finally {
    if (!done && part.existsSync()) {
      part.deleteSync();
    }
  }
}

// Причины отказа; больше [_shownReasons] не хранит, но считает.
final class _Reasons {
  final _list = <String>[];
  int _count = 0;

  void add(String reason) {
    if (++_count <= _shownReasons) {
      _list.add(reason);
    }
  }

  void throwIfAny() {
    if (_count == 0) {
      return;
    }
    final more = _count - _list.length;
    throw FormatException(
      [..._list, if (more > 0) 'and $more more'].join('\n'),
    );
  }
}

// Книги архива — ровно книги настроек, а сноски и заголовки стоят у стихов
// с текстом.
void _checkContents(
  AuthorSource source,
  AuthorArchive archive,
  _Reasons reasons,
) {
  final listed = <int>{};
  for (final (:number, :shortName, :longName) in archive.books) {
    final code = BookCatalog.codeOf(number);
    if (!listed.add(number)) {
      reasons.add('$code: the book is there twice');
    }
    if (!source.books.containsKey(number)) {
      reasons.add('$code: the book is not in the settings');
    }
    if (shortName.isEmpty || longName.isEmpty) {
      reasons.add('$code: the book has no name');
    }
  }
  final filled = <int>{};
  for (final MapEntry(key: place, value: text) in archive.verses.entries) {
    final (book, chapter, verse) = place;
    if (chapter < 1 ||
        chapter > maxChapterNumber ||
        verse < 1 ||
        verse > maxVerseNumber) {
      reasons.add('${authorPlaceName(place)}: no such place');
    }
    if (text.trim().isNotEmpty) {
      filled.add(book);
    }
  }
  for (final book in filled.difference(listed)) {
    reasons.add('${BookCatalog.codeOf(book)}: verses of an unlisted book');
  }
  for (final book in source.books.keys) {
    if (!listed.contains(book) || !filled.contains(book)) {
      reasons.add('${BookCatalog.codeOf(book)}: the book is missing');
    }
  }
  bool hasText(AuthorPlace place) =>
      archive.verses[place]?.trim().isNotEmpty ?? false;
  for (final place in archive.headings.keys) {
    if (!hasText(place)) {
      reasons.add('${authorPlaceName(place)}: a heading over no text');
    }
  }
  for (final place in archive.footnotes.keys) {
    if (!hasText(place)) {
      reasons.add('${authorPlaceName(place)}: a footnote to no text');
    }
  }
}

// Знак, которого в тексте сноски и заголовка быть не должно: разметка,
// сущность, управляющий знак, разделитель строк.
final _foreign = RegExp(r'[<>&\u0000-\u001f\u007f-\u009f\u2028\u2029]');

// Простой текст [text] сноски или заголовка как разметка формата; пустой
// или с разметкой автора — причина о месте [where]. Пробелы, табуляции
// и переводы строк по краям отбрасываются.
String _plain(String text, String where, _Reasons reasons) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    reasons.add('$where: no text');
  } else if (_foreign.hasMatch(trimmed)) {
    reasons.add('$where: unknown markup in "$trimmed"');
  }

  return writeMarkup([TextRun(trimmed)]);
}

void _write(
  AuthorSource source,
  AuthorArchive archive,
  String path,
  ModuleMeta meta,
  _Reasons reasons,
) {
  final writer = ModuleWriter.create(path, meta);
  try {
    for (final (:number, :shortName, :longName) in archive.books) {
      final AuthorBook(:scheme, :chapterSchemes) = source.books[number]!;
      writer.addBook(
        number: number,
        shortName: shortName,
        longName: longName,
        scheme: scheme,
        chapterSchemes: chapterSchemes,
      );
    }
    var id = 0;
    for (final MapEntry(key: place, value: text) in archive.verses.entries) {
      if (text.trim().isEmpty) {
        continue;
      }
      final (book, chapter, verse) = place;
      final where = authorPlaceName(place);
      final notes = archive.footnotes[place] ?? const [];
      var next = 0;
      final List<AuthorPiece> pieces;
      try {
        pieces = parseAuthorVerse(
          text,
          verse: verse,
          strongPrefix: source.keepsStrong(book) ? source.strongPrefix : null,
          interlinear: source.interlinear,
          footnote: (caller) {
            // Сноски — по порядку: знак в стихе с частями повторяется.
            final note = next < notes.length ? notes[next++] : null;
            if (note == null || note.marker != '[$caller]') {
              throw FormatException(
                'footnote [$caller] in the text, '
                '${note?.marker ?? 'none'} in the list',
              );
            }
            writer.addFootnote(
              ++id,
              book,
              chapter,
              verse,
              FootnoteKind.note,
              caller,
              _plain(note.text, '$where: footnote [$caller]', reasons),
            );

            return id;
          },
        );
      } on FormatException catch (e) {
        reasons.add('$where: ${e.message}');
        continue;
      }
      if (next != notes.length) {
        reasons.add(
          '$where: ${notes.length} footnotes in the list, $next in the text',
        );
      }
      for (final heading in archive.headings[place] ?? const <String>[]) {
        writer.addHeading(
          book,
          chapter,
          verse,
          HeadingKind.section,
          1,
          _plain(heading, '$where: heading', reasons),
        );
      }
      for (final piece in pieces) {
        if (piece.heading case final heading?) {
          writer.addHeading(
            book,
            chapter,
            verse,
            HeadingKind.section,
            1,
            _plain(heading, '$where${piece.part}: heading', reasons),
            part: piece.part,
          );
        }
        writer.addVerse(
          book,
          chapter,
          verse,
          writeMarkup(piece.nodes),
          part: piece.part,
        );
      }
    }
    writer.finish();
  } on Object {
    writer.abort();
    rethrow;
  }
}

// Перевод или номер Стронга и слова, у которых он стоит: место — число знаков
// без пробелов от начала куска.
typedef _Span = (String value, int start, int end);

// Знак сноски и его место, как у [_Span].
typedef _Mark = (String caller, int at);

// Что должно быть в куске стиха: видимый текст, переводы слов, номера
// Стронга, знаки сносок. Считается из текста автора заново, а не из итога
// разбора.
typedef _Expected = ({
  String part,
  String text,
  List<_Span> glosses,
  List<_Span> strong,
  List<_Mark> callers,
  String? heading,
});

// `dotAll`: на краю заголовка и перевода слова бывает перевод строки.
final _hidden = RegExp('<(S|f|h|n)>.*?</(S|f|h|n)>', dotAll: true);
final _spaces = RegExp(r'\s+');
final _mark = RegExp(
  r'<S>(.*?)</S>|<f>\[(.*?)\]</f>|<n>(.*?)</n>',
  dotAll: true,
);
final _headingTag = RegExp('<h>(.*?)</h>', dotAll: true);

// Метка части; в переводе слова и в заголовке то же самое — текст.
final _label = RegExp(r'<(n|h)>.*?</\1>|\([0-9]+([a-zа-я])\)', dotAll: true);

// Последнее слово и знаки препинания за ним.
final _lastWord = RegExp(
  r'([\p{L}\p{M}0-9]+(?:-[\p{L}\p{M}0-9]+)*)[^\p{L}\p{M}0-9\s]*$',
  unicode: true,
);

// Слово или то, что стоит вместо него: число, тире, пропуск рукописи.
final _word = RegExp(r'[\p{L}\p{N}—]|\.\.', unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);

// Число знаков [text] без пробелов.
int _length(String text) => text.replaceAll(_spaces, '').length;

// Место слова, которому достаётся номер Стронга после текстов [runs] — между
// ними стояла разметка: последнее слово или тире в самом конце; тексты из одних
// знаков препинания пропускаются.
(int, int) _numbered(List<String> runs) {
  var start = _length(runs.join());
  for (final run in runs.reversed) {
    start -= _length(run);
    if (run.endsWith('—')) {
      final end = start + _length(run);

      return (end - 1, end);
    }
    if (_lastWord.firstMatch(run) case final match?) {
      final word = start + _length(run.substring(0, match.start));

      return (word, word + match[1]!.length);
    }
  }

  return (0, 0);
}

// Куски стиха [text] книги, у номеров Стронга которой приставка [prefix];
// `null` — номеров в модуле нет.
List<_Expected> _expected(
  String text, {
  required String? prefix,
  required bool interlinear,
}) {
  final result = <_Expected>[];
  var part = '';
  String? heading;
  var start = 0;
  void add(int end) {
    final piece = text.substring(start, end);
    final visible = piece.replaceAll(_hidden, '').trim();
    final glosses = <_Span>[];
    final strong = <_Span>[];
    final callers = <_Mark>[];
    // Тексты между разметкой и сколько в них знаков.
    final runs = <String>[];
    var at = 0;
    var last = 0;
    // Слова после прошлого перевода: их начало, есть ли они уже и первый знак
    // сноски у них; с переводом такие знаки встают за последнее слово.
    var group = 0;
    var hasWord = false;
    var first = 0;
    for (final match in _mark.allMatches(piece)) {
      final run = piece.substring(last, match.start).replaceAll(_hidden, '');
      last = match.end;
      runs.add(run);
      at += _length(run);
      hasWord = hasWord || _word.hasMatch(run);
      if (match[1] case final number?) {
        if (prefix != null) {
          final (from, to) = _numbered(runs);
          strong.add(('$prefix$number', from, to));
        }
      } else if (match[2] case final caller?) {
        // Знак до первого слова остаётся у прошлого перевода.
        final previous = glosses.isNotEmpty && !hasWord;
        callers.add((caller, previous ? group : at));
        if (previous) {
          first = callers.length;
        }
      } else {
        glosses.add((match[3]!.trim(), group, at));
        for (; first < callers.length; first++) {
          callers[first] = (callers[first].$1, at);
        }
        group = at;
        hasWord = false;
      }
    }
    result.add((
      part: part,
      text: interlinear ? visible.replaceAll(_spaces, ' ') : visible,
      glosses: glosses,
      strong: strong,
      callers: callers,
      heading: heading,
    ));
    heading = _headingTag.firstMatch(piece)?[1]!.trim();
  }

  for (final label in _label.allMatches(text)) {
    final letter = label[2];
    if (letter == null) {
      continue;
    }
    add(label.start);
    part = letter;
    start = label.end;
  }
  add(text.length);

  return result;
}

// Номера Стронга, сноски и переводы слов разметки [nodes] по порядку, каждое
// со своим местом; [start] — место начала [nodes]. Отдаёт место их конца.
int _collect(
  List<MarkupNode> nodes,
  List<_Span> strong,
  List<(FootnoteRef, int)> footnotes,
  List<_Span> glosses, [
  int start = 0,
]) {
  var at = start;
  for (final node in nodes) {
    switch (node) {
      case TaggedWord(:final children, strong: final numbers):
        final end = _collect(children, strong, footnotes, glosses, at);
        strong.addAll([for (final number in numbers) (number, at, end)]);
        at = end;
      case GlossedText(:final children, :final gloss):
        final end = _collect(children, strong, footnotes, glosses, at);
        glosses.add((gloss, at, end));
        at = end;
      case final FootnoteRef note:
        footnotes.add((note, at));
      case TextRun(:final text):
        at += _length(text);
      case _:
        throw FormatException('unexpected markup $node');
    }
  }

  return at;
}

bool _same(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }

  return true;
}

/// Сверяет записанный модуль [path] с архивом [archive] и настройками
/// [source] и считает его числа; расхождения — [FormatException], по причине
/// на строку.
AuthorOutcome checkAuthorModule(
  AuthorSource source,
  AuthorArchive archive,
  String path,
) {
  final reasons = _Reasons();
  final outcome = _check(source, archive, path, reasons);
  reasons.throwIfAny();

  return outcome!;
}

// Числа модуля [path]; расхождения с архивом — в [reasons]. `null` — модуль
// не открылся или не прочитался.
AuthorOutcome? _check(
  AuthorSource source,
  AuthorArchive archive,
  String path,
  _Reasons reasons,
) {
  final BibleModule bible;
  try {
    bible = BibleModule.open(path);
  } on ModuleOpenException catch (e) {
    reasons.add('the module does not open: ${e.problem}');

    return null;
  }
  try {
    _checkBooks(source, archive, bible, reasons);
    // Стихи архива с текстом по главам, в его порядке.
    final chapters = <(int, int), List<AuthorPlace>>{};
    for (final MapEntry(key: place, value: text) in archive.verses.entries) {
      if (text.trim().isNotEmpty) {
        (chapters[(place.$1, place.$2)] ??= []).add(place);
      }
    }
    final schemes = bible.schemes;
    final letters = <int, int>{};
    var verses = 0;
    var parts = 0;
    var headings = 0;
    var footnotes = 0;
    var strongNumbers = 0;
    var glossCount = 0;
    final scripts = {source.script, ...source.extraScripts};
    // Переводы слов — письмом языка модуля, а оно — в его названии.
    final glossScripts = {?scriptOfText(source.languageName)};
    final found = <String>{};
    for (final MapEntry(key: (book, chapter), value: places)
        in chapters.entries) {
      final written = bible.chapter(book, chapter);
      final writtenHeadings = bible.headings(book, chapter);
      final writtenNotes = {
        for (final note in bible.footnotes(book, chapter)) note.id: note,
      };
      footnotes += writtenNotes.length;
      headings += writtenHeadings.length;
      var index = 0;
      var headingIndex = 0;
      var noteCount = 0;
      for (final place in places) {
        final verse = place.$3;
        final where = authorPlaceName(place);
        verses++;
        final reopened = reopenedPlace(VerseRef(book, chapter, verse), schemes);
        if (reopened != VerseRef(book, chapter, verse)) {
          reasons.add('$where: the app would open $reopened instead');
        }
        final notes = archive.footnotes[place] ?? const [];
        var note = 0;
        final expectedHeadings = [
          for (final text in archive.headings[place] ?? const <String>[])
            (part: '', text: text.trim()),
        ];
        for (final piece in _expected(
          archive.verses[place]!.trim(),
          prefix: source.keepsStrong(book) ? source.strongPrefix : null,
          interlinear: source.interlinear,
        )) {
          final name = '$where${piece.part}';
          if (piece.part.isNotEmpty) {
            parts++;
          }
          if (piece.heading case final heading?) {
            expectedHeadings.add((part: piece.part, text: heading));
          }
          final own = index < written.length ? written[index++] : null;
          if (own == null ||
              own.verse != verse ||
              own.part != piece.part ||
              own.verseEnd != null) {
            reasons.add('$name: ${own?.label ?? 'nothing'} in the module');
            continue;
          }
          final nodes = parseMarkup(own.text);
          final plain = plainText(nodes);
          final text = plain.trim();
          if (text != piece.text || text.isEmpty || _foreign.hasMatch(plain)) {
            reasons.add('$name: the text differs');
          }
          letters[book] =
              (letters[book] ?? 0) + _letter.allMatches(text).length;
          final strong = <_Span>[];
          final refs = <(FootnoteRef, int)>[];
          final glosses = <_Span>[];
          _collect(nodes, strong, refs, glosses);
          strongNumbers += strong.length;
          glossCount += glosses.length;
          if (!_same(glosses, piece.glosses)) {
            reasons.add('$name: translations of words differ');
          }
          final textScripts = scriptsOfText(text);
          found.addAll(textScripts);
          final foreign = {
            ...textScripts.difference(scripts),
            ...scriptsOfText(
              [for (final (gloss, _, _) in glosses) gloss].join(),
            ).difference(glossScripts),
          };
          if (foreign.isNotEmpty) {
            reasons.add('$name: letters of ${foreign.join(', ')}');
          }
          if (!_same(strong, piece.strong)) {
            reasons.add('$name: Strong numbers differ');
          }
          if (!_same([
            for (final (ref, end) in refs) (ref.caller, end),
          ], piece.callers)) {
            reasons.add('$name: footnote marks differ');
          }
          for (final (ref, _) in refs) {
            final expected = note < notes.length ? notes[note++].text : null;
            final own = writtenNotes[ref.id];
            noteCount++;
            if (expected == null ||
                own == null ||
                own.verse != verse ||
                own.caller != ref.caller ||
                plainText(parseMarkup(own.text)) != expected.trim()) {
              reasons.add('$name: footnote [${ref.caller}] differs');
            }
          }
        }
        if (note != notes.length) {
          reasons.add('$where: footnotes are lost');
        }
        for (final (:part, :text) in expectedHeadings) {
          final own = headingIndex < writtenHeadings.length
              ? writtenHeadings[headingIndex++]
              : null;
          if (own == null ||
              own.verse != verse ||
              own.part != part ||
              plainText(parseMarkup(own.text)) != text) {
            reasons.add('$where$part: heading "$text" differs');
          }
        }
      }
      if (index != written.length ||
          headingIndex != writtenHeadings.length ||
          noteCount != writtenNotes.length) {
        reasons.add(
          '${BookCatalog.codeOf(book)} $chapter: more in the module than '
          'in the archive',
        );
      }
    }
    for (final script in source.extraScripts) {
      if (!found.contains(script)) {
        reasons.add('extraScripts: no letters of $script in the text');
      }
    }
    final format = readModuleFormat(path);
    final needed = glossCount == 0 ? baseFormatVersion : formatVersion;
    if (format != needed) {
      reasons.add('format $format in the module, not $needed');
    }
    _checkLetters(source, letters, reasons);
    _checkCounts(source, {
      'headings': headings,
      'parts': parts,
      'footnotes': footnotes,
      'strong': strongNumbers,
      authorGlossesCount: glossCount,
    }, reasons);
    var ot = 0;
    var nt = 0;
    var dc = 0;
    for (final book in bible.books) {
      final info = BookCatalog.byNumber(book.number);
      if (info == null || info.deuterocanonical) {
        dc++;
      } else if (info.testament == Testament.old) {
        ot++;
      } else {
        nt++;
      }
    }

    return AuthorOutcome(
      meta: bible.meta,
      books: (ot: ot, nt: nt, dc: dc),
      verses: verses,
      parts: parts,
      headings: headings,
      footnotes: footnotes,
      strong: strongNumbers,
      glosses: glossCount,
      letters: {
        for (final book in bible.books) book.code: letters[book.number] ?? 0,
      },
    );
  } on Exception catch (e) {
    reasons.add('the module does not read: $e');

    return null;
  } finally {
    bible.close();
  }
}

// Книги модуля — книги архива в его порядке, со схемами из настроек.
void _checkBooks(
  AuthorSource source,
  AuthorArchive archive,
  BibleModule bible,
  _Reasons reasons,
) {
  final numbers = [for (final book in bible.books) book.number];
  if (!_same(numbers, [for (final book in archive.books) book.number])) {
    reasons.add('the module has other books than the archive');

    return;
  }
  for (final book in bible.books) {
    final AuthorBook(:scheme, :chapterSchemes) = source.books[book.number]!;
    if (book.scheme != scheme) {
      reasons.add('${book.code}: scheme ${scheme.name} is not in the module');
    }
    for (final MapEntry(key: chapter, value: own) in chapterSchemes.entries) {
      if (book.storedChapterSchemes[chapter] != own ||
          !book.chapters.contains(chapter)) {
        reasons.add(
          '${book.code} $chapter: scheme ${own.name} is not in the module',
        );
      }
    }
    for (final MapEntry(key: chapter, value: own)
        in book.storedChapterSchemes.entries) {
      if (!chapterSchemes.containsKey(chapter)) {
        reasons.add(
          '${book.code} $chapter: scheme ${own.name} is not in the settings',
        );
      }
    }
  }
}

// Книга или весь перевод, где букв заметно меньше, чем в настройках.
void _checkLetters(
  AuthorSource source,
  Map<int, int> letters,
  _Reasons reasons,
) {
  var total = 0;
  var expectedTotal = 0;
  for (final AuthorBook(:number, letters: expected) in source.books.values) {
    final actual = letters[number] ?? 0;
    total += actual;
    expectedTotal += expected;
    if (actual * 100 < expected * authorBookLettersPercent) {
      reasons.add(
        '${BookCatalog.codeOf(number)}: $actual letters, $expected before',
      );
    }
  }
  if (total * 100 < expectedTotal * authorLettersPercent) {
    reasons.add('$total letters in the translation, $expectedTotal before');
  }
}

// Разметка, которой в переводе заметно меньше, чем в настройках: сверка
// модуля с архивом этого не видит, потому что пропажа уже в архиве.
void _checkCounts(
  AuthorSource source,
  Map<String, int> counts,
  _Reasons reasons,
) {
  for (final MapEntry(key: name, value: expected) in source.counts.entries) {
    final actual = counts[name]!;
    if (actual * 100 < expected * authorCountsPercent) {
      reasons.add('$actual $name in the translation, $expected before');
    }
  }
}
