import 'package:hisbible_format/src/books/book_catalog.dart';
import 'package:hisbible_format/src/books/book_info.dart';
import 'package:hisbible_format/src/refs/verse_ref.dart';
import 'package:hisbible_format/src/versification/book_schemes.dart';
import 'package:hisbible_format/src/versification/corrections_vrs.dart';
import 'package:hisbible_format/src/versification/eng_deutero_vrs.dart';
import 'package:hisbible_format/src/versification/greek_order_vrs.dart';
import 'package:hisbible_format/src/versification/lxx_daniel_vrs.dart';
import 'package:hisbible_format/src/versification/rso_deutero_vrs.dart';
import 'package:hisbible_format/src/versification/second_books_vrs.dart';
import 'package:hisbible_format/src/versification/vrs_data.dart';

/// Место внутри таблиц SIL: код книги SIL, глава, стих.
typedef _SilRef = (String, int, int);

// Где стих относительно пар своей главы: у него своя пара, он раньше первого
// стиха с парой или после одного из них.
enum _Side { exact, before, after }

/// Перевод мест между схемами нумерации SIL и распознавание схемы книг.
///
/// Каноническая схема — [VerseScheme.eng]. Переход идёт через еврейскую
/// нумерацию, в которую ведут соответствия каждого файла `.vrs`; таблицы
/// [VerseScheme.greek] и [VerseScheme.greekalt] ведут сразу в каноническую.
final class Versification {
  Versification._(this._tables, this._direct);

  /// Разбирает файлы `.vrs`; схема без файла переводится тождественно.
  ///
  /// [direct] — пары схем, которые ведут сразу в каноническую и сильнее
  /// их файлов.
  factory Versification.fromVrs(
    Map<VerseScheme, String> files, {
    Map<VerseScheme, String> direct = const {},
  }) => Versification._(
    {
      for (final scheme in VerseScheme.values)
        scheme: _VrsTable.parse(
          '${files[scheme] ?? ''}\n$secondBooksLengths\n'
          '${scheme == VerseScheme.lxx ? odesFromOne : odesLengths}',
        ),
    },
    {
      for (final MapEntry(:key, :value) in direct.entries)
        key: _VrsTable.parse(value),
    },
  );

  /// Шесть схем SIL из `vrs_data.dart`; разбираются при первом обращении.
  /// К `eng` и `rso` дописаны свои соответствия неканонических книг
  /// (`eng_deutero_vrs.dart`, `rso_deutero_vrs.dart`); у `eng` они стоят
  /// первыми, чтобы победить строку SIL `BAR 6:1-73 = LJE 1:1-73`. Поправки
  /// к `eng`, `rso`, `rsc` и `vul` — в `corrections_vrs.dart`. Таблицы `greek`
  /// и `greekalt` — свои целиком (`greek_order_vrs.dart`). К `lxx` дописаны
  /// строки Даниила (`lxx_daniel_vrs.dart`).
  static final Versification standard = Versification.fromVrs(
    {
      VerseScheme.eng:
          '$engDeuteroVrs\n$engNumbers26Vrs\n$engSplitVrs\n$engActsVrs\n'
          '$_engFixed\n'
          '$engSameVerseVrs\n$engDeuteroLengths',
      VerseScheme.org: orgVrs,
      VerseScheme.rso:
          '$numbers26Vrs\n$_rsoFixed\n$rsoDanielVrs\n$rsoDeuteroVrs',
      VerseScheme.rsc: '$numbers26Vrs\n$rscVrs',
      VerseScheme.lxx: '$lxxDanielVrs\n$lxxVrs',
      VerseScheme.vul: '$numbers26Vrs\n$vulMatthew17Vrs\n$_vulFixed',
      VerseScheme.greek: greekOrderVrs,
      VerseScheme.greekalt: greekAltOrderVrs,
    },
    direct: {
      VerseScheme.rso: '$rsoDirectVrs\n$splitDirectVrs',
      VerseScheme.rsc: splitDirectVrs,
      VerseScheme.vul: splitDirectVrs,
    },
  );

  // Послание Иеремии по-английски сверено с греческим стих за стихом
  // (`engDeuteroVrs`), и строка SIL стих в стих остаётся только местом:
  // связью она отдала бы стиху ссылки соседнего.
  static final String _engFixed = _fixed(
    engVrs,
    'BAR 6:1-73 = LJE 1:1-73',
    'BAR 6:1-73 ~ LJE 1:1-73',
  );

  // Опечатка `vul.vrs.txt`: `DAG 3:52-23` вместо `DAG 3:52-53` — та же
  // строка в `eng.vrs.txt` читается `S3Y 1:30-31 = DAG 3:52-53`.
  static final String _vulFixed = _fixed(
    vulVrs,
    'DAG 3:52-23 = S3Y 1:30-31',
    'DAG 3:52-53 = S3Y 1:30-31',
  );

  // Опечатка `rso.vrs.txt`: у той же строки в `rsc.vrs.txt` — `ISA 3:21-26`,
  // и 3:16-21 уже заняты своими стихами.
  static final String _rsoFixed = _fixed(
    rsoVrs,
    'ISA 3:20-25 = ISA 3:16-21',
    'ISA 3:20-25 = ISA 3:21-26',
  );

  // Таблица с одной поправленной строкой; строки нет — ошибка: таблицу
  // обновили, и поправку пора пересмотреть.
  static String _fixed(String table, String wrong, String right) {
    final at = table.indexOf(wrong);
    if (at < 0 || table.indexOf(wrong, at + 1) >= 0) {
      throw StateError('Поправка таблицы .vrs не на месте: $wrong');
    }

    return table.replaceFirst(wrong, right);
  }

  // Порядок схем при ничьей в распознавании. `lxx` и `vul` в нём нет: они —
  // схемы традиции и спорят за книгу, только когда [detect] их назвали.
  static const _russianOrder = [
    VerseScheme.rsc,
    VerseScheme.rso,
    VerseScheme.eng,
    VerseScheme.org,
  ];
  static const _otherOrder = [
    VerseScheme.eng,
    VerseScheme.org,
    VerseScheme.rsc,
    VerseScheme.rso,
  ];

  // Последний стих 2 Пар 36 в схемах `rsc` и `rso`; у перевода, где за ним
  // идут ещё стихи, это Молитва Манассии.
  static const _chronicles36Last = 23;

  final Map<VerseScheme, _VrsTable> _tables;

  // Пары вторых книг в каноне: книга → её место → место основной, и обратно.
  late final ({
    Map<int, Map<VerseRef, VerseRef>> toMain,
    Map<int, Map<VerseRef, VerseRef>> toSecond,
  })
  _pairs = _readPairs();

