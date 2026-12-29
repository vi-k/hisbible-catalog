import 'package:hisbible_format/src/books/book_catalog.dart';
import 'package:hisbible_format/src/refs/verse_ref.dart';
import 'package:hisbible_format/src/versification/book_schemes.dart';
import 'package:hisbible_format/src/versification/versification.dart';

final int _psalms = BookCatalog.numberOfCode('PSA')!;
final int _proverbs = BookCatalog.numberOfCode('PRO')!;
final int _malachi = BookCatalog.numberOfCode('MAL')!;
final int _firstThessalonians = BookCatalog.numberOfCode('1TH')!;
final int _secondThessalonians = BookCatalog.numberOfCode('2TH')!;
final int _esther = BookCatalog.numberOfCode('EST')!;
final int _sirach = BookCatalog.numberOfCode('SIR')!;
final int _judith = BookCatalog.numberOfCode('JDT')!;
final int _baruch = BookCatalog.numberOfCode('BAR')!;
final int _genesis = BookCatalog.numberOfCode('GEN')!;
final int _exodus = BookCatalog.numberOfCode('EXO')!;
final int _numbers = BookCatalog.numberOfCode('NUM')!;
final int _firstSamuel = BookCatalog.numberOfCode('1SA')!;
final int _joshua = BookCatalog.numberOfCode('JOS')!;
final int _kings = BookCatalog.numberOfCode('1KI')!;
final int _nehemiah = BookCatalog.numberOfCode('NEH')!;
final int _isaiah = BookCatalog.numberOfCode('ISA')!;
final int _ezekiel = BookCatalog.numberOfCode('EZK')!;
final int _haggai = BookCatalog.numberOfCode('HAG')!;
final int _hosea = BookCatalog.numberOfCode('HOS')!;
final int _daniel = BookCatalog.numberOfCode('DAN')!;
final int _tobit = BookCatalog.numberOfCode('TOB')!;
final int _firstEsdras = BookCatalog.numberOfCode('1ES')!;
final int _secondEsdras = BookCatalog.numberOfCode('2ES')!;
final int _letter = BookCatalog.numberOfCode('LJE')!;
final int _song = BookCatalog.numberOfCode('S3Y')!;
final int _bel = BookCatalog.numberOfCode('BEL')!;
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
///   у `eng`) и хорватского (14 у `org`, где и Тов 11 из 19) — `greekalt`,
///   13 у `org` и `lxx` — `rso`; Тов 11 из 19 стихов у `org`, где радость
///   в Ниневии — отдельный стих 18, — `engalt2`, а у Crampon — `greek`;
/// - Дан 3 вместе с песнью: порядок Вульгаты — `vul`, Брентона — `greek`,
///   WEB Catholic — `greekalt`. Песнь отдельной книгой с номерами Даниила,
///   24–90, — `lxx`, а у Септуагинты — `greek` или `greekalt`. Из 68 стихов
///   у KJV источники стоят раньше морей, а у RV, хули и других — наоборот:
///   `engalt`;
/// - главы Септуагинты, где греческий порядок другой, — `greek`
///   и `greekalt`. Септуагинту выдают последние стихи Исх 37, 38 и 39:
///   21, 27 и 23, в еврейском счёте их 29, 31 и 43;
/// - среди изданий Септуагинты Брентона выдаёт Сир 30 из 40 стихов
///   (а обновлённого — ещё и Притч 30 из 33: в греческом этой главы нет),
///   LXX2012 — 3 Цар 7 из 51, греческую из каталога — Нав 8 из 29 вместе
///   с Нав 9 из 33, Винокурова — Исх 36 из 38 вместе с Нав 24 из 34;
/// - Ис 8 — по тому, где у издания «но не всегда будет мрак там, где теперь
///   он сгустел»: у Винокурова это свой стих 23 — `greekalt`, а у LXX2012,
///   Вульгаты и Уиклифа — конец стиха 22, как у Синодального, — `rsc`, хотя
///   книга записана счётом `eng`, где это начало 9:1;
/// - Вульгату выдаёт Сир 24 из 47 стихов; главы её счёта у переводов,
///   записанных иначе, узнают по длине;
/// - нидерландские переводы со счётом Statenvertaling выдают Исх 5 из 24
///   стихов вместе с Исх 6 из 29: у них свои Исх 5 и 6, Неем 7 и 8, Иов 39–41,
///   Ос 1 и 2, Ин 1 и Рим 7. Неканонические книги OpenVertaling и OpenWoord —
///   их выдаёт ещё и Товит 5 из 29 стихов — `dutch`;
/// - Crampon выдают Сир 35 из 26 стихов и Сир 36 из 28 у книги `eng`,
///   нидерландскую Библию 1939 года — Сир 16 из 31 и Сир 22 из 27 у книги
///   `org`: у обоих несколько глав неканонических книг — свои;
/// - прочие главы, где перевод считает не так, как его книга, — поимённо
///   и по длине ([_byLength]); главы той же длины, что у других, но
///   с другими границами стихов, — `engalt`, а где она занята, — `engalt2`;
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
    _editionChapters(end, put);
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
  // Счёт издания Ральфса, у Винокурова: «и перестала плакать» — стих 5:23,
  // «отпусти меня» — 10:8, отъезд — 10:14, а путь к Ниневии — 11:1, как
  // у хорватского перевода.
  // Схема `eng` в файле у глав 10 и 11 — только за их длину.
  if (stored.of(_tobit) == VerseScheme.lxx &&
      (end(_tobit, 5), end(_tobit, 10), end(_tobit, 11)) == (23, 14, 19)) {
    found.putIfAbsent(_tobit, () => {}).addAll(const {
      5: VerseScheme.org,
      10: VerseScheme.greekalt,
      11: VerseScheme.engalt2,
    });
  }
  _vulgateChapters(stored, end, put);
  _ownChapters(stored, end, put);
  // После глав Crampon: его Тов 10 и 11 той же длины, а делят стихи иначе.
  if (stored.of(_tobit) == VerseScheme.org &&
      end(_tobit, 11) == 19 &&
      found[_tobit]?[11] == null) {
    put(_tobit, 11, VerseScheme.engalt2);
    if (end(_tobit, 10) == 14) {
      put(_tobit, 10, VerseScheme.greekalt);
    }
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

// Стоят ли в песни из 68 стихов моря раньше источников. KJV узнают по 3 Ездры
// 7 из 70 стихов: у RV в ней 140. Прочие держат Послание Иеремии своей книгой,
// а не шестой главой Варуха.
bool _seasFirst(int? Function(int book, int chapter) end) =>
    switch (end(_secondEsdras, 7)) {
      70 => false,
      140 => true,
      _ => end(_letter, 1) == 73,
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
  // И Вил у WEB Catholic делит стихи, как KJV, а не как Синодальный.
  if ((stored.of(_daniel), end(_daniel, 3), end(_daniel, 14)) ==
          (VerseScheme.rso, 97, 42) &&
      daniel == (31, 28)) {
    put(_daniel, 14, VerseScheme.engalt);
  }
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
  } else if (last == 68 && stored.of(_tobit) == VerseScheme.vul) {
    // Уиклиф переводил с Вульгаты: порядок стихов песни — её.
    put(_song, 1, VerseScheme.rsc);
    // И конец Ис 8 — её.
    put(_isaiah, 8, const {22: VerseScheme.rsc}[end(_isaiah, 8)]);
    // Эти главы той же длины, что у KJV, а стихи в них делятся, как у неё.
    if (stored.of(_sirach) == VerseScheme.eng) {
      for (final (chapter, last) in const [
        (14, 27),
        (17, 32),
        (20, 32),
        (23, 28),
      ]) {
        if (end(_sirach, chapter) == last) {
          put(_sirach, chapter, VerseScheme.rsc);
        }
      }
      if (end(_sirach, 32) == 24) {
        put(_sirach, 32, VerseScheme.engalt);
      }
      if (end(_sirach, 33) == 31) {
        put(_sirach, 33, VerseScheme.engalt2);
      }
    }
  } else if (last == 68 &&
      stored.of(_song) == VerseScheme.eng &&
      _seasFirst(end)) {
    put(_song, 1, VerseScheme.engalt);
  }
}

