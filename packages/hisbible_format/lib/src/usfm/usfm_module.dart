import 'dart:convert';
import 'dart:math' as math;

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/src/usfm/book_names.dart';

/// Файл USFM: имя (для предупреждений) и байты.
typedef UsfmSource = ({String name, List<int> bytes});

/// Книга USFM с номером справочника.
typedef UsfmBookEntry = ({int number, BookInfo info, UsfmBook usfm});

/// Языки, у которых книги идут в порядке [BookCatalog.russianOrder].
const _russianOrderLanguages = {'ru', 'uk', 'be'};

// Длина выборки текста в знаках: вдвое больше 10 000 букв, которые считает
// определитель письменности, с запасом на пробелы, цифры и знаки.
const _sampleLength = 20000;

/// Текст файла USFM: BOM UTF-8, UTF-16 LE и BE по BOM; иначе UTF-8,
/// битые байты — U+FFFD. BOM в текст не входит.
String decodeUsfm(List<int> bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _utf16(bytes, bigEndian: false);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16(bytes, bigEndian: true);
  }
  final text = utf8.decode(bytes, allowMalformed: true);

  return text.isNotEmpty && text.codeUnitAt(0) == 0xFEFF
      ? text.substring(1)
      : text;
}

// UTF-16 после двухбайтного BOM; непарный последний байт отбрасывается.
String _utf16(List<int> bytes, {required bool bigEndian}) {
  final units = <int>[
    for (var i = 2; i + 1 < bytes.length; i += 2)
      if (bigEndian)
        (bytes[i] << 8) | bytes[i + 1]
      else
        (bytes[i + 1] << 8) | bytes[i],
  ];

  return String.fromCharCodes(units);
}

/// Прочитанные книги: по номерам, без повторов; что пропущено — в [warnings].
final class UsfmBooks {
  /// Создаёт набор прочитанных книг.
  const UsfmBooks({
    required this.books,
    required this.skippedVerses,
    required this.warnings,
    this.movedVerses = 0,
    this.preface = const [],
    this.prefaceNotes = const [],
  });

  /// Предисловие модуля: все части файла `\id FRT` (вводные страницы издания),
  /// за ними статьи книг без стихов в порядке [periphBookCodes]; нет таких
  /// файлов — пусто.
  final List<UsfmIntro> preface;

  /// Сноски предисловия по порядку: на них ссылаются знаки сносок
  /// в [preface]; номера у всех разные.
  final List<UsfmNote> prefaceNotes;

  /// Книги в порядке чтения; [ordered] ставит их в порядок модуля.
  final List<UsfmBookEntry> books;

  /// Стихи, которые `translations.csv` считает, а в модуль они не идут:
  /// книг вне справочника, книг без стихов ([periphBookCodes]), где они
  /// всё же есть, и греческого Даниила, который повторяет `DAN`.
  final int skippedVerses;

  /// Стихи, которые `translations.csv` считает неканоническими, а модуль
  /// держит в Ветхом Завете: греческий Даниил на месте Даниила и 151-й
  /// псалом.
  final int movedVerses;

  /// Что пропущено или выброшено. [writeUsfmModule] дописывает сюда своё.
  final List<String> warnings;

  /// `\cl` первой книги, если он непустой.
  String? get chapterLabel => _filled(books.first.usfm.chapterLabel);

  /// Те же книги в порядке модуля языка [language]: русском для `ru`, `uk`
  /// и `be`, иначе по номерам; книги вне русского порядка идут после него,
  /// по номерам. Список [warnings] общий.
  UsfmBooks ordered(String language) => UsfmBooks(
    books: [...books]..sort(_orderOf(language)),
    skippedVerses: skippedVerses,
    movedVerses: movedVerses,
    warnings: warnings,
    preface: preface,
    prefaceNotes: prefaceNotes,
  );

  /// Начало текста книг для определения письменности: до 20 000 знаков.
  String sample() {
    final out = StringBuffer();
    for (final book in books) {
      for (final verse in book.usfm.verses) {
        out
          ..write(plainText(verse.nodes))
          ..write(' ');
        if (out.length >= _sampleLength) {
          return out.toString();
        }
      }
    }

    return out.toString();
  }
}

/// Коды книг USFM без стихов — введений, глоссария, указателей и приложений
/// издания. Их текст — статьи предисловия модуля после статей `FRT`, в этом
/// порядке ([readUsfmBooks]).
const List<String> periphBookCodes = [
  'INT',
  'BAK',
  'OTH',
  'CNC',
  'GLO',
  'TDX',
  'NDX',
  'XXA',
  'XXB',
  'XXC',
  'XXD',
  'XXE',
  'XXF',
  'XXG',
];