  ({
    Map<int, Map<VerseRef, VerseRef>> toMain,
    Map<int, Map<VerseRef, VerseRef>> toSecond,
  })
  _readPairs() {
    final toMain = <int, Map<VerseRef, VerseRef>>{};
    final toSecond = <int, Map<VerseRef, VerseRef>>{};
    // Стих источника → последний стих второй книги с этой парой.
    final seconds = <int, Map<_SilRef, VerseRef>>{};
    for (final line in secondBooksPairs.trim().split('\n')) {
      final sides = line.split('=');
      final from = _VrsTable._parseSide(sides[0], line);
      final to = _VrsTable._parseSide(sides[1], line);
      for (final (i, own) in from.indexed) {
        final original = to[i < to.length ? i : to.length - 1];
        final place = _refOf(own)!;
        final main = _refOf(_eng.inverse[original] ?? original)!;
        toMain.putIfAbsent(place.book, () => {}).putIfAbsent(place, () => main);
        toSecond
            .putIfAbsent(place.book, () => {})
            .putIfAbsent(main, () => place);
        seconds.putIfAbsent(place.book, () => {})[original] = place;
      }
    }
    // Стих источника, который английская нумерация делит надвое, находят обе
    // половины; прямая пара важнее, поэтому отдельным проходом.
    for (final MapEntry(key: half, value: original) in _eng.forward.entries) {
      final main = _refOf(half);
      if (main == null) {
        continue;
      }
      for (final MapEntry(key: book, value: places) in seconds.entries) {
        if (places[original] case final place?) {
          toSecond[book]!.putIfAbsent(main, () => place);
        }
      }
    }

    return (toMain: toMain, toSecond: toSecond);
  }

  static VerseRef? _refOf(_SilRef ref) {
    final book = _VrsTable._bookOf(ref.$1);

    return book == null ? null : VerseRef(book, ref.$2, ref.$3);
  }

  /// Есть ли у второй книги [book] пара — основная книга, чей текст она
  /// повторяет: у вторых Судей, Товита, Даниила и у Од. У Псалмов Соломона,
  /// Еноха и у книг не из [BookSchemes.secondBooks] её нет.
  bool hasPairs(int book) => _pairs.toMain.containsKey(book);

  /// Свой ли у каждого издания книги [book] счёт глав и стихов: тогда место
  /// в ней из другого файла — другой стих. Таков Енох (810): в одном издании
  /// 20 глав, обычно их 108.
  static bool ownCount(int book) => book == 810;

  /// Место основной книги, которому отвечает каноническое место [ref] второй
  /// (вторые Судьи, Товит и Даниил, Оды); у прочих книг, у Оды 14 и у стиха
  /// Од после песни — `null`. Стих до начала песни — её первый стих: выбор
  /// главы даёт стих 1, а Ода 5 начинается с 9-го.
  VerseRef? mainPlaceOf(VerseRef ref) {
    final found = _nearest(_pairs.toMain[ref.book], ref);
    final strict = ref.book == odesBook;

    return found == null || strict && found.side == _Side.after
        ? null
        : found.place;
  }

  /// Место второй книги [book], которому отвечает каноническое место [ref]
  /// основной; такого нет — `null`. `exact` ложно, когда у самого стиха пары
  /// нет, а место — ближнее. У Од такого места нет вовсе, если не назвать
  /// оду [ode]: тогда стих мимо песни в той же главе — ближний её край.
  ({VerseRef place, bool exact})? placeInSecond(
    VerseRef ref,
    int book, {
    int? ode,
  }) {
    final pairs = _pairs.toSecond[book];
    final found = _nearest(pairs, ref);
    if (found != null && (book != odesBook || found.side == _Side.exact)) {
      return (place: found.place, exact: found.side == _Side.exact);
    }
    if (book != odesBook || ode == null) {
      return null;
    }
    final (chapter, verse) = _sourceOrder(ref);
    VerseRef? best;
    var bestAway = 0;
    for (final MapEntry(key: main, value: own) in pairs!.entries) {
      final (mainChapter, mainVerse) = _sourceOrder(main);
      if (own.chapter != ode || mainChapter != chapter) {
        continue;
      }
      final away = (mainVerse - verse).abs();
      if (best == null || away < bestAway) {
        best = own;
        bestAway = away;
      }
    }

    return best == null ? null : (place: best, exact: false);
  }

  // Глава и порядок стиха в ней. Песнь трёх отроков, откуда Оды 7 и 8, стоит
  // в Дан 3 между стихами 23 и 24: ведущее окно, которое листает Дан 3, всё
  // ещё в главе источника.
  static ((int, int), int) _sourceOrder(VerseRef ref) => switch (ref) {
    VerseRef(book: 323, :final verse) => ((340, 3), 23 + verse),
    VerseRef(book: 340, chapter: 3, :final verse) when verse > 23 => (
      (340, 3),
      68 + verse,
    ),
    VerseRef(:final book, :final chapter, :final verse) => (
      (book, chapter),
      verse,
    ),
  };

  /// Книга Од: стих мимо песни пары не имеет, чужой стих хуже, чем «нет
  /// книги».
  static const odesBook = 245;

  // Пара места [ref] в карте [pairs] и как она найдена. Начало главы (стих 0)
  // — пара первого её стиха, а если та начинает главу — начало той главы.
  // Стиха нет в карте — пара ближайшего прежнего стиха главы, иначе первого.
  static ({VerseRef place, _Side side})? _nearest(
    Map<VerseRef, VerseRef>? pairs,
    VerseRef ref,
  ) {
    if (pairs == null) {
      return null;
    }
    // Часть стиха (24a) — тот же стих.
    if (pairs[VerseRef(ref.book, ref.chapter, ref.verse)] case final pair?) {
      return (place: pair, side: _Side.exact);
    }
    VerseRef? first;
    VerseRef? before;
    for (final own in pairs.keys) {
      if (own.book != ref.book || own.chapter != ref.chapter) {
        continue;
      }
      if (first == null || own.verse < first.verse) {
        first = own;
      }
      if (own.verse < ref.verse &&
          (before == null || own.verse > before.verse)) {
        before = own;
      }
    }
    final pair = pairs[before ?? first];
    if (pair == null) {
      return null;
    }
    if (ref.verse != 0) {
      return (place: pair, side: before == null ? _Side.before : _Side.after);
    }

    return (
      place: pair.verse == 1 ? VerseRef(pair.book, pair.chapter, 0) : pair,
      side: first!.verse == 1 ? _Side.exact : _Side.before,
    );
  }

  final Map<VerseScheme, _VrsTable> _direct;

  // Таблица, которая ведёт из схемы [scheme] сразу в каноническую; `null` —
  // такой нет.
  _VrsTable? _directOf(VerseScheme scheme) => switch (scheme) {
    VerseScheme.greek || VerseScheme.greekalt => _tables[scheme],
    _ => _direct[scheme],
  };

  _VrsTable get _eng => _tables[VerseScheme.eng]!;