// Главы, чью нумерацию выдаёт длина: книга, глава, последний стих, схемы
// книги, схема главы. Каждая строка — издание, прочитанное рядом с KJV:
// длина чужой схемы сама по себе о счёте не говорит.
const _byLength = <(String, int, int, Set<VerseScheme>, VerseScheme)>[
  ('EXO', 22, 31, {VerseScheme.lxx}, VerseScheme.eng),
  ('EXO', 40, 36, {VerseScheme.eng}, VerseScheme.vul),
  ('LEV', 14, 57, {VerseScheme.rsc}, VerseScheme.eng),
  ('NUM', 12, 16, {VerseScheme.rsc}, VerseScheme.eng),
  ('NUM', 17, 28, {VerseScheme.rsc}, VerseScheme.org),
  ('DEU', 5, 30, {VerseScheme.org}, VerseScheme.greek),
  ('DEU', 29, 29, {VerseScheme.org, VerseScheme.lxx}, VerseScheme.eng),
  ('JOS', 21, 43, {VerseScheme.eng}, VerseScheme.vul),
  ('JDG', 5, 32, {VerseScheme.eng}, VerseScheme.vul),
  ('1SA', 21, 15, {VerseScheme.org}, VerseScheme.eng),
  // 21:1 — конец 20:42, а 21:3 вмещает два стиха.
  ('1SA', 21, 15, {VerseScheme.lxx}, VerseScheme.greek),
  ('1KI', 22, 54, {VerseScheme.eng}, VerseScheme.org),
  ('1CH', 12, 40, {VerseScheme.org}, VerseScheme.eng),
  ('NEH', 3, 37, {VerseScheme.eng}, VerseScheme.org),
  ('NEH', 4, 17, {VerseScheme.eng}, VerseScheme.org),
  ('JOB', 16, 23, {VerseScheme.rsc}, VerseScheme.vul),
  ('JOB', 41, 25, {VerseScheme.rsc}, VerseScheme.vul),
  // Конец псалма у греческой Септуагинты каталога — свой стих, 2:13.
  ('PSA', 2, 13, {VerseScheme.lxx}, VerseScheme.vul),
  // Стих 11 Клементина держит в десятом, а Douay-Rheims — порознь.
  ('PSA', 15, 11, {VerseScheme.vul}, VerseScheme.lxx),
  ('PSA', 101, 9, {VerseScheme.org}, VerseScheme.greek),
  ('SNG', 5, 17, {VerseScheme.eng}, VerseScheme.vul),
  ('SNG', 6, 12, {VerseScheme.eng}, VerseScheme.vul),
  // Притч 18 Септуагинты: 18:8 в ней — «ленивцев повергает страх».
  ('PRO', 18, 22, {VerseScheme.eng, VerseScheme.rsc}, VerseScheme.lxx),
  ('JER', 9, 26, {VerseScheme.lxx}, VerseScheme.eng),
  ('JER', 37, 20, {VerseScheme.eng}, VerseScheme.vul),
  ('EZK', 21, 37, {VerseScheme.eng}, VerseScheme.org),
  ('DAN', 4, 37, {VerseScheme.org, VerseScheme.rso}, VerseScheme.eng),
  ('DAN', 13, 64, {VerseScheme.org}, VerseScheme.rso),
  ('DAN', 14, 42, {VerseScheme.org}, VerseScheme.rso),
  ('AMO', 6, 15, {VerseScheme.eng}, VerseScheme.vul),
  ('JON', 2, 11, {VerseScheme.vul}, VerseScheme.org),
  ('MIC', 5, 14, {VerseScheme.eng}, VerseScheme.vul),
  ('HAG', 2, 24, {VerseScheme.eng}, VerseScheme.vul),
  ('MAL', 3, 24, {VerseScheme.eng}, VerseScheme.org),
  ('2ES', 7, 70, {VerseScheme.eng}, VerseScheme.rso),
  ('2ES', 10, 60, {VerseScheme.lxx}, VerseScheme.rso),
  // Семья WEB: «на какой дороге будешь искать его» — свой стих.
  ('SIR', 33, 33, {VerseScheme.eng}, VerseScheme.engalt),
  ('SIR', 35, 26, {VerseScheme.eng}, VerseScheme.vul),
  ('SIR', 36, 28, {VerseScheme.eng}, VerseScheme.vul),
  ('SIR', 41, 24, {VerseScheme.org, VerseScheme.lxx}, VerseScheme.eng),
  ('SIR', 41, 27, {VerseScheme.org, VerseScheme.lxx}, VerseScheme.greekalt),
  ('BAR', 6, 72, {VerseScheme.org}, VerseScheme.vul),
  ('MAT', 17, 26, {VerseScheme.eng}, VerseScheme.vul),
  ('JHN', 6, 72, {VerseScheme.eng}, VerseScheme.vul),
];