/// Разбирает [files] по порядку имён; книга без номера в справочнике,
/// без `\id`, без стихов или повторная пропускается и попадает в
/// [UsfmBooks.warnings]. Файл `\id FRT` (вводные страницы издания) — не
/// книга: он разбирается, как книга без стихов (`parseUsfm` с `periph:
/// true`), и его части и сноски становятся [UsfmBooks.preface]
/// и [UsfmBooks.prefaceNotes]. Строки `\mt` в нём — заголовки; абзацы,
/// строки списка и таблицы — части; названия статьи из `\h` у него нет:
/// части до первого `\periph` — статья без названия. Статья, у которой за
/// названием нет текста, выбрасывается; стихи `FRT` выбрасываются
/// с предупреждением. [onProgress] — доля прочитанных файлов от 0 до 1.
///
/// Файл с кодом из [periphBookCodes] — тоже не книга: его текст
/// (`parseUsfm` с `periph: true`) — статьи предисловия после частей `FRT`.
/// Если текст не начат `\periph`, первая статья называется строкой `\h`
/// книги, без неё — `\toc2`, `\toc1`, первой строкой `\mt` или `\mt1`,
/// иначе кодом; первое заглавие книги, которое повторяет это название (без
/// учёта регистра), выбрасывается. Статья, у которой за названием нет
/// текста, выбрасывается тоже; книга, где текста не осталось, или повторная
/// пропускается. Сколько статей дала книга — в предупреждении. Стихи такой
/// книги выбрасываются с предупреждением и считаются
/// в [UsfmBooks.skippedVerses]. Номера сносок каждой такой книги идут после
/// номеров сносок `FRT` и таких книг перед ней.
///
/// Греческий Даниил (`DAG`) и 151-й псалом (`PS2`) своих книг
/// в справочнике не имеют (слово владельца 2026-11-23):
/// - `DAG` без `DAN` — Даниил модуля;
/// - `DAG` рядом с `DAN` даёт только дополнения, которых в модуле нет
///   отдельными книгами: 3:24–90 — Песнь трёх отроков 1:1–67, глава 13 —
///   Сусанна, глава 14 — Вил; прочее повторяет `DAN` и выбрасывается;
/// - `PS2` — псалом 151 Псалтири, если в ней его нет; из нескольких глав
///   `PS2` берётся первая.
/// Выброшенное из них считается в [UsfmBooks.skippedVerses], взятое
/// в Даниил и Псалтирь — в [UsfmBooks.movedVerses].
UsfmBooks readUsfmBooks(
  Iterable<UsfmSource> files, {
  void Function(double fraction)? onProgress,
}) {
  final sorted = files.toList()..sort((a, b) => a.name.compareTo(b.name));
  final warnings = <String>[];
  final books = <UsfmBookEntry>[];
  var skippedVerses = 0;
  final numbers = <int>{};
  List<UsfmIntro>? preface;
  var prefaceNotes = const <UsfmNote>[];
  // Книги без стихов по коду: части их статей и сноски.
  final articles = <String, ({List<UsfmIntro> parts, List<UsfmNote> notes})>{};
  final greek = <String, UsfmBook>{};
  for (final (index, file) in sorted.indexed) {
    final text = decodeUsfm(file.bytes);
    final usfm = parseUsfm(text);
    final code = usfm.code;
    final number = BookCatalog.numberOfCode(code);
    final info = number == null ? null : BookCatalog.byNumber(number);
    if (code.isEmpty) {
      warnings.add('${file.name}: no \\id, skipped');
    } else if (code == prefaceBookCode) {
      if (preface != null) {
        warnings.add('$code: second copy in ${file.name}, skipped');
      } else {
        // Как книга без стихов: абзацы, строки списка и таблицы — части,
        // `\mt` — заголовки. Названия из `\h` нет: части до первого
        // `\periph` — статья без названия.
        final periph = parseUsfm(text, periph: true);
        preface = _withoutEmptyArticles(periph.intros);
        prefaceNotes = periph.notes;
        // Стихи считает обычный разбор: с `periph: true` они выброшены
        // молча.
        if (usfm.verses.isNotEmpty) {
          warnings.add('$code: verses dropped: ${usfm.verses.length}');
        }
        _noteControls(periph, warnings);
      }
    } else if (periphBookCodes.contains(code)) {
      final verses = usfm.verses.length;
      if (verses > 0) {
        warnings.add('$code: verses dropped: $verses');
        skippedVerses += verses;
      }
      if (articles.containsKey(code)) {
        warnings.add('$code: second copy in ${file.name}, skipped');
      } else {
        final periph = parseUsfm(text, periph: true);
        // Строку заглавия `\mt1` как таковую даёт только обычный разбор
        // (часть `bookTitle`); с `periph: true` она — заголовок `title`.
        final titleLine = usfm.intros
            .where((part) => part.kind == IntroKind.bookTitle)
            .firstOrNull;
        final parts = periph.intros.isEmpty
            ? const <UsfmIntro>[]
            : _withoutEmptyArticles(
                _periphArticleParts(
                  periph,
                  titleLine == null ? null : plainText(titleLine.nodes),
                ),
              );
        if (parts.isEmpty) {
          warnings.add('$code: no text in ${file.name}, skipped');
        } else {
          articles[code] = (parts: parts, notes: periph.notes);
          final count = parts
              .where((part) => part.kind == IntroKind.article)
              .length;
          warnings.add('$code: preface articles from ${file.name}: $count');
          _noteControls(periph, warnings);
        }
      }
    } else if ((code == _greekDaniel || code == _psalm151) &&
        usfm.verses.isNotEmpty) {
      if (greek.containsKey(code)) {
        warnings.add('$code: second copy in ${file.name}, skipped');
      } else {
        greek[code] = usfm;
        _noteProblems(usfm, warnings);
      }
    } else if (number == null || info == null) {
      warnings.add('$code: not in the book catalog, skipped');
      skippedVerses += usfm.verses.length;
    } else if (usfm.verses.isEmpty) {
      warnings.add('$code: no verses in ${file.name}, skipped');
    } else if (!numbers.add(number)) {
      warnings.add('$code: second copy in ${file.name}, skipped');
    } else {
      books.add((number: number, info: info, usfm: usfm));
      _noteProblems(usfm, warnings);
    }
    onProgress?.call((index + 1) / sorted.length);
  }
  final daniel = _addGreekDaniel(greek[_greekDaniel], books, numbers, warnings);
  final psalm = _addPsalm151(greek[_psalm151], books, warnings);
  // Статьи книг без стихов — после частей `FRT`, по порядку
  // [periphBookCodes]; номера сносок каждой книги сдвинуты за наибольший
  // из уже взятых.
  final parts = [...?preface];
  final notes = [...prefaceNotes];
  var lastNote = 0;
  for (final note in notes) {
    lastNote = note.id > lastNote ? note.id : lastNote;
  }
  for (final code in periphBookCodes) {
    final book = articles[code];
    if (book == null) {
      continue;
    }
    final shift = lastNote;
    for (final part in book.parts) {
      parts.add(
        UsfmIntro(kind: part.kind, nodes: _shiftNotes(part.nodes, shift)),
      );
    }
    for (final note in book.notes) {
      final id = note.id + shift;
      notes.add(
        UsfmNote(
          id: id,
          chapter: note.chapter,
          verse: note.verse,
          kind: note.kind,
          caller: note.caller,
          nodes: _shiftNotes(note.nodes, shift),
        ),
      );
      lastNote = id > lastNote ? id : lastNote;
    }
  }

  return UsfmBooks(
    books: books,
    skippedVerses: skippedVerses + daniel.skipped + psalm.skipped,
    movedVerses: daniel.moved + psalm.moved,
    warnings: warnings,
    preface: parts,
    prefaceNotes: notes,
  );
}