  // Карта молитвы — из таблицы `rso`: 2 Пар 37 ↔ книга MAN.
  _VrsTable get _rso => _tables[VerseScheme.rso]!;

  /// Переводит место [ref] из схемы [from] в каноническую.
  ///
  /// У схем `rsc` и `rso` стихи 2 Пар 36 после 23-го — Молитва Манассии,
  /// как 2 Пар 37 таблицы `rso`: они ведут в книгу 145. Так же — у любой
  /// схемы при [manasseh] [ManassehHome.chronicles36], а при
  /// [ManassehHome.chronicles37] — 2 Пар 37: дом молитвы важнее схемы 2 Пар.
  VerseRef toCanonical(
    VerseRef ref,
    VerseScheme from, {
    ManassehHome manasseh = ManassehHome.book,
  }) {
    if (from == VerseScheme.eng && manasseh == ManassehHome.book) {
      return ref;
    }

    return _translate(ref, (r) {
      final direct = _directOf(from)?.forward[r];
      if (direct != null || !from.inFiles) {
        return direct ?? r;
      }
      final prayer = _prayerToCanonical(r, from, manasseh);
      if (prayer == null && from == VerseScheme.eng) {
        return r;
      }
      final original = prayer ?? _tables[from]!.forward[r] ?? r;

      return _eng.inverse[original] ?? original;
    });
  }

  /// Переводит каноническое место [ref] в схему [to].
  ///
  /// Место книги 145 при [manasseh], отличном от [ManassehHome.book], идёт
  /// в 2 Пар 37 по карте молитвы, а для [ManassehHome.chronicles36] — дальше
  /// в 2 Пар 36 со сдвигом на 23 стиха; схема [to] тогда роли не играет.
  VerseRef fromCanonical(
    VerseRef ref,
    VerseScheme to, {
    ManassehHome manasseh = ManassehHome.book,
  }) {
    if (to == VerseScheme.eng && manasseh == ManassehHome.book) {
      return ref;
    }

    return _translate(ref, (r) {
      // Послание Иеремии со схемой `eng` само себе канон; счёт в нём тот же,
      // что в Варухе 6.
      final (code, chapter, verse) = r;
      final direct =
          _directOf(to)?.inverse[code == 'LJE' && chapter == 1
              ? ('BAR', _letterChapter, verse)
              : r];
      if (direct != null || !to.inFiles) {
        return direct ?? r;
      }
      final original = _eng.forward[r] ?? r;
      final prayer = _prayerFromCanonical(original, manasseh);
      if (prayer != null) {
        return prayer;
      }
      if (to == VerseScheme.eng) {
        return r;
      }

      return _tables[to]!.inverse[original] ?? original;
    });
  }

  /// Стихи схемы [to], которые делят текст со стихом [ref] схемы [from]: все,
  /// а не первый, как у [toCanonical] и [fromCanonical]. Откр 13:1
  /// Синодального — английские 12:18 и 13:1.
  ///
  /// Отвечает только связями: стих входит в ответ, когда о нём говорит строка
  /// таблицы или когда номера равны и строк нет ни у того, ни у другого.
  /// Просто совпавший номер — не связь: английский Ис 64:1 — не тот текст,
  /// что Ис 64:2 Синодального, хотя через общий счёт они и встречаются.
  /// Строка с `~` — место, а не связь. Стих без связей отвечает пусто; куда
  /// он открывается, говорят [toCanonical] и [fromCanonical].
  ///
  /// Стихи сопоставляются через общий стих — еврейский или греческий, в чью
  /// нумерацию ведут таблицы. Если его делят несколько стихов с обеих сторон,
  /// каждая сторона делит его поровну и к [ref] относятся стихи, чья доля
  /// пересекается с его долей; где поровну вышло не по тексту, пара снята
  /// поимённо ([apartVerses]). У текста с двумя адресами (Послание Иеремии —
  /// и своя книга, и Варух 6) в ответе стихи обоих. Начала глав (стих 0)
  /// и места за концом главы, о которых таблица молчит, в ответ не входят.
  /// Стихи одной книги идут по порядку.
  ///
  /// [ref] — стих, который в главе есть: конец главы ответ проверяет у [to],
  /// а не у [from]. Строки `direct` ([Versification.fromVrs]) — места, связей
  /// они не дают.
  ///
  /// Молитва Манассии идёт по домам [manasseh] у [from] и [toManasseh]
  /// у [to], какими бы ни были схемы.
  List<VerseRef> versesIn(
    VerseRef ref,
    VerseScheme from,
    VerseScheme to, {
    ManassehHome manasseh = ManassehHome.book,
    ManassehHome toManasseh = ManassehHome.book,
  }) {
    final code = _VrsTable._mappedCode(ref.book);
    if (code == null || ref.verse == 0) {
      return const [];
    }
    final verse = (code, ref.chapter, ref.verse);
    final prayer = _prayerVersesIn(verse, from, manasseh, toManasseh);
    final found =
        prayer ??
        {
          for (final place in _versesIn(verse, from, to))
            if (_inChapter(to, place)) place,
        };
    final byBook = <String, List<_SilRef>>{};
    for (final place in found) {
      (byBook[place.$1] ??= []).add(place);
    }

    return [
      for (final MapEntry(key: code, value: places) in byBook.entries)
        if (BookCatalog.bySilCode(code)?.number case final book?)
          for (final (_, chapter, verse) in places..sort(_byPlace))
            VerseRef(book, chapter, verse),
    ];
  }

  // Есть ли такой стих в схеме: о нём говорит строка её таблицы (издания
  // бывают длиннее, как Тов 10:13 у Брентона) или он не дальше конца главы;
  // книга без длин в её файле не проверяется, кроме [meetingVerse].
  bool _inChapter(VerseScheme scheme, _SilRef place) {
    final (code, chapter, verse) = place;
    final table = _tables[scheme]!;
    final lasts = table.lastVerses[code];

    return lasts == null && place != meetingVerse ||
        verse <= (lasts?[chapter] ?? 0) ||
        table.forward.containsKey(place);
  }

  Set<_SilRef> _versesIn(_SilRef verse, VerseScheme from, VerseScheme to) {
    final source = _tables[from]!;
    final target = _tables[to]!;
    final found = <_SilRef>{};
    if (from.inFiles && to.inFiles) {
      for (final common in source.rightsOf(verse)) {
        final addresses = _addressesOf(common);
        found.addAll(
          _shares(
            verse,
            {for (final address in addresses) ...source.leftsOf(address)},
            {for (final address in addresses) ...target.leftsOf(address)},
          ),
        );
      }

      return found..removeWhere((place) => _apart(verse, from, place, to));
    }
    // Таблицы греческого порядка ведут сразу в канон: общий стих — его.
    final canonical = from.inFiles
        ? _versesIn(verse, from, VerseScheme.eng)
        : source.rightsOf(verse);
    for (final common in canonical) {
      found.addAll(
        _shares(
          verse,
          from.inFiles
              ? _versesIn(common, VerseScheme.eng, from)
              : source.leftsOf(common),
          to.inFiles
              ? _versesIn(common, VerseScheme.eng, to)
              : target.leftsOf(common),
        ),
      );
    }

    return found;
  }