// Главы счёта Statenvertaling: книга, глава, последний стих, схема.
const _dutch = <(String, int, int, VerseScheme)>[
  ('EXO', 5, 24, VerseScheme.greek),
  ('EXO', 6, 29, VerseScheme.greek),
  // Счёт у неё обычный, но её последний стих кончается в 8:1.
  ('NEH', 7, 73, VerseScheme.greekalt),
  // NBG 1951 считает эту главу по-еврейски.
  ('NEH', 7, 72, VerseScheme.org),
  ('NEH', 8, 19, VerseScheme.greekalt),
  ('JOB', 39, 38, VerseScheme.greek),
  ('JOB', 40, 28, VerseScheme.vul),
  ('JOB', 41, 25, VerseScheme.vul),
  ('HOS', 1, 12, VerseScheme.greek),
  ('HOS', 2, 22, VerseScheme.greek),
  ('JHN', 1, 52, VerseScheme.greek),
  ('ROM', 7, 26, VerseScheme.greek),
];

// Неканонические книги, у которых есть главы схемы `dutch`.
final List<int> _dutchBooks = [
  for (final code in const [
    'TOB', 'JDT', 'ESG', 'WIS', 'SIR', 'BAR', 'S3Y', 'BEL', //
    '1MA', '3MA', '1ES', '2ES', 'MAN',
  ])
    BookCatalog.numberOfCode(code)!,
];