// Части статей книги без стихов [book] (разбор с `periph: true`). Если
// текст не начат `\periph`, перед ним — название статьи: `\h`, `\toc2`,
// `\toc1`, строка заглавия [titleLine] или код книги. Первая часть книги —
// заглавие с тем же текстом (без учёта регистра) — выбрасывается: иначе
// название шло бы дважды подряд.
List<UsfmIntro> _periphArticleParts(UsfmBook book, String? titleLine) {
  final intros = book.intros;
  if (intros.first.kind == IntroKind.article) {
    return intros;
  }
  final name =
      _filled(book.header) ??
      _filled(book.toc2) ??
      _filled(book.toc1) ??
      _filled(titleLine) ??
      book.code;
  final first = intros.first;
  final repeats =
      first.kind == IntroKind.title &&
      plainText(first.nodes).trim().toLowerCase() == name.toLowerCase();

  return [
    UsfmIntro(kind: IntroKind.article, nodes: [TextRun(name)]),
    ...repeats ? intros.skip(1) : intros,
  ];
}

// [parts] без пустых статей: у такой за названием и автором до следующего
// названия или конца нет ни одной другой части. Пустая статья остаётся,
// например, от книги, где за заглавием, которое повторяет название, — одни
// рисунки.
List<UsfmIntro> _withoutEmptyArticles(List<UsfmIntro> parts) {
  final kept = <UsfmIntro>[];
  // Название статьи и её автор, пока у неё нет текста.
  var head = <UsfmIntro>[];
  for (final part in parts) {
    switch (part.kind) {
      case IntroKind.article:
        head = [part];
      case IntroKind.author when head.isNotEmpty:
        head.add(part);
      default:
        kept
          ..addAll(head)
          ..add(part);
        head = [];
    }
  }

  return kept;
}

// Коды USFM греческого Даниила и 151-го псалма: книг справочника у них нет,
// их текст [readUsfmBooks] раскладывает по другим книгам.
const _greekDaniel = 'DAG';
const _psalm151 = 'PS2';

// Что из греческого Даниила берётся отдельными книгами, когда в модуле
// есть `DAN`: код книги, глава `DAG`, первый и последний стих, схема
// ([UsfmBook.scheme]).
const _danielAdditions = [
  ('S3Y', 3, 24, 90, VerseScheme.vul),
  ('SUS', 13, 1, maxVerseNumber, null),
  ('BEL', 14, 1, maxVerseNumber, null),
];

// Предупреждения о прочитанной книге [usfm]: `\periph` вне `FRT`,
// выброшенные куски, незнакомые маркеры и управляющие знаки.
void _noteProblems(UsfmBook usfm, List<String> warnings) {
  final code = usfm.code;
  final articles = usfm.intros
      .where((part) => part.kind == IntroKind.article)
      .length;
  if (articles > 0) {
    warnings.add('$code: \\periph outside FRT, read as a title: $articles');
  }
  if (usfm.droppedFragments > 0) {
    warnings.add('$code: dropped fragments: ${usfm.droppedFragments}');
  }
  if (usfm.unknownMarkers.isNotEmpty) {
    final markers = usfm.unknownMarkers.toList()..sort();
    warnings.add('$code: unknown markers: ${markers.join(', ')}');
  }
  _noteControls(usfm, warnings);
}

// Предупреждение об управляющих знаках, выброшенных из книги [usfm]:
// каждый знак и сколько раз.
void _noteControls(UsfmBook usfm, List<String> warnings) {
  final controls = usfm.droppedControls;
  if (controls.isEmpty) {
    return;
  }
  String name(int char) =>
      'U+${char.toRadixString(16).toUpperCase().padLeft(4, '0')}';
  final counts = [
    for (final char in controls.keys.toList()..sort())
      '${name(char)} ${controls[char]}',
  ];
  warnings.add(
    '${usfm.code}: control characters dropped: ${counts.join(', ')}',
  );
}

UsfmBookEntry _entry(UsfmBook usfm) {
  final number = BookCatalog.numberOfCode(usfm.code)!;

  return (number: number, info: BookCatalog.byNumber(number)!, usfm: usfm);
}

// Сколько кусков книги выброшено и сколько взято в Ветхий Завет.
typedef _Taken = ({int skipped, int moved});

// Кладёт греческого Даниила [dag] в [books] (см. [readUsfmBooks]).
_Taken _addGreekDaniel(
  UsfmBook? dag,
  List<UsfmBookEntry> books,
  Set<int> numbers,
  List<String> warnings,
) {
  if (dag == null) {
    return (skipped: 0, moved: 0);
  }
  final daniel = BookCatalog.numberOfCode('DAN')!;
  if (numbers.add(daniel)) {
    books.add(_entry(_copy(dag, code: 'DAN')));
    warnings.add('DAG: read as DAN');

    return (skipped: 0, moved: dag.verses.length);
  }
  var taken = 0;
  for (final (code, chapter, from, to, scheme) in _danielAdditions) {
    final slice = _slice(
      dag,
      code,
      chapter: chapter,
      from: from,
      to: to,
      shift: from - 1,
      scheme: scheme,
    );
    if (slice.verses.isEmpty) {
      continue;
    }
    if (!numbers.add(BookCatalog.numberOfCode(code)!)) {
      warnings.add('DAG: $code is already there, chapter $chapter skipped');
      continue;
    }
    books.add(_entry(slice));
    taken += slice.verses.length;
    warnings.add('DAG: chapter $chapter read as $code');
  }
  final rest = dag.verses.length - taken;
  if (rest > 0) {
    warnings.add('DAG: repeats DAN, verses dropped: $rest');
  }

  return (skipped: rest, moved: 0);
}