  // Стихи [a] и [b], которые только доли общего стиха и сводят
  // ([apartVerses]).
  static bool _apart(_SilRef a, VerseScheme from, _SilRef b, VerseScheme to) =>
      switch ((from, to)) {
        (VerseScheme.rso, VerseScheme.eng) => apartVerses.contains((
          rso: a,
          eng: b,
        )),
        (VerseScheme.eng, VerseScheme.rso) => apartVerses.contains((
          rso: b,
          eng: a,
        )),
        _ => false,
      };

  // Песнь трёх отроков в общем счёте — и книга S3Y (`vul`), и Дан 3:24–90
  // греческого Даниила (`rso`, `eng`): строки `eng` сводят эти два адреса.
  Set<_SilRef> _addressesOf(_SilRef common) {
    if (common.$1 != 'S3Y' && common.$1 != 'DAG') {
      return {common};
    }
    final daniel = common.$1 == 'S3Y' ? _eng.rightsOf(common) : [common];

    return {
      common,
      ...daniel,
      for (final place in daniel)
        if (place.$1 == 'DAG') ..._eng.leftsOf(place),
    };
  }

  // Стихи [target], чья доля общего стиха пересекается с долей [verse]:
  // стихи [source] той же книги делят его поровну, и стихи каждой книги
  // [target] — тоже поровну.
  static Iterable<_SilRef> _shares(
    _SilRef verse,
    Iterable<_SilRef> source,
    Iterable<_SilRef> target,
  ) sync* {
    final own = [
      for (final place in source)
        if (place.$1 == verse.$1 && place.$3 > 0) place,
    ]..sort(_byPlace);
    final at = own.indexOf(verse);
    if (at < 0) {
      return;
    }
    for (final code in {for (final place in target) place.$1}) {
      final theirs = [
        for (final place in target)
          if (place.$1 == code && place.$3 > 0) place,
      ]..sort(_byPlace);
      for (final (i, place) in theirs.indexed) {
        if (i * own.length < (at + 1) * theirs.length &&
            at * theirs.length < (i + 1) * own.length) {
          yield place;
        }
      }
    }
  }

  // Порядок стихов одной книги.
  static int _byPlace(_SilRef a, _SilRef b) =>
      a.$2 == b.$2 ? a.$3.compareTo(b.$3) : a.$2.compareTo(b.$2);

  // То же для Молитвы Манассии: общий стих — стих книги MAN, а стихи — по
  // домам молитвы. [verse] не из молитвы — `null`.
  Set<_SilRef>? _prayerVersesIn(
    _SilRef verse,
    VerseScheme from,
    ManassehHome home,
    ManassehHome toHome,
  ) {
    final (code, chapter, _) = verse;
    final in37 = _prayerPlace(verse, from, home);
    if (in37 == null && code != _VrsTable.manasseh) {
      return null;
    }
    final commons = in37 == null ? [verse] : _rso.prayer.rightsOf(in37);
    Iterable<_SilRef> placesOf(_SilRef common, {required int? chapter}) => [
      if (chapter == null)
        common
      else
        for (final (code, _, verse) in _rso.prayer.leftsOf(common))
          if (code == _VrsTable.chronicles)
            (code, chapter, chapter == 36 ? verse + _chronicles36Last : verse),
    ];

    return {
      for (final common in commons)
        ..._shares(
          verse,
          placesOf(common, chapter: in37 == null ? null : chapter),
          placesOf(
            common,
            chapter: switch (toHome) {
              ManassehHome.book => null,
              ManassehHome.chronicles36 => 36,
              ManassehHome.chronicles37 => 37,
            },
          ),
        ),
    };
  }

  /// Переводит место [ref] Библии со схемами [schemes] в каноническую
  /// схему: по схеме его главы ([BookSchemes.ofChapter]), Молитва Манассии —
  /// по [BookSchemes.manasseh].
  VerseRef toCanonicalIn(VerseRef ref, BookSchemes schemes) => toCanonical(
    ref,
    schemes.ofChapter(ref.book, ref.chapter),
    manasseh: schemes.manasseh,
  );

  /// Переводит каноническое место [ref] в нумерацию Библии со схемами
  /// [schemes]: по схеме книги места ([BookSchemes.of]), Молитва Манассии —
  /// по [BookSchemes.manasseh].
  ///
  /// У книги с главами своей схемы ([BookSchemes.chapters]) сначала по
  /// очереди пробуются схемы глав, и место берёт первая, чья глава его
  /// принимает: у Осии со схемой `rsc` и главами 1–2 `org` канонический
  /// Ос 1:10 — Ос 2:1, а Ос 11:12 — Ос 11:12. Не принимает ни одна — место
  /// по схеме книги.
  ///
  /// Послание Иеремии в каноне — глава 6 Варуха. Место, которое схема
  /// Варуха кладёт в Послание, ищут дальше по схемам глав самого Послания,
  /// а без Варуха в Библии — сразу в Послании ([bookOf]).
  VerseRef fromCanonicalIn(VerseRef ref, BookSchemes schemes) => placeIn(
    schemes,
    bookOf(ref, schemes),
    (scheme) => fromCanonical(ref, scheme, manasseh: schemes.manasseh),
  );

  /// Книга Библии со схемами [schemes], в чьей нумерации искать каноническое
  /// место [ref]: его собственная, а для Варуха 6 у Библии без Варуха —
  /// Послание Иеремии, если оно в ней есть.
  int bookOf(VerseRef ref, BookSchemes schemes) =>
      ref.book == _baruch &&
          ref.chapter == _letterChapter &&
          !schemes.schemes.containsKey(_baruch) &&
          schemes.schemes.containsKey(_letter)
      ? _letter
      : ref.book;

  /// Место в Библии со схемами [schemes], которое ищут по схеме книги
  /// [book], а затем по схемам глав: правило — у [fromCanonicalIn]. [by] —
  /// это место по одной схеме. Место, которое схема оставила в Варухе 6,
  /// у Библии без Варуха — тот же стих Послания Иеремии: так у схемы `eng`,
  /// где Послание считает стихи, как эта глава.
  VerseRef placeIn(
    BookSchemes schemes,
    int book,
    VerseRef Function(VerseScheme scheme) by,
  ) {
    VerseRef at(VerseScheme scheme) {
      final place = by(scheme);

      return book == _letter && bookOf(place, schemes) == _letter
          ? VerseRef(_letter, 1, place.verse, place.part)
          : place;
    }

    final scheme = schemes.of(book);
    if (_byChapters(schemes, book, scheme, at) case final there?) {
      return there;
    }
    final place = at(scheme);

    return place.book == book
        ? place
        : _byChapters(schemes, place.book, scheme, at) ?? place;
  }