// Прочие неканонические главы OpenVertaling и OpenWoord: их счёт — тот же,
// что у схемы, названной в строке.
const _dutchDeutero = <(String, int, int, VerseScheme)>[
  ('WIS', 5, 24, VerseScheme.vul),
  ('WIS', 6, 25, VerseScheme.eng),
  ('WIS', 9, 19, VerseScheme.vul),
  ('WIS', 12, 27, VerseScheme.eng),
  ('SIR', 48, 28, VerseScheme.vul),
  ('SIR', 49, 19, VerseScheme.vul),
  ('1MA', 12, 54, VerseScheme.vul),
  ('1MA', 13, 54, VerseScheme.vul),
  ('2MA', 12, 46, VerseScheme.vul),
  ('2MA', 15, 40, VerseScheme.vul),
  ('1ES', 4, 63, VerseScheme.eng),
];

// Главы Crampon: у него в Сирахе свои и те главы, чья длина обычная.
const _crampon = <(String, int, int, VerseScheme)>[
  // «Пойдём и возвратимся» — свой стих, как у Вульгаты.
  ('HOS', 6, 11, VerseScheme.vul),
  // Глава той же длины, что у KJV, а стихи 14 и 15 — один.
  ('MAT', 17, 27, VerseScheme.vul),
  ('DAN', 14, 42, VerseScheme.greekalt),
  ('TOB', 5, 22, VerseScheme.greekalt),
  ('TOB', 6, 19, VerseScheme.greekalt),
  ('TOB', 8, 21, VerseScheme.eng),
  // Счёт Синайского списка, как и у перевода на ши.
  ('TOB', 9, 6, VerseScheme.greekalt),
  ('TOB', 11, 19, VerseScheme.greek),
  // И Товит 12 и 13 по нему же, как у хули.
  ('TOB', 12, 22, VerseScheme.engalt),
  ('TOB', 13, 17, VerseScheme.engalt),
  ('TOB', 14, 15, VerseScheme.greekalt),
  ('1MA', 12, 54, VerseScheme.vul),
  ('2MA', 12, 46, VerseScheme.vul),
  ('SIR', 3, 29, VerseScheme.greek),
  ('SIR', 10, 30, VerseScheme.greek),
  ('SIR', 11, 32, VerseScheme.greek),
  ('SIR', 13, 25, VerseScheme.greek),
  ('SIR', 16, 28, VerseScheme.greek),
  ('SIR', 17, 27, VerseScheme.greek),
  ('SIR', 18, 32, VerseScheme.greek),
  ('SIR', 19, 27, VerseScheme.greek),
  ('SIR', 20, 30, VerseScheme.greek),
  ('SIR', 22, 25, VerseScheme.greek),
  ('SIR', 24, 32, VerseScheme.greek),
  ('SIR', 25, 25, VerseScheme.greek),
  ('SIR', 26, 20, VerseScheme.greek),
  ('SIR', 29, 28, VerseScheme.greek),
  ('SIR', 32, 23, VerseScheme.greekalt),
  ('SIR', 33, 31, VerseScheme.greekalt),
  ('SIR', 35, 26, VerseScheme.greekalt),
  ('SIR', 42, 25, VerseScheme.greek),
  ('SIR', 50, 29, VerseScheme.greek),
];