// Дописывает 151-й псалом [ps2] к Псалтири [books] (см. [readUsfmBooks]).
_Taken _addPsalm151(
  UsfmBook? ps2,
  List<UsfmBookEntry> books,
  List<String> warnings,
) {
  if (ps2 == null) {
    return (skipped: 0, moved: 0);
  }
  final psalms = BookCatalog.numberOfCode('PSA')!;
  final index = books.indexWhere((book) => book.number == psalms);
  final psa = index < 0 ? null : books[index].usfm;
  if (psa == null) {
    warnings.add('PS2: no PSA, skipped');

    return (skipped: ps2.verses.length, moved: 0);
  }
  if (psa.verses.any((verse) => verse.chapter == 151)) {
    warnings.add('PS2: PSA 151 is already there, skipped');

    return (skipped: ps2.verses.length, moved: 0);
  }
  final first = ps2.verses.first.chapter;
  var lastNote = 0;
  for (final note in psa.notes) {
    lastNote = note.id > lastNote ? note.id : lastNote;
  }
  final psalm = _slice(
    ps2,
    'PSA',
    chapter: first,
    from: 0,
    to: maxVerseNumber,
    shift: 0,
    newChapter: 151,
    noteShift: lastNote,
  );
  books[index] = _entry(
    _copy(
      psa,
      verses: [...psa.verses, ...psalm.verses],
      headings: [...psa.headings, ...psalm.headings],
      notes: [...psa.notes, ...psalm.notes],
    ),
  );
  warnings.add('PS2: read as PSA 151');
  final rest = ps2.verses.length - psalm.verses.length;
  if (rest > 0) {
    warnings.add('PS2: chapters after $first skipped');
  }

  return (skipped: rest, moved: psalm.verses.length);
}

// Книга [book] с другим кодом или с другими кусками, заголовками
// и сносками.
UsfmBook _copy(
  UsfmBook book, {
  String? code,
  List<UsfmVerse>? verses,
  List<UsfmHeading>? headings,
  List<UsfmNote>? notes,
}) => UsfmBook(
  code: code ?? book.code,
  intros: book.intros,
  verses: verses ?? book.verses,
  headings: headings ?? book.headings,
  notes: notes ?? book.notes,
  droppedFragments: book.droppedFragments,
  unknownMarkers: book.unknownMarkers,
  droppedControls: book.droppedControls,
  scheme: book.scheme,
  header: book.header,
  toc1: book.toc1,
  toc2: book.toc2,
  toc3: book.toc3,
  chapterLabel: book.chapterLabel,
);

// Стихи [from]–[to] главы [chapter] книги [book] с её заголовками
// и сносками — книгой [code] в одну главу [newChapter]: номера стихов
// меньше на [shift], номера сносок больше на [noteShift]. Названий
// и вступления у неё нет.
UsfmBook _slice(
  UsfmBook book,
  String code, {
  required int chapter,
  required int from,
  required int to,
  required int shift,
  int newChapter = 1,
  int noteShift = 0,
  VerseScheme? scheme,
}) {
  bool inside(int c, int v) => c == chapter && v >= from && v <= to;
  final slice = UsfmBook(
    code: code,
    scheme: scheme,
    intros: const [],
    verses: [
      for (final verse in book.verses)
        if (inside(verse.chapter, verse.verse))
          UsfmVerse(
            chapter: newChapter,
            verse: verse.verse - shift,
            nodes: _shiftNotes(verse.nodes, noteShift),
            verseEnd: verse.verseEnd == null ? null : verse.verseEnd! - shift,
            part: verse.part,
            partEnd: verse.partEnd,
            label: verse.label,
            number: verse.number,
          ),
    ],
    headings: [
      for (final heading in book.headings)
        if (inside(heading.chapter, heading.verse))
          UsfmHeading(
            chapter: newChapter,
            verse: heading.verse - shift,
            kind: heading.kind,
            level: heading.level,
            nodes: _shiftNotes(heading.nodes, noteShift),
            part: heading.part,
          ),
    ],
    notes: const [],
    droppedFragments: 0,
    unknownMarkers: const {},
  );
  // Первый и последний стихи отрезанного: [from] и [to] бывают с запасом,
  // а конец куска, который заходит на следующий, запись отбросит.
  final skipped = _skipped(slice);
  final ends = _verseEnds(slice, skipped, []);
  int? first;
  var last = 0;
  for (final verse in slice.verses) {
    final end = ends[verse]?.verse ?? verse.verse;
    if (end < 1 ||
        skipped.repeated.contains(verse) ||
        skipped.outOfRange.contains(verse)) {
      continue;
    }
    final start = math.max(verse.verse, 1);
    first = first == null ? start : math.min(first, start);
    last = math.max(last, end);
  }
  // Сноска в новой книге; от отрывка — то, что попало в отрезанное.
  UsfmNote moved(UsfmNote note) {
    final range = note.range;
    final (start, part) = range == null || range.chapter < chapter
        ? (0, '')
        : (range.verse - shift, note.rangePart);
    final (end, partEnd) = range == null || range.chapterEnd > chapter
        ? (maxVerseNumber, '')
        : (range.verseEnd - shift, note.rangePartEnd);
    final from = first ?? 1;
    final cut = FootnoteRange(
      newChapter,
      math.max(start, from),
      newChapter,
      math.min(end, last),
    );

    return UsfmNote(
      id: note.id + noteShift,
      chapter: newChapter,
      verse: note.verse - shift,
      kind: note.kind,
      caller: note.caller,
      nodes: _shiftNotes(note.nodes, noteShift),
      range:
          range == null ||
              range.chapter > chapter ||
              range.chapterEnd < chapter ||
              !cut.isValid
          ? null
          : cut,
      rangePart: start < from ? '' : part,
      rangePartEnd: end > last ? '' : partEnd,
    );
  }

  return _copy(
    slice,
    notes: [
      for (final note in book.notes)
        if (inside(note.chapter, note.verse)) moved(note),
    ],
  );
}