  // Место по первой из схем глав книги [book], которая кладёт его в свою
  // главу; [scheme] — схема книги, её среди них не пробуют.
  static VerseRef? _byChapters(
    BookSchemes schemes,
    int book,
    VerseScheme scheme,
    VerseRef Function(VerseScheme scheme) by,
  ) {
    for (final other in {...?schemes.chapters[book]?.values}..remove(scheme)) {
      final there = by(other);
      if (there.book == book &&
          schemes.ofChapter(book, there.chapter) == other) {
        return there;
      }
    }

    return null;
  }

  /// Лежит ли место [ref] в главе, чью нумерацию сменили таблицы версии
  /// 0.30: каноническое место, сохранённое раньше, там может быть другим.
  static bool isRenumbered(VerseRef ref) =>
      _renumbered[ref.book]?.contains(ref.chapter) ?? false;

  static final Map<int, Set<int>> _renumbered = {
    for (final MapEntry(key: code, value: chapters) in const {
      'EXO': {36, 37, 38, 39, 40},
      'NUM': {1, 26},
      'JOS': {24},
      '1KI': {7, 11, 20, 21},
      'NEH': {7},
      'ISA': {64},
      'EZK': {7},
      'DAN': {5, 6},
      'TOB': {7},
      '1ES': {2},
      '2ES': {8},
      'LJE': {1},
      'BAR': {_letterChapter},
    }.entries)
      BookCatalog.numberOfCode(code)!: chapters,
    // Оды, которые модуль может считать с единицы (`readingChapterSchemes`).
    odesBook: {5, 6, 7, 8, 9, 11, 13},
  };

  static final int _baruch = BookCatalog.numberOfCode('BAR')!;
  static final int _letter = BookCatalog.numberOfCode('LJE')!;

  // Послание Иеремии в каноне — глава Варуха.
  static const _letterChapter = 6;

  /// Держит ли Библия со схемами [schemes] в книге канонического места
  /// [canonical] главы в греческом порядке: диапазон в ней может лечь
  /// кусками ([segmentsIn]).
  bool isReordered(VerseRef canonical, BookSchemes schemes) => [
    ...?schemes.chapters[bookOf(canonical, schemes)]?.values,
    if (canonical.book == _baruch) ...?schemes.chapters[_letter]?.values,
  ].any((scheme) => !scheme.inFiles);

  /// Канонический диапазон от [from] до [to] в Библии со схемами [schemes]:
  /// куски — первый и последний стих — по порядку канона.
  ///
  /// Кусок один, если книга не держит глав в греческом порядке. Иначе
  /// диапазон может лечь в разные главы: Исх 40:17–32 у Септуагинты — это
  /// 40:17–29 и 38:27. Стихи одной главы — один кусок и через пропуск, если
  /// пропущенного стиха в тексте нет или он сам из этого диапазона; так же
  /// сливаются куски соседних глав: Исх 35–40 — один кусок в любом порядке.
  List<({VerseRef first, VerseRef last})> segmentsIn(
    VerseRef from,
    VerseRef to,
    BookSchemes schemes,
  ) {
    final whole = [
      (
        first: fromCanonicalIn(from, schemes),
        last: fromCanonicalIn(to, schemes),
      ),
    ];
    if (!isReordered(from, schemes) || from.book != to.book) {
      return whole;
    }
    bool fills(VerseRef gap) {
      final ref = toCanonicalIn(gap, schemes);

      return ref.book == from.book && !_before(ref, from) && !_before(to, ref);
    }

    // Стихи куска по порядку их глав: глава → первый и последний.
    final segments = <({VerseRef first, VerseRef last})>[];
    final lasts = lastVerses(VerseScheme.eng, from.book);
    for (var chapter = from.chapter; chapter <= to.chapter; chapter++) {
      final end = chapter == to.chapter ? to.verse : lasts[chapter] ?? 0;
      for (
        var verse = chapter == from.chapter ? from.verse : 1;
        verse <= end;
        verse++
      ) {
        final place = fromCanonicalIn(
          VerseRef(from.book, chapter, verse),
          schemes,
        );
        _join(segments, (first: place, last: place), fills);
      }
    }
    _joinChapters(segments, schemes, fills);

    return segments.isEmpty ? whole : segments;
  }

  static bool _before(VerseRef a, VerseRef b) =>
      a.chapter < b.chapter || a.chapter == b.chapter && a.verse < b.verse;

  // Добавляет кусок [piece] к [segments]: сливает с теми кусками его главы,
  // между которыми и им все стихи проходят [fills], иначе ставит последним.
  static void _join(
    List<({VerseRef first, VerseRef last})> segments,
    ({VerseRef first, VerseRef last}) piece,
    bool Function(VerseRef gap) fills,
  ) {
    var joined = piece;
    var at = segments.length;
    for (var i = segments.length - 1; i >= 0; i--) {
      final (:first, :last) = segments[i];
      if (first.book != joined.first.book ||
          first.chapter != joined.first.chapter) {
        continue;
      }
      final (low, high) = last.verse < joined.first.verse
          ? (last.verse, joined.first.verse)
          : (joined.last.verse, first.verse);
      var solid = true;
      for (var verse = low + 1; verse < high && solid; verse++) {
        solid = fills(VerseRef(first.book, first.chapter, verse));
      }
      if (!solid) {
        continue;
      }
      joined = (
        first: _before(first, joined.first) ? first : joined.first,
        last: _before(joined.last, last) ? last : joined.last,
      );
      segments.removeAt(i);
      at = i;
    }
    segments.insert(at, joined);
  }

  // Сливает куски [segments] соседних глав, когда от конца одного до начала
  // другого все стихи проходят [fills]; слитый стоит на месте первого.
  void _joinChapters(
    List<({VerseRef first, VerseRef last})> segments,
    BookSchemes schemes,
    bool Function(VerseRef gap) fills,
  ) {
    bool meet(VerseRef last, VerseRef first) {
      final VerseRef(:book, :chapter) = last;
      if (first.book != book || first.chapter != chapter + 1) {
        return false;
      }
      final end =
          lastVerses(schemes.ofChapter(book, chapter), book)[chapter] ?? 0;
      for (var verse = last.verse + 1; verse <= end; verse++) {
        if (!fills(VerseRef(book, chapter, verse))) {
          return false;
        }
      }
      for (var verse = 1; verse < first.verse; verse++) {
        if (!fills(VerseRef(book, chapter + 1, verse))) {
          return false;
        }
      }

      return true;
    }

    for (var i = 0; i < segments.length; i++) {
      for (var j = 0; j < segments.length; j++) {
        if (i == j || !meet(segments[i].last, segments[j].first)) {
          continue;
        }
        segments[i < j ? i : j] = (
          first: segments[i].first,
          last: segments[j].last,
        );
        segments.removeAt(i < j ? j : i);
        // Слитый кусок мог подойти к любому из прежних.
        i = -1;
        break;
      }
    }
  }

