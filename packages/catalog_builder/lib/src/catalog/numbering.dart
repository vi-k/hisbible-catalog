import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';

/// Как приложение читает номера стихов одной книги: схема книги, последние
/// стихи глав и главы, у которых схема своя.
final class BookNumbering {
  /// Создаёт чтение книги.
  const BookNumbering({
    required this.scheme,
    required this.lastVerses,
    this.stored = const {},
    this.read = const {},
    this.starts = const {},
  });

  /// Читает книгу из строки [toString]; другой вид — [FormatException].
  factory BookNumbering.parse(String text) {
    final words = text.split(' ');
    final lastVerses = <int, int>{};
    final stored = <int, VerseScheme>{};
    final read = <int, VerseScheme>{};
    final starts = <int, int>{};
    for (final (chapter, word) in words.indexed.skip(1)) {
      final match = _chapter.firstMatch(word);
      if (match == null) {
        throw FormatException('"$word" is not a chapter');
      }
      if (int.tryParse(match[1]!) case final last?) {
        lastVerses[chapter] = last;
      }
      if (match[2] case final name?) {
        stored[chapter] = read[chapter] = _schemeNamed(name);
      }
      if (match[3] case final name?) {
        read[chapter] = _schemeNamed(name);
      }
      if (match[4] case final start?) {
        starts[chapter] = int.parse(start);
      }
    }

    return BookNumbering(
      scheme: _schemeNamed(words.first),
      lastVerses: lastVerses,
      stored: stored,
      read: read,
      starts: starts,
    );
  }

  static final _chapter = RegExp(
    r'^(\d+|-)(?::([a-z0-9]+))?(?:=([a-z0-9]+))?(?:@(\d+))?$',
  );

  /// Схема книги.
  final VerseScheme scheme;

  /// Глава → её последний стих.
  final Map<int, int> lastVerses;

  /// Главы, чью схему назвал сам файл модуля.
  final Map<int, VerseScheme> stored;

  /// Главы, которые читают не по схеме книги, — и названные файлом,
  /// и поставленные правилами чтения. Главы может и не быть в тексте: схему
  /// пропавшей Дан 5 правила ставят тоже.
  final Map<int, VerseScheme> read;

  /// У книги Од: ода → первый её стих с текстом. По нему правила узнают,
  /// считает ли модуль стихи од с единицы.
  final Map<int, int> starts;

  /// Схема, по которой читают главу [chapter].
  VerseScheme schemeOf(int chapter) => read[chapter] ?? scheme;

  /// Схема книги и главы подряд через пробел: `rso 21 49 100=vul - 30:eng`.
  ///
  /// Число — последний стих главы, `-` — главы нет; `:схема` — её назвал
  /// файл, `=схема` — поставили правила чтения, `@стих` — первый стих
  /// с текстом.
  @override
  String toString() {
    final last = [...lastVerses.keys, ...read.keys].fold(0, math.max);

    return [
      scheme.name,
      for (var chapter = 1; chapter <= last; chapter++)
        [
          '${lastVerses[chapter] ?? '-'}',
          if (stored[chapter] case final own?) ':${own.name}',
          if (read[chapter] case final own? when own != stored[chapter])
            '=${own.name}',
          if (starts[chapter] case final start?) '@$start',
        ].join(),
    ].join(' ');
  }
}

/// Схема по имени из строки книги; незнакомая — [FormatException].
VerseScheme _schemeNamed(String name) =>
    VerseScheme.values.asNameMap()[name] ??
    (throw FormatException('"$name" is not a verse scheme'));

/// Как приложение читает номера стихов одной Библии.
final class Numbering {
  /// Создаёт чтение: книги [books] по коду книги.
  const Numbering(this.books, {this.manasseh = ManassehHome.book});

  /// Читает открытый модуль [bible] так, как его читает приложение.
  factory Numbering.of(BibleModule bible) {
    final lastVerses = bible.lastVerses();

    return Numbering({
      for (final book in bible.books)
        BookCatalog.codeOf(book.number): BookNumbering(
          scheme: book.scheme,
          lastVerses: lastVerses[book.number] ?? const {},
          stored: book.storedChapterSchemes,
          read: book.chapterSchemes,
          starts: book.number == Versification.odesBook
              ? bible.odeStarts()
              : const {},
        ),
    }, manasseh: bible.schemes.manasseh);
  }

  /// Читает файл модуля [path].
  factory Numbering.ofFile(String path) {
    final bible = BibleModule.open(path);
    try {
      return Numbering.of(bible);
    } finally {
      bible.close();
    }
  }

  /// Читает чтение из JSON-значения [toJson]; [what] — чьё оно,
  /// для сообщения. Другой вид — [FormatException].
  factory Numbering.fromJson(Object? json, String what) {
    if (json is! Map<String, Object?>) {
      throw FormatException('$what: the numbering is not an object');
    }
    var manasseh = ManassehHome.book;
    final books = <String, BookNumbering>{};
    for (final MapEntry(:key, :value) in json.entries) {
      try {
        if (value is! String) {
          throw const FormatException('not a string');
        }
        if (key == _manassehKey) {
          manasseh =
              ManassehHome.values.asNameMap()[value] ??
              (throw FormatException('"$value" is not a home'));
        } else if (BookCatalog.numberOfCode(key) == null) {
          throw const FormatException('not a book');
        } else {
          books[key] = BookNumbering.parse(value);
        }
      } on FormatException catch (e) {
        throw FormatException('$what, $key: ${e.message}');
      }
    }

    return Numbering(books, manasseh: manasseh);
  }