/// Пишет модуль [path] с описанием [meta] из [books]: порядок книг — русский
/// для `ru`, `uk`, `be` из `meta.language`, иначе по номерам. Каждый `\v`
/// — свой кусок, на своём месте главы (такой же `\v` подряд разбор
/// дописывает к куску); повторные куски (тот же стих с той же частью, что
/// у куска раньше в главе) и куски с номерами вне границ формата
/// пропускаются, а конец куска, который заходит на следующий по номерам
/// кусок, отбрасывается; всё это попадает в `books.warnings`. Возвращает
/// счётчики ссылок из `\xt`; ссылки предисловия (частей и сносок `FRT`
/// и статей книг без стихов) входят в них и, если [prefaceXt] задан,
/// прибавляются ещё и к нему. [onProgress] — доля записанных книг.
///
/// Схему нумерации каждой книги запись распознаёт по последним стихам глав
/// (`Versification.detect`); [schemes] — книги, чью схему задали руками:
/// номер книги → схема. Схема из [schemes] побеждает распознанную.
/// [chapterSchemes] — главы, которые считают стихи не так, как их книга:
/// номер книги → глава → схема (`chapter_schemes`, `BookSchemes.chapters`);
/// их задают только руками. Книги, которой в модуле нет, ни [schemes],
/// ни [chapterSchemes] не добавляют.
///
/// Файл `.part` и проверку модуля вызывающий ведёт сам. При ошибке бросает,
/// файл уже закрыт через [ModuleWriter.abort].
XtStats writeUsfmModule(
  String path,
  ModuleMeta meta,
  UsfmBooks books, {
  Map<int, VerseScheme> schemes = const {},
  XtStats? prefaceXt,
  Map<int, Map<int, VerseScheme>> chapterSchemes = const {},
  void Function(double fraction)? onProgress,
}) {
  final language = meta.language;

  return _write(
    path,
    meta,
    books.ordered(language).books,
    books.preface,
    books.prefaceNotes,
    books.warnings,
    russian: _russianOrderLanguages.contains(language),
    language: language,
    schemes: schemes,
    prefaceXt: prefaceXt,
    chapterSchemes: chapterSchemes,
    onProgress: onProgress,
  );
}

// Порядок книг: по номерам или, у русских языков, по русскому порядку; книги
// вне русского порядка — после него, по номерам.
int Function(UsfmBookEntry, UsfmBookEntry) _orderOf(String language) {
  final russian = _russianOrderLanguages.contains(language);
  int rank(UsfmBookEntry book) {
    if (!russian) {
      return book.number;
    }
    final index = BookCatalog.russianOrder.indexOf(book.number);

    return index < 0 ? BookCatalog.russianOrder.length + book.number : index;
  }

  return (a, b) => rank(a).compareTo(rank(b));
}