  // Место Молитвы Манассии в 2 Пар схемы [from] у перевода с домом молитвы
  // [home] — в книге MAN; `null` — [ref] не в молитве или карта его
  // не знает. Начало 2 Пар 37 (стих 0) — начало книги MAN.
  _SilRef? _prayerToCanonical(
    _SilRef ref,
    VerseScheme from,
    ManassehHome home,
  ) {
    final inRso = _prayerPlace(ref, from, home);
    if (inRso == null) {
      return null;
    }

    return _rso.prayer.forward[inRso] ??
        (inRso.$3 == 0 ? (_VrsTable.manasseh, 1, 0) : null);
  }

  // Место [ref] Молитвы Манассии в 2 Пар схемы [from] у перевода с домом
  // молитвы [home] — как 2 Пар 37 таблицы `rso`; `null` — не в молитве.
  static _SilRef? _prayerPlace(
    _SilRef ref,
    VerseScheme from,
    ManassehHome home,
  ) {
    final (code, chapter, verse) = ref;
    if (code != _VrsTable.chronicles) {
      return null;
    }
    final synodal = from == VerseScheme.rsc || from == VerseScheme.rso;

    return switch (chapter) {
      36
          when verse > _chronicles36Last &&
              (synodal || home == ManassehHome.chronicles36) =>
        (code, 37, verse - _chronicles36Last),
      37 when from == VerseScheme.rso || home == ManassehHome.chronicles37 =>
        ref,
      _ => null,
    };
  }

  // Место книги MAN в 2 Пар по дому молитвы [home]; `null` — дом
  // [ManassehHome.book], [original] не в книге MAN или карта его не знает.
  // Начало книги MAN (стих 0) — первый стих молитвы в 2 Пар 36 или начало
  // 2 Пар 37.
  _SilRef? _prayerFromCanonical(_SilRef original, ManassehHome home) {
    if (home == ManassehHome.book || original.$1 != _VrsTable.manasseh) {
      return null;
    }
    if (original case (_, 1, 0)) {
      return home == ManassehHome.chronicles36
          ? (_VrsTable.chronicles, 36, _chronicles36Last + 1)
          : (_VrsTable.chronicles, 37, 0);
    }
    final in37 = _rso.prayer.inverse[original];
    if (in37 == null) {
      return null;
    }
    final (code, _, verse) = in37;

    return home == ManassehHome.chronicles36
        ? (code, 36, verse + _chronicles36Last)
        : in37;
  }

  /// Последний стих каждой главы книги в схеме: глава → стих.
  ///
  /// Книга без кода SIL или без строки в файле схемы — пустая карта, как
  /// и книга, чьих строк не берём (`ESG`).
  Map<int, int> lastVerses(VerseScheme scheme, int book) {
    final code = _VrsTable._mappedCode(book);
    if (code == null) {
      return const {};
    }

    return Map.unmodifiable(_tables[scheme]!.lastVerses[code] ?? const {});
  }

  /// Распознаёт схему каждой книги модуля по последним стихам глав.
  ///
  /// [chapters] — книга → глава → последний стих, как в модуле. Очки схемы —
  /// число глав, где последний стих совпал со схемой; ничью разбивает
  /// [russianFlag]. [preferred] — схема традиции перевода (`lxx` у греческого,
  /// `vul` у латинского). Без неё `lxx` и `vul` не предлагаются вовсе: длины
  /// глав говорят о совпадении, а не о происхождении текста, и `vul` иначе
  /// брала бы 3 Царств у украинского перевода за одну главу 22:54. Названная
  /// схема выигрывает ничью первой, но только в книге, где её длины глав
  /// не те же, что у `eng`, — иначе греческий Новый Завет звался бы
  /// Септуагинтой. В Новом Завете `lxx` не предлагается вовсе: у Деяний
  /// и 2 Коринфянам её длины те же, что у `org`, а Септуагинта — Ветхий
  /// Завет. Книга без кода SIL в карту не попадает, как и книга, чьих строк
  /// не берём (`ESG`). Нет в ней и четырёх книг `second_books_vrs.dart`: счёт
  /// у них один, а счёт Од узнаёт чтение модуля.
  BookSchemes detect(
    Map<int, Map<int, int>> chapters, {
    required bool russianFlag,
    VerseScheme? preferred,
  }) {
    final schemes = <int, VerseScheme>{};
    final uncertain = <int>{};
    for (final MapEntry(key: book, value: lasts) in chapters.entries) {
      if (!_detected(book)) {
        continue;
      }
      final order = _order(book, russianFlag, preferred);
      var best = order.first;
      var bestScore = -1;
      for (final scheme in order) {
        final score = _score(lasts, scheme, book);
        // Строго больше: при равных очках остаётся схема раньше по порядку.
        if (score > bestScore) {
          best = scheme;
          bestScore = score;
        }
      }
      schemes[book] = best;
      if (bestScore < lasts.length * 0.95) {
        uncertain.add(book);
      }
    }

    return BookSchemes(
      schemes: Map.unmodifiable(schemes),
      uncertain: Set.unmodifiable(uncertain),
    );
  }

