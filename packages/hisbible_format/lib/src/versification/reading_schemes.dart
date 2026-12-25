import 'package:hisbible_format/src/books/book_catalog.dart';
import 'package:hisbible_format/src/refs/verse_ref.dart';
import 'package:hisbible_format/src/versification/book_schemes.dart';
import 'package:hisbible_format/src/versification/versification.dart';

final int _exodus = BookCatalog.numberOfCode('EXO')!;
final int _numbers = BookCatalog.numberOfCode('NUM')!;
final int _joshua = BookCatalog.numberOfCode('JOS')!;
final int _kings = BookCatalog.numberOfCode('1KI')!;
final int _nehemiah = BookCatalog.numberOfCode('NEH')!;
final int _isaiah = BookCatalog.numberOfCode('ISA')!;
final int _ezekiel = BookCatalog.numberOfCode('EZK')!;
final int _daniel = BookCatalog.numberOfCode('DAN')!;
final int _tobit = BookCatalog.numberOfCode('TOB')!;
final int _firstEsdras = BookCatalog.numberOfCode('1ES')!;
final int _secondEsdras = BookCatalog.numberOfCode('2ES')!;
final int _letter = BookCatalog.numberOfCode('LJE')!;
final int _song = BookCatalog.numberOfCode('S3Y')!;
final int _secondCorinthians = BookCatalog.numberOfCode('2CO')!;