String? _filled(String? text) {
  final trimmed = text?.trim();

  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

// Короткое название книги: `\toc3`. У русского и английского перевода,
// где `\toc3` нет или в нём полное название (без учёта регистра), —
// сокращение справочника («Быт», «Gen»; решение владельца 2026-10-26).
String _shortName(UsfmBookEntry book, String language) {
  final usfm = book.usfm;
  final toc3 = _filled(usfm.toc3);
  final full = {
    usfm.header,
    usfm.toc1,
    usfm.toc2,
  }.map(_filled).nonNulls.map((name) => name.toLowerCase()).toSet();
  final ours = switch (language.split('-').first) {
    'ru' => book.info.ruShort,
    'en' => book.info.enShort,
    _ => null,
  };
  if (ours != null && (toc3 == null || full.contains(toc3.toLowerCase()))) {
    return ours;
  }

  return toc3 ?? _filled(usfm.header) ?? book.info.enShort;
}

// Пишет модуль [path]; повторные куски и куски с номерами вне границ
// формата пропускаются и попадают в [warnings]. Возвращает счётчики
// ссылок из `\xt`; счётчики предисловия прибавляются и к [prefaceXt].
XtStats _write(
  String path,
  ModuleMeta meta,
  List<UsfmBookEntry> books,
  List<UsfmIntro> preface,
  List<UsfmNote> prefaceNotes,
  List<String> warnings, {
  required bool russian,
  required String language,
  required Map<int, VerseScheme> schemes,
  XtStats? prefaceXt,
  required Map<int, Map<int, VerseScheme>> chapterSchemes,
  void Function(double fraction)? onProgress,
}) {
  final skipped = {for (final book in books) book.number: _skipped(book.usfm)};
  final ends = {
    for (final book in books)
      book.number: _verseEnds(book.usfm, skipped[book.number]!, warnings),
  };
  final detected = Versification.standard.detect(
    {
      for (final book in books)
        book.number: _lastVerses(
          book.usfm,
          ends[book.number]!,
          skipped[book.number]!.outOfRange,
        ),
    },
    russianFlag: russian,
    preferred: Versification.hintsOf(language).preferred,
  );
  final forced = {
    for (final book in books)
      if (book.usfm.scheme case final scheme?) book.number: scheme,
    for (final MapEntry(key: book, value: scheme) in schemes.entries)
      if (detected.schemes.containsKey(book)) book: scheme,
  };
  final chapters = {
    for (final MapEntry(key: book, value: own) in chapterSchemes.entries)
      if (detected.schemes.containsKey(book) && own.isNotEmpty)
        book: Map<int, VerseScheme>.unmodifiable(own),
  };
  final bookSchemes = forced.isEmpty && chapters.isEmpty
      ? detected
      : BookSchemes(
          schemes: Map.unmodifiable({...detected.schemes, ...forced}),
          chapters: Map.unmodifiable(chapters),
          uncertain: Set.unmodifiable(
            detected.uncertain.difference({...forced.keys, ...chapters.keys}),
          ),
          manasseh: detected.manasseh,
        );
  // Названия книг языка модуля, которых в модуле нет: места на них тоже
  // становятся ссылками, нумерация таких книг — по [bookSchemes].
  final others = missingBookNames(language, {
    for (final book in books) book.number,
  });
  // Место на книгу вне модуля: стих и глава есть в нумерации языка
  // таблицы, оттуда он идёт в каноническую и в схему книги [bookSchemes];
  // не получилось или вышло за схему — места нет.
  final versification = Versification.standard;
  final languageScheme = bookSchemeOf(language) ?? VerseScheme.eng;
  VerseRef? localRef(VerseRef ref) {
    final last = versification.lastVerses(
      languageScheme,
      ref.book,
    )[ref.chapter];
    if (last == null || ref.verse > last) {
      return null;
    }
    final scheme = bookSchemes.of(ref.book);
    final there = versification.fromCanonical(
      versification.toCanonical(ref, languageScheme),
      scheme,
    );
    final own = versification.lastVerses(scheme, ref.book)[there.chapter];
    if (there.book != ref.book || own == null || there.verse > own) {
      return null;
    }

    return there;
  }

  RefRange? localize(RefRange place) {
    final start = localRef(place.start);
    final end = place.end == null ? null : localRef(place.end!);
    if (start == null || (place.end != null && end == null)) {
      return null;
    }

    return RefRange(start, end);
  }

  final names = RefBooks.of(
    [
      for (final book in books)
        (
          number: book.number,
          shortName: _shortName(book, language),
          longName: _longName(book),
          toc2: book.usfm.toc2,
          toc3: book.usfm.toc3,
        ),
    ],
    others: others,
    localize: localize,
  );
  // Последние стихи глав по схеме каждой книги модуля и своим схемам глав.
  final lastVerses = {
    for (final book in books)
      book.number: {
        ...versification.lastVerses(bookSchemes.of(book.number), book.number),
        for (final MapEntry(key: chapter, value: own)
            in (bookSchemes.chapters[book.number] ?? const {}).entries)
          chapter: ?versification.lastVerses(own, book.number)[chapter],
      },
  };
  bool exists(RefRange place) {
    for (final ref in [place.start, ?place.end]) {
      final last = lastVerses[ref.book]?[ref.chapter];
      if (last == null || ref.verse > last) {
        return false;
      }
    }

    return true;
  }

  final xt = XtStats();
  // Места `\xt` предисловия — ссылки, как в заголовках и сносках книг.
  // Своей книги у предисловия нет: место без названия книги остаётся
  // текстом.
  List<MarkupNode> linked(List<MarkupNode> nodes) => resolveXtLinks(
    nodes,
    names,
    book: 0,
    chapter: 0,
    exists: exists,
    stats: xt,
  );
  final writer = ModuleWriter.create(path, meta);
  try {
    for (final part in preface) {
      writer.addPreface(part.kind, writeMarkup(linked(part.nodes)));
    }
    // Сноски предисловия — первыми, со своими номерами; номера сносок книг
    // идут после них.
    var noteOffset = 0;
    for (final note in prefaceNotes) {
      writer.addPrefaceFootnote(
        note.id,
        note.kind,
        note.caller,
        writeMarkup(linked(note.nodes)),
      );
      noteOffset = note.id > noteOffset ? note.id : noteOffset;
    }
    // Предисловие пишется первым: пока в [xt] — только его ссылки.
    prefaceXt
      ?..linked += xt.linked
      ..byHref += xt.byHref
      ..unresolved += xt.unresolved;
    for (final (index, book) in books.indexed) {
      final usfm = book.usfm;
      writer.addBook(
        number: book.number,
        shortName: _shortName(book, language),
        longName: _longName(book),
        title: _filled(usfm.toc1),
        scheme: bookSchemes.of(book.number),
        chapterSchemes: bookSchemes.chapters[book.number] ?? const {},
      );
      _writeText(
        writer,
        book,
        ends[book.number]!,
        skipped[book.number]!,
        noteOffset,
        warnings,
        names: names,
        exists: exists,
        xt: xt,
      );
      var lastNote = 0;
      for (final note in usfm.notes) {
        lastNote = note.id > lastNote ? note.id : lastNote;
      }
      noteOffset += lastNote;
      onProgress?.call((index + 1) / books.length);
    }
    writer.finish();
  } on Object {
    writer.abort();
    rethrow;
  }

  return xt;
}

// Полное название книги: `\toc2`, потом `\h`, `\toc1` и справочник.
String _longName(UsfmBookEntry book) =>
    _filled(book.usfm.toc2) ??
    _filled(book.usfm.header) ??
    _filled(book.usfm.toc1) ??
    book.info.enLong;

// Пишет куски, заголовки и сноски книги; конец куска (последний стих
// и его часть) — из [ends], номера сносок сдвинуты на [offset]. Куски
// из [skipped] пропускаются вместе со своими заголовками и сносками. Места
// из `\xt` сносок разбираются по названиям [names] и проверяются [exists];
// счётчики идут в [xt].
void _writeText(
  ModuleWriter writer,
  UsfmBookEntry book,
  Map<UsfmVerse, _End?> ends,
  _Skipped skipped,
  int offset,
  List<String> warnings, {
  required RefBooks names,
  required bool Function(RefRange place) exists,
  required XtStats xt,
}) {
  final UsfmBookEntry(:number, :usfm) = book;
  for (final verse in usfm.verses) {
    final place = '${usfm.code} ${verse.chapter}:${verse.verse}${verse.part}';
    if (skipped.outOfRange.contains(verse)) {
      warnings.add(
        verse.chapter > maxChapterNumber
            ? '$place: chapter above $maxChapterNumber, skipped'
            : '$place: verse above $maxVerseNumber, skipped',
      );
    } else if (skipped.repeated.contains(verse)) {
      warnings.add('$place: repeated verse, skipped');
    }
  }
  for (final intro in usfm.intros) {
    // Статьи бывают только в предисловии модуля; в книге `\periph` —
    // заглавие вступления (предупреждение пишет [readUsfmBooks]), а автор
    // из его атрибута не нужен.
    if (intro.kind == IntroKind.author) {
      continue;
    }
    writer.addIntro(
      number,
      intro.kind == IntroKind.article ? IntroKind.title : intro.kind,
      writeMarkup(_shiftNotes(intro.nodes, offset)),
    );
  }
  for (final verse in usfm.verses) {
    if (skipped.repeated.contains(verse) ||
        skipped.outOfRange.contains(verse)) {
      continue;
    }
    final end = ends[verse];
    writer.addVerse(
      number,
      verse.chapter,
      verse.verse,
      writeMarkup(
        _shiftNotes(
          resolveQuoteSources(
            verse.nodes,
            names,
            book: number,
            chapter: verse.chapter,
            exists: exists,
            stats: xt,
          ),
          offset,
        ),
      ),
      verseEnd: end?.verse,
      part: verse.part,
      partEnd: end?.part ?? '',
    );
    if (verse.label case final label?) {
      writer.addVerseLabel(
        number,
        verse.chapter,
        verse.verse,
        label,
        part: verse.part,
      );
    }
    if (verse.number case final printed?) {
      writer.addVerseNumber(
        number,
        verse.chapter,
        verse.verse,
        printed,
        part: verse.part,
      );
    }
  }
  for (final heading in usfm.headings) {
    if (skipped.headings.contains(heading)) {
      continue;
    }
    writer.addHeading(
      number,
      heading.chapter,
      heading.verse,
      heading.kind,
      heading.level,
      // Места в заголовке — строка параллельных мест `\r` или `\xt`
      // в заголовке — становятся ссылками, как в сносках.
      writeMarkup(
        _shiftNotes(
          resolveXtLinks(
            heading.nodes,
            names,
            book: number,
            chapter: heading.chapter,
            exists: exists,
            stats: xt,
          ),
          offset,
        ),
      ),
      part: heading.part,
    );
  }
  // Записанные куски глав по началам: начало и конец.
  final pieces = <int, List<({_End start, _End end})>>{};
  for (final verse in usfm.verses) {
    if (!skipped.repeated.contains(verse) &&
        !skipped.outOfRange.contains(verse)) {
      pieces.putIfAbsent(verse.chapter, () => []).add((
        start: (verse: verse.verse, part: verse.part),
        end: ends[verse] ?? (verse: verse.verse, part: verse.part),
      ));
    }
  }
  for (final list in pieces.values) {
    list.sort((a, b) => _compareEnds(a.start, b.start));
  }
  // Отрывок [range], который весь лежит в одном куске, — не отрывок: сноска
  // и так к этому куску. Соседняя часть того же стиха — другой кусок: рядом
  // с 3a и 3b–4 отрывок 3b–4 — в одном куске, а 3–4 и 3a–4 — в двух.
  bool inOnePiece(UsfmNote note, FootnoteRange range) {
    final list = pieces[range.chapter];
    if (list == null || range.chapterEnd != range.chapter) {
      return false;
    }
    // Куски, в которых отрывок начинается и кончается. Стих без буквы
    // начинается первой своей частью и кончается последней.
    final start = (verse: range.verse, part: note.rangePart);
    var first = list.lastIndexWhere(
      (piece) => _compareEnds(piece.start, start) <= 0,
    );
    if (first < 0 || list[first].end.verse < range.verse) {
      first++;
    }
    final last = list.lastIndexWhere(
      (piece) =>
          piece.start.verse < range.verseEnd ||
          (piece.start.verse == range.verseEnd &&
              (note.rangePartEnd.isEmpty ||
                  piece.start.part.compareTo(note.rangePartEnd) <= 0)),
    );

    if (first != last) {
      return false;
    }
    // Края отрывка — внутри куска; часть стиха, которой в тексте нет, — вне.
    final piece = list[first];
    final starts =
        piece.start.verse < range.verse ||
        (piece.start.verse == range.verse &&
            (note.rangePart.isEmpty ||
                piece.start.part.compareTo(note.rangePart) <= 0));
    final reaches =
        piece.end.verse > range.verseEnd ||
        (piece.end.verse == range.verseEnd &&
            (piece.end.part.isEmpty ||
                piece.end.part.compareTo(note.rangePartEnd) >= 0));

    return starts && reaches;
  }

  for (final note in usfm.notes) {
    if (skipped.notes.contains(note.id)) {
      continue;
    }
    final range = note.range;
    writer.addFootnote(
      offset + note.id,
      number,
      note.chapter,
      note.verse,
      note.kind,
      note.caller,
      writeMarkup(
        _shiftNotes(
          resolveXtLinks(
            note.nodes,
            names,
            book: number,
            chapter: note.chapter,
            exists: exists,
            stats: xt,
          ),
          offset,
        ),
      ),
      range: range == null || inOnePiece(note, range) ? null : range,
    );
  }
}

// Стихи книги, которые не пишутся, их заголовки и номера сносок в тех
// и других.
typedef _Skipped = ({
  Set<UsfmVerse> repeated,
  Set<UsfmVerse> outOfRange,
  Set<UsfmHeading> headings,
  Set<int> notes,
});

// Пропускаемые куски книги: повторные (та же глава, стих и часть, что
// у куска раньше) и с номерами вне границ формата (глава больше
// [maxChapterNumber] или стих больше [maxVerseNumber]); с их заголовками
// и сносками. Куски с разным началом друг друга не повторяют: где конец
// одного заходит на другой, [_verseEnds] отбрасывает конец.
//
// Разбор добавляет заголовки в начале своего куска, поэтому список
// заголовков — подряд идущие заголовки каждого куска по порядку кусков.
// Если между первым куском и повтором ни у одного куска заголовков нет,
// заголовки повтора от заголовков первого не отличить: они остаются над
// первым куском.
_Skipped _skipped(UsfmBook usfm) {
  final repeated = Set<UsfmVerse>.identity();
  final outOfRange = Set<UsfmVerse>.identity();
  final headings = Set<UsfmHeading>.identity();
  final notes = <int>{};
  final seen = <(int, int, String)>{};
  var next = 0;
  for (final verse in usfm.verses) {
    final key = (verse.chapter, verse.verse, verse.part);
    final repeat = !seen.add(key);
    final beyond =
        verse.chapter > maxChapterNumber || verse.verse > maxVerseNumber;
    while (next < usfm.headings.length &&
        (
              usfm.headings[next].chapter,
              usfm.headings[next].verse,
              usfm.headings[next].part,
            ) ==
            key) {
      if (repeat || beyond) {
        headings.add(usfm.headings[next]);
        _collectNotes(usfm.headings[next].nodes, notes);
      }
      next++;
    }
    if (beyond) {
      outOfRange.add(verse);
    } else if (repeat) {
      repeated.add(verse);
    }
    if (repeat || beyond) {
      _collectNotes(verse.nodes, notes);
    }
  }

  return (
    repeated: repeated,
    outOfRange: outOfRange,
    headings: headings,
    notes: notes,
  );
}

// Добавляет в [ids] номера сносок [nodes].
void _collectNotes(List<MarkupNode> nodes, Set<int> ids) {
  for (final node in nodes) {
    switch (node) {
      case FootnoteRef(:final id):
        ids.add(id);
      case StyledSpan(:final children) ||
          TaggedWord(:final children) ||
          GlossedText(:final children) ||
          CrossrefLink(:final children):
        _collectNotes(children, ids);
      case TextRun() ||
          LineBreak() ||
          ParagraphBreak() ||
          TableRow() ||
          TableCell():
        break;
    }
  }
}

// Номера сносок [nodes], сдвинутые на [offset].
List<MarkupNode> _shiftNotes(List<MarkupNode> nodes, int offset) {
  if (offset == 0) {
    return nodes;
  }

  return [
    for (final node in nodes)
      switch (node) {
        FootnoteRef(:final id, :final caller) => FootnoteRef(
          id + offset,
          caller,
        ),
        StyledSpan(:final style, :final children) => StyledSpan(
          style,
          _shiftNotes(children, offset),
        ),
        CrossrefLink(:final target, :final children) => CrossrefLink(
          target,
          _shiftNotes(children, offset),
        ),
        TaggedWord(:final children, :final strong, :final morph) => TaggedWord(
          _shiftNotes(children, offset),
          strong: strong,
          morph: morph,
        ),
        GlossedText(:final children, :final gloss) => GlossedText(
          _shiftNotes(children, offset),
          gloss: gloss,
        ),
        TextRun() ||
        LineBreak() ||
        ParagraphBreak() ||
        TableRow() ||
        TableCell() => node,
      },
  ];
}

// Конец куска: последний стих и его часть.
typedef _End = ({int verse, String part});

// Конец каждого куска книги по правилу FORMAT.md: куски главы идут по
// началам (стих, часть), пустая часть раньше любой буквы, и конец куска
// стоит строго раньше начала следующего. Конец, который заходит на начало
// следующего куска или уходит от своего стиха дальше [maxVerseEndSpan],
// отбрасывается вместе с частью, и кусок пишется в одном стихе; это
// попадает в [warnings]. Куски из [skipped] не пишутся и концы не режут.
Map<UsfmVerse, _End?> _verseEnds(
  UsfmBook usfm,
  _Skipped skipped,
  List<String> warnings,
) {
  bool kept(UsfmVerse verse) =>
      !skipped.repeated.contains(verse) && !skipped.outOfRange.contains(verse);
  final starts = <int, List<_End>>{};
  for (final verse in usfm.verses.where(kept)) {
    starts.putIfAbsent(verse.chapter, () => []).add((
      verse: verse.verse,
      part: verse.part,
    ));
  }
  for (final list in starts.values) {
    list.sort(_compareEnds);
  }
  final ends = Map<UsfmVerse, _End?>.identity();
  for (final verse in usfm.verses) {
    final last = verse.verseEnd;
    if (last == null || last <= verse.verse || !kept(verse)) {
      ends[verse] = null;
      continue;
    }
    final end = (verse: last, part: verse.partEnd);
    final start = (verse: verse.verse, part: verse.part);
    final place =
        '${usfm.code} ${verse.chapter}:${_pieceNumber(start)}'
        '-${_pieceNumber(end)}';
    final next = starts[verse.chapter]!
        .where((other) => _compareEnds(other, start) > 0)
        .firstOrNull;
    if (next != null && _compareEnds(end, next) >= 0) {
      warnings.add(
        '$place: reaches verse ${_pieceNumber(next)}, written as one verse',
      );
      ends[verse] = null;
    } else if (last - verse.verse > maxVerseEndSpan) {
      warnings.add(
        '$place: more than $maxVerseEndSpan verses, written as one verse',
      );
      ends[verse] = null;
    } else {
      ends[verse] = end;
    }
  }

  return ends;
}

// Порядок концов и начал кусков: по стиху, затем по части; пустая часть
// раньше любой буквы.
int _compareEnds(_End a, _End b) {
  final byVerse = a.verse.compareTo(b.verse);

  return byVerse != 0 ? byVerse : a.part.compareTo(b.part);
}

// Номер стиха с частью: `6`, `6b`.
String _pieceNumber(_End end) => '${end.verse}${end.part}';

// Глава → наибольший последний стих её кусков; у куска с концом — стих
// этого конца из [ends]. Куски из [outOfRange] не считаются.
Map<int, int> _lastVerses(
  UsfmBook usfm,
  Map<UsfmVerse, _End?> ends,
  Set<UsfmVerse> outOfRange,
) {
  final lasts = <int, int>{};
  for (final verse in usfm.verses) {
    if (outOfRange.contains(verse)) {
      continue;
    }
    final last = ends[verse]?.verse ?? verse.verse;
    if (last > (lasts[verse.chapter] ?? 0)) {
      lasts[verse.chapter] = last;
    }
  }

  return lasts;
}