  // Ключ строки о месте Молитвы Манассии; коды книг — прописными.
  static const _manassehKey = 'manasseh';

  /// Код книги → её чтение, в порядке модуля.
  final Map<String, BookNumbering> books;

  /// Где стоит Молитва Манассии; [ManassehHome.book] — и у Библии без неё.
  final ManassehHome manasseh;

  /// То же издание, прочитанное сегодняшними правилами: [BookNumbering.read]
  /// и место Молитвы Манассии выводятся из схем файла и длин глав заново.
  Numbering reread() {
    final numbers = {
      for (final code in books.keys) code: BookCatalog.numberOfCode(code)!,
    };
    final lastVerses = {
      for (final MapEntry(:key, :value) in books.entries)
        numbers[key]!: value.lastVerses,
    };
    final read = readingChapterSchemes(
      BookSchemes(
        schemes: {
          for (final MapEntry(:key, :value) in books.entries)
            numbers[key]!: value.scheme,
        },
        chapters: {
          for (final MapEntry(:key, :value) in books.entries)
            if (value.stored.isNotEmpty) numbers[key]!: value.stored,
        },
      ),
      lastVerses,
      odeStarts: {for (final book in books.values) ...book.starts},
    );

    return Numbering({
      for (final MapEntry(:key, :value) in books.entries)
        key: BookNumbering(
          scheme: value.scheme,
          lastVerses: value.lastVerses,
          stored: value.stored,
          read: read[numbers[key]] ?? const {},
          starts: value.starts,
        ),
    }, manasseh: manassehHomeOf(lastVerses));
  }

  /// JSON-значение: код книги → строка [BookNumbering], а у перевода
  /// с Молитвой Манассии внутри 2 Паралипоменон — ещё и её место.
  Map<String, Object?> toJson() => {
    for (final MapEntry(:key, :value) in books.entries) key: '$value',
    if (manasseh != ManassehHome.book) _manassehKey: manasseh.name,
  };

  // Где молитва стоит на деле; `null` — её в тексте нет.
  ManassehHome? get _prayer =>
      manasseh != ManassehHome.book || books.containsKey('MAN')
      ? manasseh
      : null;
}

/// Перемена счёта: главу [chapter] книги [book] читали по [from], теперь —
/// по [to].
///
/// Глава 0 — Молитва Манассии сменила место: схемы тогда `null`, а места —
/// [fromHome] и [toHome].
final class NumberingChange {
  const NumberingChange._({
    required this.book,
    required this.chapter,
    this.from,
    this.to,
    this.fromLast = 0,
    this.toLast = 0,
    this.fromHome,
    this.toHome,
  });

  /// Код книги.
  final String book;

  /// Глава.
  final int chapter;

  /// Прежняя схема главы.
  final VerseScheme? from;

  /// Новая схема главы.
  final VerseScheme? to;

  /// Прежний последний стих главы.
  final int fromLast;

  /// Новый последний стих главы.
  final int toLast;

  /// Прежнее место Молитвы Манассии.
  final ManassehHome? fromHome;

  /// Новое место Молитвы Манассии.
  final ManassehHome? toHome;

  /// К чему перемена ведёт: место и новый счёт. По нему узнают ту же самую
  /// перемену в другой версии.
  Object get target => (book, chapter, to, toHome);
}

/// Главы, которые в [next] считают стихи не так, как в [released], по порядку
/// [next].
///
/// Сверяются главы, которые есть в обоих чтениях: новая книга или глава —
/// не перемена, как и другая длина главы при том же счёте. Схемы с разными
/// именами — один счёт, если на стихах главы они ведут туда же и обратно
/// ([_sameCount]).
List<NumberingChange> numberingChanges(Numbering released, Numbering next) => [
  for (final MapEntry(key: code, value: book) in next.books.entries)
    if (released.books[code] case final old?)
      for (final MapEntry(key: chapter, value: last) in book.lastVerses.entries)
        if (old.lastVerses[chapter] case final oldLast?
            when !_sameCount(
              BookCatalog.numberOfCode(code)!,
              chapter,
              math.max(oldLast, last),
              old.schemeOf(chapter),
              book.schemeOf(chapter),
            ))
          NumberingChange._(
            book: code,
            chapter: chapter,
            from: old.schemeOf(chapter),
            to: book.schemeOf(chapter),
            fromLast: oldLast,
            toLast: last,
          ),
  if ((released._prayer, next._prayer) case (final from?, final to?)
      when from != to)
    NumberingChange._(book: 'MAN', chapter: 0, fromHome: from, toHome: to),
];