  /// Сомнения в схемах [schemes] книг модуля с последними стихами глав
  /// [chapters]; [russianFlag] и [preferred] — как у [detect], книги
  /// [settled] (схема задана руками) и книги с главами своей схемы
  /// ([BookSchemes.chapters]: их тоже задают руками) не проверяются.
  /// Сомнительна книга, где:
  ///
  /// - схема совпала меньше чем на 95% глав ([SchemeDoubt.weak]), а у другой
  ///   схемы длины глав другие. Глава, чей последний стих меньше, чем у любой
  ///   схемы, — недопереведённая — не считается: о счёте она не говорит;
  /// - другая схема в главах, где её длины не те же, совпала хоть раз и не
  ///   реже ([SchemeDoubt.close]): выбор решил порядок схем, а не текст;
  /// - схема, которую [detect] этому переводу не предлагает (`lxx`, `vul`
  ///   без подсказки языка), совпала хотя бы на две главы больше
  ///   ([SchemeDoubt.better]): английский перевод Септуагинты или Вульгаты.
  ///   Её ставят руками. На одну главу — случайность: 3 Царств с 22:54 у
  ///   шведского и украинского переводов ложится в `vul` лучше всех.
  ///
  /// Синодальная схема у перевода не на русском сама по себе не сомнение:
  /// Откровение с 12:17, как у KJV, 1 Царств с 20:43, как у Лютера и
  /// Вульгаты, — по длинам глав это Синодальный счёт, и места он переводит
  /// верно.
  List<SchemeDoubt> doubts(
    Map<int, Map<int, int>> chapters,
    BookSchemes schemes, {
    required bool russianFlag,
    VerseScheme? preferred,
    Set<int> settled = const {},
  }) {
    final found = <SchemeDoubt>[];
    for (final MapEntry(key: book, value: lasts) in chapters.entries) {
      if (!_detected(book) ||
          settled.contains(book) ||
          schemes.chapters[book]?.isNotEmpty == true ||
          lasts.isEmpty) {
        continue;
      }
      final scheme = schemes.of(book);
      final own = lastVerses(scheme, book);
      final matched = _score(lasts, scheme, book);
      VerseScheme? rival;
      var rivalMatched = -1;
      var close = false;
      for (final other in _order(book, russianFlag, preferred)) {
        final theirs = lastVerses(other, book);
        if (other == scheme || _sameLengths(theirs, own)) {
          continue;
        }
        // Главы книги, где у схем разные длины: сколько совпало с каждой.
        var ownWins = 0;
        var theirWins = 0;
        for (final MapEntry(key: c, value: v) in lasts.entries) {
          if (own[c] == theirs[c]) {
            continue;
          }
          if (v == own[c]) {
            ownWins++;
          } else if (v == theirs[c]) {
            theirWins++;
          }
        }
        final tie = theirWins > 0 && theirWins >= ownWins;
        final score = _score(lasts, other, book);
        if (tie && !close || (tie == close && score > rivalMatched)) {
          rival = other;
          rivalMatched = score;
          close = tie;
        }
      }
      final candidates = [scheme, ..._order(book, russianFlag, preferred)];
      var counted = 0;
      var countedMatched = 0;
      for (final MapEntry(key: c, value: v) in lasts.entries) {
        final ends = [for (final s in candidates) ?lastVerses(s, book)[c]];
        if (ends.isNotEmpty && ends.every((end) => v < end)) {
          continue;
        }
        counted++;
        if (own[c] == v) {
          countedMatched++;
        }
      }
      final weak = rival != null && countedMatched < counted * 0.95;
      final offered = {scheme, ..._order(book, russianFlag, preferred)};
      VerseScheme? better;
      var betterMatched = matched + 1;
      for (final other in VerseScheme.values.where((s) => s.inFiles)) {
        final score = offered.contains(other) ? 0 : _score(lasts, other, book);
        if (score > betterMatched) {
          better = other;
          betterMatched = score;
        }
      }
      if (weak || close || better != null) {
        found.add(
          SchemeDoubt(
            book: book,
            scheme: scheme,
            matched: matched,
            chapters: lasts.length,
            rival: rival,
            rivalMatched: rival == null ? 0 : rivalMatched,
            weak: weak,
            close: close,
            better: better,
            betterMatched: better == null ? 0 : betterMatched,
          ),
        );
      }
    }
    found.sort((a, b) => a.book.compareTo(b.book));

    return found;
  }

  /// Подсказки [detect] по языку перевода (BCP 47): русский порядок схем
  /// у `ru`, `uk`, `be`, схема традиции — `lxx` у `grc`, `vul` у `la`.
  static ({bool russianFlag, VerseScheme? preferred}) hintsOf(String language) {
    final base = language.split('-').first;

    return (
      russianFlag: const {'ru', 'uk', 'be'}.contains(base),
      preferred: const {'grc': VerseScheme.lxx, 'la': VerseScheme.vul}[base],
    );
  }

  // Есть ли у книги из чего выбирать схему.
  static bool _detected(int book) =>
      _VrsTable._mappedCode(book) != null &&
      !_VrsTable._secondCodes.containsKey(book);

  // Порядок схем-кандидатов книги [book].
  List<VerseScheme> _order(int book, bool russianFlag, VerseScheme? preferred) {
    final base = russianFlag ? _russianOrder : _otherOrder;

    return switch (preferred) {
      null => base,
      VerseScheme.lxx
          when BookCatalog.byNumber(book)?.testament ==
              Testament.newTestament =>
        base,
      final own when base.contains(own) => [
        own,
        ...base.where((s) => s != own),
      ],
      final own when _sameAsEng(own, book) => [...base, own],
      final own => [own, ...base],
    };
  }

  // Число глав [lasts], чей последний стих тот же, что у схемы.
  int _score(Map<int, int> lasts, VerseScheme scheme, int book) {
    final expected = lastVerses(scheme, book);

    return lasts.entries.where((e) => expected[e.key] == e.value).length;
  }

  static bool _sameLengths(Map<int, int> a, Map<int, int> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  bool _sameAsEng(VerseScheme scheme, int book) =>
      _sameLengths(lastVerses(scheme, book), lastVerses(VerseScheme.eng, book));

  /// Переводит место через таблицы SIL; книга без кода SIL — в себя.
  VerseRef _translate(VerseRef ref, _SilRef Function(_SilRef) map) {
    final code = _VrsTable._mappedCode(ref.book);
    if (code == null) {
      return ref;
    }
    final source = (code, ref.chapter, ref.verse);
    final target = map(source);
    if (target == source) {
      return ref;
    }
    final (targetCode, chapter, verse) = target;
    final book = _VrsTable._bookOf(targetCode);

    // Код SIL вне справочника книг: такого места у модуля нет.
    return book == null ? ref : VerseRef(book, chapter, verse);
  }
}

/// Соответствия мест: куда ведёт каждое и какие делят текст.
final class _Pairs {
  /// Место слева → место справа.
  final Map<_SilRef, _SilRef> forward = {};

  /// Место справа → место слева.
  final Map<_SilRef, _SilRef> inverse = {};

  // Связи: все места другой стороны, с которыми место делит текст. Пусто —
  // строки о месте есть, но все с `~`.
  final Map<_SilRef, List<_SilRef>> _rights = {};
  final Map<_SilRef, List<_SilRef>> _lefts = {};

  // Книги, из которых строки ведут в место справа.
  final Map<_SilRef, Set<String>> _sources = {};

  /// Стихи справа, с которыми делит текст стих слева [left].
  List<_SilRef> rightsOf(_SilRef left) =>
      _rights[left] ?? (_isSame(left) ? [left] : const []);

  /// Стихи слева, с которыми делит текст стих справа [right].
  List<_SilRef> leftsOf(_SilRef right) => [
    ...?_lefts[right],
    if (_isSame(right)) right,
  ];

  // Один ли это стих слева и справа, раз номер тот же: строк о нём нет.
  // Строка из другой книги не в счёт: она даёт тексту второй адрес, как
  // `BAR 6:1 = LJE 1:1`, а своя книга остаётся сама собой.
  bool _isSame(_SilRef place) =>
      !_rights.containsKey(place) &&
      _sources[place]?.contains(place.$1) != true;

