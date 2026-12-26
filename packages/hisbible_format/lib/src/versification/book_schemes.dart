/// Схемы нумерации стихов: шесть SIL с именами файлов `.vrs` и пять своих,
/// которые главам ставит только чтение ([inFiles]).
enum VerseScheme {
  /// Английская (по RSV) — каноническая: в ней хранятся места.
  eng,

  /// Еврейский текст: надписание псалма — стих 1.
  org,

  /// Синодальный перевод, полное издание.
  rso,

  /// Синодальный перевод, каноническое издание.
  rsc,

  /// Септуагинта: псалмы по греческому счёту, неканонические книги —
  /// как в [org].
  lxx,

  /// Вульгата: свой счёт Товита, Юдифи и Сираха.
  vul,

  /// Греческий порядок отдельных глав Септуагинты по счёту Ральфса
  /// и Брентона: устройство скинии в Исх 36–40, колена в Чис 1 и 26,
  /// 3 Цар 7, 20 и 21 и другие. Главе её ставит чтение модуля.
  greek,

  /// Те же главы, что у [greek], там, где издание считает их стихи иначе:
  /// Исх 36 из 40 стихов.
  greekalt,

  /// Главы общего счёта, где издание поставило или разделило стихи иначе,
  /// а длина та же: Песнь трёх отроков, где моря стоят раньше источников.
  /// Главе её, как и [greek], ставит чтение модуля.
  engalt,

  /// То же для глав, у которых [engalt] занята другим изданием.
  engalt2,

  /// Неканонические главы нидерландских переводов, которые считают стихи,
  /// как Statenvertaling: Товит, Иудифь, почти весь Сирах и другие. Главе её
  /// ставит чтение модуля.
  dutch;

  /// Схему пишут в файлы модулей: шесть схем SIL. Прочие живут только
  /// в памяти, и распознавание их не предлагает.
  bool get inFiles => index <= vul.index;
}

/// Где у перевода Молитва Манассии.
enum ManassehHome {
  /// Отдельная книга 145 из 15 стихов.
  book,

  /// 2 Паралипоменон 36:24–35, после стиха 23, как у Патриархии.
  chronicles36,

  /// 2 Паралипоменон 37:1–12, как в таблице SIL `rso`.
  chronicles37,
}

/// Схема нумерации каждой книги одного модуля.
final class BookSchemes {
  /// Создаёт карту схем: книга → схема, книга → глава → схема.
  const BookSchemes({
    this.schemes = const {},
    this.chapters = const {},
    this.uncertain = const {},
    this.manasseh = ManassehHome.book,
    this.inDanielLxx = const {},
    this.lastVerses = const {},
    this.secondChapters = const {},
    this.replaced = const {},
    this.unloaded = const {},
  });

  /// Какие из книг Сусанны (325) и Вила (345) модуль держит главами 13 и 14
  /// второго Даниила (341): значение [inDanielLxx] по главам его книг
  /// [chapters] (номер книги → главы).
  ///
  /// Своя книга и глава самого Даниила (340) важнее: в них место и так есть.
  static Set<int> danielLxxOf(Map<int, Iterable<int>> chapters) {
    bool holds(int book, int chapter) =>
        chapters[book]?.contains(chapter) ?? false;

    return {
      for (final MapEntry(key: book, value: chapter) in const {
        325: 13,
        345: 14,
      }.entries)
        if (!chapters.containsKey(book) &&
            !holds(340, chapter) &&
            holds(341, chapter))
          book,
    };
  }

  /// Вторые книги: вторая редакция книги, которая есть у всех, или книга
  /// Септуагинты вне таблиц схем. Вторые Судьи (71), второй Товит (171),
  /// Псалмы Соломона (235), Оды (245), второй Даниил (341) и Енох (810).
  ///
  /// Канон их мест — они сами. У какой есть пара, говорит
  /// `Versification.hasPairs`.
  static const Set<int> secondBooks = {71, 171, 235, 245, 341, 810};

  /// Главы вторых книг ([secondBooks]) среди книг модуля [chapters] (номер
  /// книги → главы): значение [secondChapters].
  static Map<int, Set<int>> secondChaptersOf(
    Map<int, Iterable<int>> chapters,
  ) => {
    for (final book in secondBooks)
      if (chapters[book] case final own?) book: {...own},
  };

  /// Схема каждой распознанной книги; ключ — номер книги справочника.
  final Map<int, VerseScheme> schemes;