// Главы нидерландской Библии 1939 года.
const _dutch1939 = <(String, int, int, VerseScheme)>[
  ('TOB', 7, 20, VerseScheme.engalt),
  ('WIS', 16, 29, VerseScheme.engalt),
  ('SIR', 12, 18, VerseScheme.engalt),
  // 16:29 — конец KJV 16:28, а стихов 22:7–8 в ней нет, и под номерами 9–10 —
  // KJV 7–8, как у Брентона.
  ('SIR', 16, 31, VerseScheme.greekalt),
  ('SIR', 22, 27, VerseScheme.greekalt),
  ('SIR', 23, 27, VerseScheme.engalt),
  ('SIR', 41, 27, VerseScheme.engalt),
  ('SIR', 45, 26, VerseScheme.engalt),
  ('SIR', 47, 25, VerseScheme.engalt),
  ('2MA', 8, 36, VerseScheme.engalt),
];

// Главы [_byLength] и те, кому одной своей длины мало.
void _ownChapters(
  BookSchemes stored,
  int? Function(int book, int chapter) end,
  void Function(int book, int chapter, VerseScheme? scheme) put,
) {
  // Главы издания, которое уже узнали: ставит те, чья длина та же.
  void all(List<(String, int, int, VerseScheme)> chapters) {
    for (final (code, chapter, last, scheme) in chapters) {
      final book = BookCatalog.numberOfCode(code)!;
      if (end(book, chapter) == last) {
        put(book, chapter, scheme);
      }
    }
  }

  // Сир 29:16–18 делят, как Crampon: грешник и неблагодарный — один стих,
  // а «разорило многих» и «изгнало из домов» — два. У KJV наоборот.
  void surety() {
    if (end(_sirach, 29) == 28) {
      put(_sirach, 29, VerseScheme.greek);
    }
  }

  // Издания — прежде глав, которые узнают по одной длине: счёт у них свой.
  if (stored.of(_sirach) == VerseScheme.eng &&
      (end(_sirach, 35), end(_sirach, 36)) == (26, 28)) {
    all(_crampon);
  }
  // Хорватский и перевод на ши: Варух 6 той же длины, что у Вульгаты, а стихи
  // делит, как греческий. Издание выдаёт Иудифь: у Вульгаты в её главе 5
  // 29 стихов.
  if (stored.of(_baruch) == VerseScheme.org &&
      (end(_baruch, 6), end(_judith, 5)) == (72, 24)) {
    put(_baruch, 6, VerseScheme.greek);
  }
  // Хорватский: надписание этих псалмов — один стих, а не два.
  if (stored.of(_psalms) == VerseScheme.org &&
      (end(_psalms, 51), end(_psalms, 52), end(_psalms, 54)) == (20, 10, 8) &&
      end(_psalms, 60) == 13) {
    for (final psalm in const [51, 52, 54, 60]) {
      put(_psalms, psalm, VerseScheme.greek);
    }
    // В Виле у него 14:11 вмещает два стиха, а 14:14 — конец прежнего.
    if (end(_daniel, 14) == 42) {
      put(_daniel, 14, VerseScheme.lxx);
    }
    // И Товит 13 у него по счёту Ральфса.
    if (end(_tobit, 13) == 18) {
      put(_tobit, 13, VerseScheme.greekalt);
    }
    // А Сирах 32 — той же длины, что у Crampon, и делит стихи, как он.
    if (end(_sirach, 32) == 23) {
      put(_sirach, 32, VerseScheme.greekalt);
    }
    // Сир 22:7–8 KJV стоят у него после 9–10.
    if (end(_sirach, 22) == 27) {
      put(_sirach, 22, VerseScheme.greekalt);
    }
    surety();
  }
  // Хули и ток-писин: в Тов 5 плач Анны кончается в стихе 21, а в Тов 9 дни
  // отец считает раньше клятвы Рагуила. Два стиха KJV в одном, Сир 23:16, они
  // не делят, хотя книга и записана греческим счётом.
  if (stored.of(_tobit) == VerseScheme.eng &&
      (end(_tobit, 5), end(_tobit, 9)) == (21, 6)) {
    put(_tobit, 5, VerseScheme.greek);
    put(_tobit, 9, VerseScheme.greek);
    if (end(_sirach, 23) == 27) {
      put(_sirach, 23, VerseScheme.eng);
    }
    // Вил той же длины, что у KJV, а стихи делит, как хорватский.
    if (end(_bel, 1) == 42) {
      put(_bel, 1, VerseScheme.engalt);
    }
    surety();
    // Товит 11–14 — по Синайскому списку.
    for (var chapter = 11; chapter <= 14; chapter++) {
      put(_tobit, chapter, VerseScheme.engalt);
    }
    // Сир 33 у хули делит KJV 19 и 31 и держит в одном стихе 22 и 23.
    if (end(_sirach, 33) == 32) {
      put(_sirach, 33, VerseScheme.rsc);
    }
  }
  // Нидерландская Библия 1939 года.
  if (stored.of(_sirach) == VerseScheme.org &&
      (end(_sirach, 16), end(_sirach, 22)) == (31, 27)) {
    all(_dutch1939);
    if (stored.of(_baruch) == VerseScheme.eng && end(_baruch, 6) == 73) {
      put(_baruch, 6, VerseScheme.engalt);
    }
    surety();
  }
  // Семья WEB: KJV 17:9–10 у неё — один стих, 17:10, как в греческом.
  if (stored.of(_sirach) == VerseScheme.eng &&
      (end(_sirach, 17), end(_sirach, 33)) == (32, 33)) {
    put(_sirach, 17, VerseScheme.org);
  }
  for (final (code, chapter, last, from, scheme) in _byLength) {
    final book = BookCatalog.numberOfCode(code)!;
    if (end(book, chapter) == last && from.contains(stored.of(book))) {
      put(book, chapter, scheme);
    }
  }
  // Глава 21 по счёту KJV — и конец главы 20 тоже: «и встал Давид» в ней.
  if (stored.of(_firstSamuel) == VerseScheme.org &&
      (end(_firstSamuel, 20), end(_firstSamuel, 21)) == (42, 15)) {
    put(_firstSamuel, 20, VerseScheme.eng);
  }
  // Нидерландские переводы со счётом Statenvertaling. Их выдаёт Исход:
  // еврейский 6:1 стоит последним стихом главы 5. Одной длины главы мало:
  // в Ин 1 и у амхарского 52 стиха, а делит он её иначе.
  if ((end(_exodus, 5), end(_exodus, 6)) case (24, 29)) {
    all(_dutch);
    if (end(_tobit, 5) == 29) {
      all(_dutchDeutero);
      for (final book in _dutchBooks) {
        final ends = Versification.standard.lastVerses(VerseScheme.dutch, book);
        for (final MapEntry(key: chapter, value: last) in ends.entries) {
          if (end(book, chapter) == last) {
            put(book, chapter, VerseScheme.dutch);
          }
        }
      }
    }
  }
  // Перевод на ши: Тов 11 той же длины, что у Синодального. От него
  // отличает Малахия, у которого три главы.
  if (stored.of(_tobit) == VerseScheme.rso &&
      (end(_tobit, 11), end(_malachi, 3)) == (18, 24)) {
    put(_tobit, 11, VerseScheme.greekalt);
    // Рафаил послан в 3:17, как у KJV, а не в 3:16.
    put(_tobit, 3, VerseScheme.eng);
    // «И перестала она плакать» — первый стих главы 6, а последний —
    // «Товия полюбил её».
    if (end(_tobit, 6) == 19) {
      put(_tobit, 6, VerseScheme.greekalt);
    }
    if (end(_tobit, 8) == 21) {
      put(_tobit, 8, VerseScheme.greek);
    }
    // Товит 12 и 13 — как у хули и Crampon.
    for (final (chapter, last) in const [(12, 21), (13, 17)]) {
      if (end(_tobit, chapter) == last) {
        put(_tobit, chapter, VerseScheme.engalt);
      }
    }
    // «Занять горные проходы» — ещё в Иудифь 4:6.
    if (stored.of(_judith) == VerseScheme.org && end(_judith, 4) == 15) {
      put(_judith, 4, VerseScheme.engalt);
    }
    // Главы 9 и 14 — по Синайскому списку, как у Crampon.
    for (final (chapter, last) in const [(9, 6), (14, 15)]) {
      if (end(_tobit, chapter) == last) {
        put(_tobit, chapter, VerseScheme.greekalt);
      }
    }
  }
  // Перевод на ши: первые два стиха о Виле — один.
  if (stored.of(_daniel) == VerseScheme.org &&
      (end(_daniel, 13), end(_daniel, 14)) == (64, 41)) {
    put(_daniel, 14, VerseScheme.greek);
    // И Сир 22:7–8 KJV — после 9–10.
    if (end(_sirach, 22) == 27) {
      put(_sirach, 22, VerseScheme.greekalt);
    }
    surety();
  }
}