  // Пары [from] и [to] по индексу; лишние стихи длинной стороны идут
  // к последнему стиху короткой. Туда — первый стих, обратно — первый
  // источник, но источник со стихом 0 уступает источнику с ненулевым.
  // [linked] — делят ли стихи текст: у строки с `~` — нет.
  void _add(List<_SilRef> from, List<_SilRef> to, {required bool linked}) {
    final count = from.length > to.length ? from.length : to.length;
    for (var i = 0; i < count; i++) {
      final a = from[i < from.length ? i : from.length - 1];
      final b = to[i < to.length ? i : to.length - 1];
      forward.putIfAbsent(a, () => b);
      final known = inverse[b];
      if (known == null || (known.$3 == 0 && a.$3 != 0)) {
        inverse[b] = a;
      }
      final rights = _rights[a] ??= [];
      final lefts = _lefts[b] ??= [];
      (_sources[b] ??= {}).add(a.$1);
      if (linked && !rights.contains(b)) {
        rights.add(b);
        lefts.add(a);
      }
    }
  }
}

/// Разобранный файл `.vrs`.
///
/// Строка `A = B` — стихи делят текст. Строка `A ~ B` — своя: у стиха здесь
/// нет текста на другой стороне, и он только открывается на соседнем.
final class _VrsTable {
  _VrsTable._(this.lastVerses, this._pairs, this.prayer);

  factory _VrsTable.parse(String text) {
    final lastVerses = <String, Map<int, int>>{};
    final pairs = _Pairs();
    final prayer = _Pairs();
    for (final raw in text.split('\n')) {
      final line = raw.split('#').first.trim();
      if (line.isEmpty) {
        continue;
      }
      final linked = !line.contains('~');
      final sides = line.split(linked ? '=' : '~');
      if (sides.length == 1) {
        _parseBook(line, raw, lastVerses);
        continue;
      }
      if (sides.length != 2) {
        throw FormatException('Строка .vrs с двумя «=» или «~»', raw);
      }
      final from = _parseSide(sides[0], raw);
      final to = _parseSide(sides[1], raw);
      if (from.first.$1 == chronicles && to.first.$1 == manasseh) {
        prayer._add(from, to, linked: linked);
      } else if (!_skipped(from.first.$1, to.first.$1)) {
        pairs._add(from, to, linked: linked);
      }
    }

    return _VrsTable._(lastVerses, pairs, prayer);
  }

  /// Код SIL 2 Паралипоменон.
  static const chronicles = '2CH';

  /// Код SIL Молитвы Манассии.
  static const manasseh = 'MAN';

  // Книги, чьи строки соответствия не берём. `PS2` и `EZA` нет
  // в справочнике. `ESG` у переводов — то вся греческая Есфирь, то одни
  // дополнения с главами 10–16, и карта схемы верна только для первой:
  // книга переводит места в себя, как книга без кода SIL.
  static const _foreignBooks = {'ESG', 'PS2', 'EZA'};

  // Код SIL книги, если таблицы схем о ней что-то говорят: у книги без кода
  // и у книги из [_foreignBooks] — `null`.
  static String? _mappedCode(int book) {
    final code = BookCatalog.byNumber(book)?.silCode ?? _secondCodes[book];

    return code == null || _foreignBooks.contains(code) ? null : code;
  }

  // Книги без кода SIL в справочнике, о которых таблицы всё же говорят
  // (`second_books_vrs.dart`).
  static const _secondCodes = {
    71: 'JDB',
    171: 'TBS',
    235: 'PSS',
    245: 'ODA',
    341: 'DNX',
    810: 'ENX',
  };
  static final _secondBooks = {
    for (final MapEntry(:key, :value) in _secondCodes.entries) value: key,
  };

  static int? _bookOf(String code) =>
      BookCatalog.bySilCode(code)?.number ?? _secondBooks[code];

  // Справочник держит Молитву Манассии, Сусанну и Вила отдельными книгами.
  // Строки `2CH = MAN` идут в карту молитвы раньше этой проверки.
  static const _separateBooks = [
    {chronicles, manasseh},
    {'DAG', 'SUS'},
    {'DAG', 'BEL'},
  ];

  static final _chapterPattern = RegExp(r'^(\d+):(\d+)$');

  static final _sidePattern = RegExp(
    r'^([A-Z0-9]{3}) (\d+):(\d+)[a-z]?(?:-(\d+)[a-z]?)?$',
  );

  /// Последние стихи глав: код книги → глава → стих.
  final Map<String, Map<int, int>> lastVerses;

  final _Pairs _pairs;

  /// Карта молитвы: 2 Пар 37 → Молитва Манассии (строки `2CH = MAN`).
  final _Pairs prayer;

  /// Место схемы → еврейская нумерация.
  Map<_SilRef, _SilRef> get forward => _pairs.forward;

  /// Еврейская нумерация → место схемы.
  Map<_SilRef, _SilRef> get inverse => _pairs.inverse;

  /// Стихи еврейской нумерации, с которыми делит текст стих схемы [verse].
  List<_SilRef> rightsOf(_SilRef verse) => _pairs.rightsOf(verse);

  /// Стихи схемы, с которыми делит текст стих еврейской нумерации [verse].
  List<_SilRef> leftsOf(_SilRef verse) => _pairs.leftsOf(verse);

  // Пара — две разные книги: строки 2CH = 2CH остаются.
  static bool _skipped(String a, String b) =>
      _foreignBooks.contains(a) ||
      _foreignBooks.contains(b) ||
      a != b &&
          _separateBooks.any((pair) => pair.contains(a) && pair.contains(b));

  // Строка вида `GEN 1:31 2:25 …`.
  static void _parseBook(
    String line,
    String raw,
    Map<String, Map<int, int>> lastVerses,
  ) {
    final parts = line.split(RegExp(r'\s+'));
    final chapters = <int, int>{};
    for (final part in parts.skip(1)) {
      final match = _chapterPattern.firstMatch(part);
      if (match == null) {
        throw FormatException('Строка книги .vrs', raw);
      }
      chapters[int.parse(match[1]!)] = int.parse(match[2]!);
    }
    lastVerses.putIfAbsent(parts.first, () => {}).addAll(chapters);
  }

  // Сторона вида `PSA 9:22-39`; буквы частей стиха отбрасываются.
  static List<_SilRef> _parseSide(String side, String raw) {
    final match = _sidePattern.firstMatch(side.trim());
    if (match == null) {
      throw FormatException('Сторона соответствия .vrs', raw);
    }
    final book = match[1]!;
    final chapter = int.parse(match[2]!);
    final first = int.parse(match[3]!);
    final last = match[4] == null ? first : int.parse(match[4]!);
    if (last < first) {
      throw FormatException('Обратный диапазон стихов .vrs', raw);
    }

    return [for (var v = first; v <= last; v++) (book, chapter, v)];
  }
}