/// Схемы глав, с которыми модуль читают: книга → глава → схема.
///
/// Одна схема на книгу не описывает переводы, где отдельные главы считают
/// стихи иначе, а файлов с `chapter_schemes` о них нет. Такие главы узнают
/// по последним стихам: [stored] — схемы книг и глав из файла, [lastVerses]
/// — книга → глава → последний стих.
///
/// - Дан 5 и 6 по еврейскому счёту (30 и 29 стихов) у Даниила со схемой
///   `rso` или `eng` — `org`;
/// - 3 Ездры 8 у книги со схемой `rso`, которая считает стихи не как
///   Синодальный (глава 10 не из 60 стихов или глава 14 не из 48), — `org`;
/// - Неем 7 у книги со схемой `org`, где в главе 73 стиха вместо 72, — `eng`:
///   еврейский 7:67 разделён на два;
/// - Ис 63 и 64 у книги со схемой `org` или `lxx`, где в главе 64 двенадцать
///   стихов вместо одиннадцати, — `eng`: еврейский 63:19 разделён на два;
/// - 2 Кор 13 из 13 стихов у книги `eng` — `org`, из 14 у прочих — `eng`:
///   у KJV «приветствуют вас все святые» — отдельный стих;
/// - 3 Ездры 14 из 47 стихов у книги `rso` или `lxx` — `vul`, и с ней
///   глава 16 у книги `lxx`: она из 78 стихов, как у Вульгаты;
/// - Тов 10 — по счёту издания: Брентона, где просьба Товии отпустить его —
///   отдельный стих 8 (13 стихов, `eng`), — `greek`, Винокурова (14 стихов
///   у `eng`) — `greekalt`, 13 у `org` и `lxx` — `rso`; Тов 11 из 19 стихов
///   у `org`, где радость в Ниневии — отдельный стих 18, — `greek`;
/// - Дан 3 вместе с песнью: порядок Вульгаты — `vul`, Брентона — `greek`,
///   WEB Catholic — `greekalt`. Песнь отдельной книгой с номерами Даниила,
///   24–90, — `lxx`, а у Септуагинты — `greek` или `greekalt`;
/// - главы Септуагинты, где греческий порядок другой, — `greek`
///   и `greekalt`. Септуагинту выдают последние стихи Исх 37, 38 и 39:
///   21, 27 и 23, в еврейском счёте их 29, 31 и 43;
/// - семь од, чьи стихи посчитаны с единицы, а не номерами источника, —
///   `lxx`. Узнают их не по последним стихам, а по первым с текстом
///   [odeStarts] (ода → стих): Ода 5 — Ис 26:9–20, и стих раньше девятого
///   выдаёт счёт с единицы. Довольно одной такой оды, чтобы так читались все
///   семь, кроме песни, чей первый стих стоит дальше её конца в счёте
///   с единицы и не раньше начала в источнике: у неё номера источника.
///
/// Схема главы из файла сильнее правила, кроме Тов 10 из 14 стихов: `eng`,
/// который у неё назван, их не считает. Главы, которых в модуле нет, схем
/// не получают, кроме Дан 5: без схемы пропавшей главы 5:31 общего счёта
/// не нашёл бы свой текст в 6:1.
Map<int, Map<int, VerseScheme>> readingChapterSchemes(
  BookSchemes stored,
  Map<int, Map<int, int>> lastVerses, {
  Map<int, int> odeStarts = const {},
}) {
  final found = <int, Map<int, VerseScheme>>{
    for (final MapEntry(:key, :value) in stored.chapters.entries)
      key: Map.of(value),
  };
  int? end(int book, int chapter) => lastVerses[book]?[chapter];
  void put(int book, int chapter, VerseScheme? scheme, {bool absent = false}) {
    if (scheme != null &&
        scheme != stored.of(book) &&
        (absent || end(book, chapter) != null)) {
      found.putIfAbsent(book, () => {}).putIfAbsent(chapter, () => scheme);
    }
  }

  if (_hebrewDaniel(
    stored.of(_daniel),
    fifth: end(_daniel, 5),
    sixth: end(_daniel, 6),
  )) {
    put(_daniel, 5, VerseScheme.org, absent: true);
    put(_daniel, 6, VerseScheme.org);
  }
  if (stored.of(_secondEsdras) == VerseScheme.rso &&
      ((end(_secondEsdras, 10) ?? 60) != 60 ||
          (end(_secondEsdras, 14) ?? 48) != 48)) {
    put(_secondEsdras, 8, VerseScheme.org);
  }
  if (stored.of(_nehemiah) == VerseScheme.org && end(_nehemiah, 7) == 73) {
    put(_nehemiah, 7, VerseScheme.eng);
  }
  if (const {VerseScheme.org, VerseScheme.lxx}.contains(stored.of(_isaiah)) &&
      end(_isaiah, 64) == 12) {
    put(_isaiah, 63, VerseScheme.eng);
    put(_isaiah, 64, VerseScheme.eng);
  }
  final septuagint =
      (end(_exodus, 37), end(_exodus, 38), end(_exodus, 39)) == (21, 27, 23);
  if (septuagint) {
    _greekChapters(stored, end, put);
  }
  switch ((stored.of(_secondCorinthians), end(_secondCorinthians, 13))) {
    case (VerseScheme.eng, 13):
      put(_secondCorinthians, 13, VerseScheme.org);
    case (_, 14):
      put(_secondCorinthians, 13, VerseScheme.eng);
  }
  if (end(_secondEsdras, 14) == 47) {
    final scheme = stored.of(_secondEsdras);
    if (scheme == VerseScheme.rso || scheme == VerseScheme.lxx) {
      put(_secondEsdras, 14, VerseScheme.vul);
    }
    if (scheme == VerseScheme.lxx && end(_secondEsdras, 16) == 78) {
      put(_secondEsdras, 16, VerseScheme.vul);
    }
  }
  put(_tobit, 10, switch ((stored.of(_tobit), end(_tobit, 10))) {
    (VerseScheme.eng, 13) => VerseScheme.greek,
    (VerseScheme.org || VerseScheme.lxx, 13) => VerseScheme.rso,
    _ => null,
  });
  if (stored.ofChapter(_tobit, 10) == VerseScheme.eng &&
      end(_tobit, 10) == 14) {
    found.putIfAbsent(_tobit, () => {})[10] = VerseScheme.greekalt;
  }
  if (stored.of(_tobit) == VerseScheme.org && end(_tobit, 11) == 19) {
    put(_tobit, 11, VerseScheme.greek);
  }
  _songChapters(stored, end, put, septuagint: septuagint);
  if (_songStarts.entries.any(
    (song) => (odeStarts[song.key] ?? song.value) < song.value,
  )) {
    final ends = Versification.standard.lastVerses(
      VerseScheme.lxx,
      Versification.odesBook,
    );
    for (final MapEntry(key: ode, value: source) in _songStarts.entries) {
      // Песнь, чей первый стих стоит за концом счёта с единицы и не раньше
      // её начала в источнике, держит номера источника, как бы ни считались
      // соседние.
      final start = odeStarts[ode] ?? 1;
      if (start <= ends[ode]! || start < source) {
        put(Versification.odesBook, ode, VerseScheme.lxx);
      }
    }
  }

  return {
    for (final MapEntry(key: book, value: chapters) in found.entries)
      book: {
        for (final chapter in chapters.keys.toList()..sort())
          chapter: chapters[chapter]!,
      },
  };
}

// Оды, которые у источника начинаются не с первого стиха: ода → её первый
// стих в канонической схеме. У остальных од оба счёта совпадают.
final Map<int, int> _songStarts = {
  for (final ode
      in Versification.standard
          .lastVerses(VerseScheme.eng, Versification.odesBook)
          .keys)
    if (Versification.standard.toCanonical(
          VerseRef(Versification.odesBook, ode, 1),
          VerseScheme.lxx,
        )
        case VerseRef(:final verse) when verse > 1)
      ode: verse,
};