// Главы по счёту Вульгаты: у неё самой — там, где Клементина и Douay-Rheims
// разошлись, у прочих — там, где книга записана другой схемой.
void _vulgateChapters(
  BookSchemes stored,
  int? Function(int book, int chapter) end,
  void Function(int book, int chapter, VerseScheme? scheme) put,
) {
  const vul = VerseScheme.vul;

  if (end(_sirach, 24) == 47) {
    put(_exodus, 39, const {43: vul}[end(_exodus, 39)]);
    put(_daniel, 3, const {100: vul}[end(_daniel, 3)]);
    // Ос 6 начинается у неё, как в Синодальном, но первый стих разделён.
    put(_hosea, 6, const {11: vul}[end(_hosea, 6)]);
    // «Non poterit avolare de angustia sua» — конец 8:22, а у KJV — начало
    // 9:1. Не `vul`: у SIL её 8:22 вмещает и весь еврейский 8:23, и он
    // открывался бы на нём, а не на 9:1.
    put(_isaiah, 8, const {22: VerseScheme.rsc}[end(_isaiah, 8)]);
  }
  // Строки `vul` этих глав — счёт Douay-Rheims; главы обычной длины считают
  // как все.
  for (final (book, chapter, own, common) in [
    (_isaiah, 45, 26, 25),
    (_isaiah, 46, 12, 13),
    (_firstThessalonians, 4, 17, 18),
    (_secondThessalonians, 2, 16, 17),
  ]) {
    final last = end(book, chapter);
    if (last == own) {
      put(book, chapter, vul);
    } else if (last == common && stored.of(book) == vul) {
      put(book, chapter, VerseScheme.eng);
    }
  }
  if (end(_daniel, 13) == 65) {
    put(_daniel, 13, vul);
    // У нидерландской Библии 1939 года глава короче: стихи 40 и 41 Вульгаты
    // в ней — один. Схема — `engalt2`: у неё нет Вила отдельной книгой,
    // и сборник читает его из этой главы тем же счётом.
    put(_daniel, 14, end(_daniel, 14) == 41 ? VerseScheme.engalt2 : vul);
  }
  if ((end(_esther, 11), end(_esther, 15)) case (12, 19)) {
    for (var chapter = 10; chapter <= 16; chapter++) {
      put(_esther, chapter, vul);
    }
  }
  // Товит 7 у Douay-Rheims той же длины, что у прочих изданий Вульгаты, но
  // ответ «из колена Неффалимова» в нём свой стих; издание выдаёт Иудифь.
  if (stored.of(_tobit) == vul &&
      (end(_tobit, 7), end(_judith, 4)) == (20, 16)) {
    put(_tobit, 7, VerseScheme.greekalt);
  }
  for (final (book, chapter, last) in [(_sirach, 29, 34), (_judith, 4, 16)]) {
    if (stored.of(book) == vul && end(book, chapter) == last) {
      put(book, chapter, VerseScheme.greekalt);
    }
  }
}

