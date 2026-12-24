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

  /// Сколько букв в каждой книге: код книги → число, в порядке модуля.
  final Map<String, int> letters;

  /// Строка итога.
  String get summary =>
      'verses $verses, parts $parts, headings $headings, '
      'footnotes $footnotes, strong numbers $strong, '
      'books ${books.ot}/${books.nt}/${books.dc}';
}

/// Собирает модуль Библии [outPath] из архива автора [archive]
/// по настройкам [source].
///
/// Модуль пишется в `<outPath>.part`, читается обратно и сверяется
/// с архивом: текст и номера Стронга каждого куска, сноски, заголовки,
/// книги, схемы, число букв; каждое место открывается само собой
/// ([reopenedPlace]). Не годен — [FormatException], по причине на строку;
/// файла [outPath] и `.part` после неудачи нет.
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
// сущность, управляющий знак.
final _foreign = RegExp(r'[<>&\u0000-\u001f\u007f]');

// Простой текст [text] сноски или заголовка как разметка формата; пустой
// или с разметкой автора — причина о месте [where].
String _plain(String text, String where, _Reasons reasons) {
  if (text.trim().isEmpty) {
    reasons.add('$where: no text');
  } else if (_foreign.hasMatch(text)) {
    reasons.add('$where: unknown markup in "$text"');
  }

  return writeMarkup([TextRun(text.trim())]);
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

// Что должно быть в куске стиха: видимый текст, номера Стронга, знаки
// сносок. Считается из текста автора заново, а не из итога разбора.
typedef _Expected = ({
  String part,
  String text,
  List<String> strong,
  List<String> callers,
  String? heading,
});

final _hidden = RegExp('<(S|f|h)>.*?</(S|f|h)>');
final _strongTag = RegExp('<S>(.*?)</S>');
final _footnoteTag = RegExp(r'<f>\[(.*?)\]</f>');
final _headingTag = RegExp('<h>(.*?)</h>');
final _label = RegExp(r'\([0-9]+([a-zа-я])\)');
final _letter = RegExp(r'\p{L}', unicode: true);

List<_Expected> _expected(String text) {
  final result = <_Expected>[];
  var part = '';
  String? heading;
  var start = 0;
  void add(int end) {
    final piece = text.substring(start, end);
    result.add((
      part: part,
      text: piece.replaceAll(_hidden, '').trim(),
      strong: [for (final m in _strongTag.allMatches(piece)) 'G${m[1]}'],
      callers: [for (final m in _footnoteTag.allMatches(piece)) m[1]!],
      heading: heading,
    ));
    heading = _headingTag.firstMatch(piece)?[1]!.trim();
  }

  for (final label in _label.allMatches(text)) {
    add(label.start);
    part = label[1]!;
    start = label.end;
  }
  add(text.length);

  return result;
}

// Номера Стронга и сноски разметки [nodes] по порядку.
void _collect(
  List<MarkupNode> nodes,
  List<String> strong,
  List<FootnoteRef> footnotes,
) {
  for (final node in nodes) {
    switch (node) {
      case TaggedWord(:final children, strong: final numbers):
        strong.addAll(numbers);
        _collect(children, strong, footnotes);
      case final FootnoteRef note:
        footnotes.add(note);
      case TextRun():
        break;
      case _:
        throw FormatException('unexpected markup $node');
    }
  }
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
        for (final piece in _expected(archive.verses[place]!)) {
          final name = '$where${piece.part}';
          if (piece.part.isNotEmpty) {
            parts++;
          }
          if (piece.heading case final heading?) {
            expectedHeadings.add((part: piece.part, text: heading));
          }
          final found = index < written.length ? written[index++] : null;
          if (found == null ||
              found.verse != verse ||
              found.part != piece.part ||
              found.verseEnd != null) {
            reasons.add('$name: ${found?.label ?? 'nothing'} in the module');
            continue;
          }
          final nodes = parseMarkup(found.text);
          final text = plainText(nodes).trim();
          if (text != piece.text || text.isEmpty) {
            reasons.add('$name: the text differs');
          }
          letters[book] =
              (letters[book] ?? 0) + _letter.allMatches(text).length;
          final strong = <String>[];
          final refs = <FootnoteRef>[];
          _collect(nodes, strong, refs);
          strongNumbers += strong.length;
          if (!_same(strong, piece.strong)) {
            reasons.add('$name: Strong numbers differ');
          }
          if (!_same([for (final ref in refs) ref.caller], piece.callers)) {
            reasons.add('$name: footnote marks differ');
          }
          for (final ref in refs) {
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
          final found = headingIndex < writtenHeadings.length
              ? writtenHeadings[headingIndex++]
              : null;
          if (found == null ||
              found.verse != verse ||
              found.part != part ||
              plainText(parseMarkup(found.text)) != text) {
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
    _checkLetters(source, letters, reasons);
    _checkCounts(source, {
      'headings': headings,
      'parts': parts,
      'footnotes': footnotes,
      'strong': strongNumbers,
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