  /// Главы, которые считают стихи не так, как их книга: номер книги →
  /// глава → схема. Так у перевода, где одни главы книги по еврейскому
  /// счёту, а другие — по Синодальному. Такие схемы задают руками или
  /// ставит чтение модуля (`readingChapterSchemes`): `Versification.detect`
  /// их не распознаёт.
  final Map<int, Map<int, VerseScheme>> chapters;

  /// Книги, где лучшая схема совпала меньше чем в 95% глав.
  final Set<int> uncertain;

  /// Где у модуля Молитва Манассии; её ждут `Versification.toCanonical`
  /// и `Versification.fromCanonical`.
  final ManassehHome manasseh;

  /// Книги Сусанны (325) и Вила (345), которые у модуля — главы 13 и 14
  /// второго Даниила (341): своих таких книг у него нет, и в Данииле (340)
  /// этих глав нет. По схемам этого не узнать: у Синодального и у такого
  /// модуля Даниил одинаково [VerseScheme.rso].
  final Set<int> inDanielLxx;

  /// Последние стихи глав в тексте модуля: номер книги → глава → стих;
  /// пусто — неизвестны.
  ///
  /// Нужны книге с главами своей схемы ([chapters]): одни и те же стихи
  /// модуль может держать в двух главах (Рим 14:24–26 и 16:25–27), и по
  /// схемам не узнать, есть ли в тексте первые.
  final Map<int, Map<int, int>> lastVerses;

  /// Какие главы вторых книг ([secondBooks]) есть у модуля; книги нет —
  /// нет и ключа.
  ///
  /// Главы нет — место второй книги ведёт к её паре
  /// (`Versification.mainPlaceOf`): у перевода с одной Одой 1 рядом с Одой 5
  /// стоит Ис 26, а не другая песнь.
  final Map<int, Set<int>> secondChapters;

  /// Книги сборника, назначенные переводу, которого нет в загруженных;
  /// у модуля — пусто.
  ///
  /// Текста у такой книги нет, но место в ней остаётся в ней: другая книга
  /// с тем же текстом — чужой выбор, и надпись «не загружен» назвала бы
  /// не тот перевод.
  final Set<int> unloaded;

  /// Есть ли у модуля глава места [chapter] второй книги [book]; у прочих
  /// книг — всегда ложь.
  bool holdsSecond(int book, int chapter) =>
      secondChapters[book]?.contains(chapter) ?? false;

  /// Главы, которым схему поставило чтение модуля: номер книги → глава →
  /// схема, которую главе даёт файл. По ней поставлены места, сохранённые
  /// до того, как главу стали читать иначе.
  final Map<int, Map<int, VerseScheme>> replaced;

  /// Остаётся ли место главы [chapter] второй книги [book] в ней: глава есть
  /// ([holdsSecond]) или книга назначена и не загружена ([unloaded]).
  bool keepsSecond(int book, int chapter) =>
      unloaded.contains(book) || holdsSecond(book, chapter);

  /// Схема книги; книга, которой нет в карте, — [VerseScheme.eng].
  VerseScheme of(int book) => schemes[book] ?? VerseScheme.eng;

  /// Схема главы [chapter] книги [book]: своя из [chapters], иначе схема
  /// книги ([of]).
  VerseScheme ofChapter(int book, int chapter) =>
      chapters[book]?[chapter] ?? of(book);
}

/// Сомнение в схеме книги модуля: `Versification.doubts`.
final class SchemeDoubt {
  /// Сомнение в схеме [scheme] книги [book].
  const SchemeDoubt({
    required this.book,
    required this.scheme,
    required this.matched,
    required this.chapters,
    required this.rival,
    required this.rivalMatched,
    required this.weak,
    required this.close,
    this.better,
    this.betterMatched = 0,
  });

  /// Номер книги.
  final int book;

  /// Схема книги в модуле.
  final VerseScheme scheme;

  /// Сколько глав совпало со [scheme] по последнему стиху.
  final int matched;

  /// Сколько глав в книге модуля.
  final int chapters;

  /// Другая схема: та, что совпала не реже ([close]), или лучшая из схем
  /// с другими длинами глав; `null` — у всех длины те же.
  final VerseScheme? rival;

  /// Сколько глав совпало с [rival].
  final int rivalMatched;

  /// [scheme] совпала меньше чем на 95% глав.
  final bool weak;

  /// В главах, где длины [scheme] и [rival] разные, [rival] совпала
  /// не реже: схему выбрал порядок, а не текст.
  final bool close;

  /// Схема, которую сборка этому переводу не предлагает (`lxx`, `vul` без
  /// подсказки языка), а она совпала хотя бы на две главы больше [scheme];
  /// `null` — такой нет.
  final VerseScheme? better;

  /// Сколько глав совпало с [better].
  final int betterMatched;
}