// Считает ли Даниил схемы [scheme] главы 5 и 6 по-еврейски: 5:31 общего
// счёта — 6:1. [fifth] и [sixth] — последние стихи этих глав, `null` —
// главы нет.
bool _hebrewDaniel(
  VerseScheme scheme, {
  required int? fifth,
  required int? sixth,
}) => switch (scheme) {
  VerseScheme.eng => sixth == 29 && (fifth == null || fifth == 30),
  // Оборванная или пропавшая глава 6 о счёте не говорит — говорит пятая:
  // у Синодального в ней 31 стих. У `eng` пары такого файла и так верны.
  VerseScheme.rso =>
    sixth == 29 && (fifth == null || fifth == 30) ||
        fifth == 30 && (sixth == null || sixth < 28),
  _ => false,
};

// Песнь трёх отроков в Дан 3 и отдельной книгой: порядок её стихов у изданий
// свой. [septuagint] — модуль держит греческий порядок Исхода.
void _songChapters(
  BookSchemes stored,
  int? Function(int book, int chapter) end,
  void Function(int book, int chapter, VerseScheme? scheme) put, {
  required bool septuagint,
}) {
  final daniel = (end(_daniel, 5), end(_daniel, 6));
  put(_daniel, 3, switch ((stored.of(_daniel), end(_daniel, 3))) {
    (VerseScheme.org, 97) when septuagint => VerseScheme.greek,
    (VerseScheme.org, final last?) when last > 97 => VerseScheme.vul,
    (VerseScheme.rso, final last?) when last >= 97 && daniel == (30, 29) =>
      VerseScheme.vul,
    // У Синодального в главе ровно сто стихов.
    (VerseScheme.rso, 97) when daniel == (31, 28) => VerseScheme.greekalt,
    _ => null,
  });
  final last = end(_song, 1);
  if (last != null && last >= 90) {
    put(_song, 1, VerseScheme.lxx);
  } else if (last == 67 && septuagint && stored.of(_song) != VerseScheme.vul) {
    // LXX2012, где 3 Цар 7 переставлена в еврейский порядок, источники и моря
    // песни тоже ставит, как у KJV.
    put(_song, 1, switch (end(_kings, 7)) {
      49 || 50 => VerseScheme.greek,
      51 => VerseScheme.greekalt,
      _ => null,
    });
  }
}

// Главы Септуагинты с другим порядком: [end] — последний стих главы, [put]
// ставит главе схему.
void _greekChapters(
  BookSchemes stored,
  int? Function(int book, int chapter) end,
  void Function(int book, int chapter, VerseScheme? scheme) put,
) {
  const greek = VerseScheme.greek;
  const greekalt = VerseScheme.greekalt;

  for (final (book, chapter, byEnd) in [
    (_exodus, 36, const {38: greek, 40: greekalt}),
    (_exodus, 37, const {21: greek}),
    (_exodus, 38, const {27: greek}),
    (_exodus, 40, const {38: greek, 32: greekalt}),
    (_ezekiel, 7, const {27: greek}),
  ]) {
    put(book, chapter, byEnd[end(book, chapter)]);
  }
  // У Винокурова в Исх 39 тоже 23 стиха, но счёт свой: 39:4 вмещает и пятый
  // стих Брентона. Его выдают Исх 36 из 38 стихов и Нав 24 из 34.
  put(
    _exodus,
    39,
    end(_exodus, 36) == 38 && end(_joshua, 24) == 34 ? greekalt : greek,
  );
  // Числа `eng` рядом с греческим Исходом — обычный перевод, собранный
  // с ним в один архив: у Септуагинты такой схемы Чисел нет.
  if (stored.of(_numbers) != VerseScheme.eng) {
    put(_numbers, 1, const {54: greek}[end(_numbers, 1)]);
    if (end(_numbers, 26) == 65) {
      put(_numbers, 26, greek);
      // Еврейский 25:19 — начало 26:1.
      put(_numbers, 25, const {18: greek}[end(_numbers, 25)]);
    }
  }
  // LXX2012 переставил 3 Цар 7 в еврейский порядок (51 стих), и с ней —
  // 3 Цар 11 и Нав 24, хотя длины их те же, что у греческих.
  if (const {49, 50}.contains(end(_kings, 7))) {
    put(_kings, 7, greek);
    put(_kings, 11, const {43: greek, 44: greekalt}[end(_kings, 11)]);
    put(_joshua, 24, const {33: greek, 34: greek}[end(_joshua, 24)]);
  }
  // Главы о Навуфее и о войне с сирийцами переставлены только вместе.
  if ((end(_kings, 20), end(_kings, 21)) case (29, 43)) {
    put(_kings, 20, greek);
    put(_kings, 21, greek);
  }
  // Счёт издания Ральфса в неканонических книгах выдаёт Тов 5:23; там,
  // где в главе 22 стиха, верна схема `lxx`.
  if (end(_tobit, 5) == 23) {
    put(_tobit, 7, const {17: greek}[end(_tobit, 7)]);
    put(_firstEsdras, 2, const {26: greek}[end(_firstEsdras, 2)]);
    put(_letter, 1, const {72: greek}[end(_letter, 1)]);
  }
}