// Один ли счёт у схем [a] и [b] на стихах 1–[last] главы: всё, чем
// пользуется приложение, — место в общем счёте, обратный переход из него
// и связи стиха с каждой схемой, туда и обратно. Одного места в общем счёте
// мало: у Иудифи 4 и 1 Цар 20:42 оно то же, а обратно схемы ведут
// на соседние стихи.
bool _sameCount(int book, int chapter, int last, VerseScheme a, VerseScheme b) {
  if (a == b) {
    return true;
  }
  final table = Versification.standard;
  for (var verse = 1; verse <= last; verse++) {
    final ref = VerseRef(book, chapter, verse);
    final place = table.toCanonical(ref, a);
    if (place != table.toCanonical(ref, b) ||
        table.fromCanonical(place, a) != table.fromCanonical(place, b)) {
      return false;
    }
    for (final other in VerseScheme.values) {
      if (table.between(ref, a, other) != table.between(ref, b, other) ||
          table.between(ref, other, a) != table.between(ref, other, b) ||
          !_sameRefs(
            table.versesIn(ref, a, other),
            table.versesIn(ref, b, other),
          ) ||
          !_sameRefs(
            table.versesIn(ref, other, a),
            table.versesIn(ref, other, b),
          )) {
        return false;
      }
    }
  }

  return true;
}

bool _sameRefs(List<VerseRef> a, List<VerseRef> b) =>
    a.length == b.length && a.toSet().containsAll(b);

/// Строки отчёта о том, чем счёт [next] отличается от [released]; счёт
/// один — пусто, хотя бы главы и стали другой длины.
///
/// Главы, где счёт прежний, а стихов стало больше или меньше, названы
/// последней строкой: по длине такой главы узнают издание, и счёт других
/// глав мог смениться из-за неё.
List<String> describeNumbering(Numbering released, Numbering next) {
  final changes = numberingChanges(released, next);
  if (changes.isEmpty) {
    return const [];
  }
  final changed = {for (final change in changes) (change.book, change.chapter)};
  final lengths = [
    for (final MapEntry(key: code, value: book) in next.books.entries)
      for (final MapEntry(key: chapter, value: last) in book.lastVerses.entries)
        if (released.books[code]?.lastVerses[chapter] case final old?
            when old != last && !changed.contains((code, chapter)))
          '$code $chapter: $old → $last',
  ];

  return [
    ...describeChanges(changes),
    if (lengths.isNotEmpty)
      'the same numbering, another number of verses: ${lengths.join(', ')}',
  ];
}

/// Строки отчёта о переменах [changes]: главы одной книги с одной и той же
/// переменой — вместе.
List<String> describeChanges(List<NumberingChange> changes) {
  final groups =
      <(String, VerseScheme?, VerseScheme?), List<NumberingChange>>{};
  for (final change in changes) {
    (groups[(change.book, change.from, change.to)] ??= []).add(change);
  }

  return [
    for (final MapEntry(key: (book, from, to), value: group) in groups.entries)
      switch (group.first) {
        NumberingChange(:final fromHome?, :final toHome?) =>
          'the Prayer of Manasseh moved: ${_homeName(fromHome)} → '
              '${_homeName(toHome)}',
        _ =>
          '$book ${_ranges([for (final change in group) change.chapter])}: '
              '${from!.name} → ${to!.name} (${_lengths(group)})',
      },
  ];
}

String _homeName(ManassehHome home) => switch (home) {
  ManassehHome.book => 'a book of its own',
  ManassehHome.chronicles36 => '2CH 36:24',
  ManassehHome.chronicles37 => '2CH 37',
};

// Главы группы, где стихов стало больше или меньше, — все: ради них человек
// и читает отчёт.
String _lengths(List<NumberingChange> group) {
  final longer = [
    for (final change in group)
      if (change.fromLast != change.toLast) change,
  ];
  if (longer.isEmpty) {
    return 'the same number of verses: the rules changed or another chapter '
        'tells the edition';
  }
  String lengths(NumberingChange change) =>
      '${change.fromLast} → ${change.toLast}';
  final shown = group.length == 1
      ? lengths(longer.single)
      : [for (final change in longer) '${change.chapter}: ${lengths(change)}']
            .join(', ');

  return longer.length == group.length
      ? '$shown verses'
      : '$shown verses, the same number in the others';
}

// Числа [chapters] по возрастанию: `3–9, 11`.
String _ranges(List<int> chapters) {
  final sorted = [...chapters]..sort();
  final parts = <String>[];
  for (var i = 0; i < sorted.length;) {
    var end = i;
    while (end + 1 < sorted.length && sorted[end + 1] == sorted[end] + 1) {
      end++;
    }
    parts.add(end == i ? '${sorted[i]}' : '${sorted[i]}–${sorted[end]}');
    i = end + 1;
  }

  return parts.join(', ');
}

/// Отпечаток перемены от выпущенного чтения [released] (`null` — записи нет)
/// к новому [next]: им подтверждают именно её.
String numberingFingerprint(Numbering? released, Numbering next) => crypto
    .sha256
    .convert(utf8.encode(jsonEncode([released?.toJson(), next.toJson()])))
    .toString()
    .substring(0, 8);