// Главы отдельных изданий Септуагинты: длина главы у изданий та же, а счёт
// свой, поэтому сперва узнают издание.
void _editionChapters(
  int? Function(int book, int chapter) end,
  void Function(int book, int chapter, VerseScheme? scheme) put,
) {
  const greek = VerseScheme.greek;
  void all(VerseScheme scheme, Map<String, List<int>> books) {
    for (final MapEntry(key: code, value: chapters) in books.entries) {
      for (final chapter in chapters) {
        put(BookCatalog.numberOfCode(code)!, chapter, scheme);
      }
    }
  }

  const common = {
    'JOS': [19],
    '1KI': [8],
  };
  if (end(_kings, 7) == 51) {
    // LXX2012.
    all(greek, {
      'LEV': [8],
      'NUM': [27],
      if (end(_haggai, 2) == 24) 'HAG': [2],
    });
    all(VerseScheme.greekalt, {
      ...common,
      'GEN': [22],
      'EXO': [28, 35],
      'LEV': [6, 7],
      'DEU': [24],
      'JOS': [9, 19, 20],
      'PSA': [for (var psalm = 1; psalm <= 150; psalm++) psalm],
      'ISA': [3],
      'JER': [25, 29, 30],
      'HOS': [6],
      'ZEC': [3],
    });
    // Слова 37:1 у прежних его модулей стоят стихом 36:44, а глава 37
    // начинается стихом «1–2».
    put(_genesis, 37, end(_genesis, 36) == 44 ? VerseScheme.greekalt : greek);
    // «Не всегда будет мрак» — конец 8:22, как у Синодального, а у KJV —
    // начало 9:1.
    put(_isaiah, 8, const {22: VerseScheme.rsc}[end(_isaiah, 8)]);
    // Конец KJV 41:23–24 стоит у него в 42:1.
    if (end(_sirach, 41) == 22) {
      put(_sirach, 42, greek);
    }
  } else if (end(_sirach, 30) == 40) {
    // Брентон, его греческий текст и обновлённый Брентон.
    all(greek, {
      ...common,
      'LEV': [8],
      'NUM': [27],
      'JOS': [9, 19],
      'EZR': [17],
      if (end(_proverbs, 30) == 33) 'PRO': [24],
      'SIR': [30, 31, 32, 33, 34, 35, 36],
      if (end(_proverbs, 30) != 33) ...{
        // Глава 31 начинается с десятого стиха.
        'PRO': [24, 31],
        'LAM': [3],
        'TOB': [4, 13],
      },
    });
    // Стихи этих глав Сираха у них делятся, как у KJV.
    all(VerseScheme.eng, {
      'SIR': [17, 23, 28, 29, 43, 47],
    });
    // Сир 22:7–8 KJV — его 9–10, а стихов 7 и 8 у него нет.
    all(VerseScheme.greekalt, {
      'SIR': [22],
    });
    // Обновлённый Брентон: 31:26 и 27 в том же порядке, что у прежнего, а глава
    // начинается с первого стиха.
    if (end(_proverbs, 30) == 33) {
      put(_proverbs, 31, VerseScheme.engalt);
    }
    // Надписание и первый стих Пс 12 у греческого текста и обновлённого
    // Брентона — один стих. У прежнего они порознь; его выдаёт Притч 30
    // из одного стиха.
    if (end(_proverbs, 30) != 1) {
      put(_psalms, 12, VerseScheme.greekalt);
    }
  } else if ((end(_joshua, 8), end(_joshua, 9)) case (29, 33)) {
    // Греческая Септуагинта каталога.
    all(greek, {
      ...common,
      'GEN': [43],
      'EXO': [25, 28, 35],
      'NUM': [27],
      'ISA': [9],
      'JER': [25, 29, 30, 32],
    });
    all(VerseScheme.rsc, {
      'BEL': [1],
    });
    put(_joshua, 9, VerseScheme.lxx);
    // Глав 30 и 31 у издания нет: их текст стоит в 24:22, 24:34 и 29:27.
    if (end(_proverbs, 30) == null) {
      put(_proverbs, 24, VerseScheme.greekalt);
      put(_proverbs, 29, VerseScheme.greekalt);
    }
    // «Да славят имя Его» — 17:9, а не 17:10; стихов 28:22 и 29:18 нет.
    for (final (chapter, last) in const [(17, 32), (28, 26), (29, 28)]) {
      if (end(_sirach, chapter) == last) {
        put(_sirach, chapter, VerseScheme.engalt);
      }
    }
  } else if ((end(_exodus, 36), end(_joshua, 24)) case (38, 34)) {
    // Винокуров.
    put(_joshua, 9, greek);
    // Стих 18:8 у него — «Ленивцев повергает страх», как в греческом.
    if (end(_proverbs, 18) == 22) {
      put(_proverbs, 18, VerseScheme.lxx);
    }
    // «Не всегда будет мрак» — свой стих, 8:23,
    // а глава 9 начинается, как в Синодальном.
    if ((end(_isaiah, 8), end(_isaiah, 9)) case (23, 21)) {
      put(_isaiah, 8, VerseScheme.greekalt);
    }
    // Сир 20:1–3 он делит, как Брентон, а не как Синодальный.
    if (end(_sirach, 20) == 31) {
      put(_sirach, 20, VerseScheme.lxx);
    }
    if (end(_sirach, 43) == 35) {
      put(_sirach, 43, greek);
    }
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
