import 'dart:math';

import 'package:hisbible_format/src/books/book_catalog.dart';
import 'package:hisbible_format/src/books/book_info.dart';
import 'package:hisbible_format/src/refs/verse_ref.dart';
import 'package:hisbible_format/src/versification/book_schemes.dart';
import 'package:hisbible_format/src/versification/corrections_vrs.dart';
import 'package:hisbible_format/src/versification/dutch_vrs.dart';
import 'package:hisbible_format/src/versification/eng_deutero_vrs.dart';
import 'package:hisbible_format/src/versification/former_vrs.dart';
import 'package:hisbible_format/src/versification/greek_order_vrs.dart';
import 'package:hisbible_format/src/versification/lxx_daniel_vrs.dart';
import 'package:hisbible_format/src/versification/named_vrs.dart';
import 'package:hisbible_format/src/versification/rso_deutero_vrs.dart';
import 'package:hisbible_format/src/versification/second_books_vrs.dart';
import 'package:hisbible_format/src/versification/vrs_data.dart';
import 'package:hisbible_format/src/versification/vulgate_vrs.dart';

/// Место внутри таблиц SIL: код книги SIL, глава, стих.
typedef _SilRef = (String, int, int);

// Где стих относительно пар своей главы: у него своя пара, он раньше первого
// стиха с парой или после одного из них.
enum _Side { exact, before, after }

/// Перевод мест между схемами нумерации SIL и распознавание схемы книг.
///
/// Каноническая схема — [VerseScheme.eng]. Переход идёт через еврейскую
/// нумерацию, в которую ведут соответствия каждого файла `.vrs`; таблицы
/// [VerseScheme.greek], [VerseScheme.greekalt], [VerseScheme.engalt],
/// [VerseScheme.engalt2] и [VerseScheme.dutch] ведут сразу в каноническую.
final class Versification {
  Versification._(
    this._tables,
    this._direct,
    this._chapters,
    this._named, {
    required this._canonOnly,
  });

  /// Разбирает файлы `.vrs`; схема без файла переводится тождественно.
  ///
  /// [direct] — пары схем, которые ведут сразу в каноническую и сильнее
  /// их файлов. [canonical] — целые главы схем, сверенные сразу
  /// с канонической: и места, и связи этих глав — только отсюда. [named] —
  /// пары двух схем, связанные поимённо, минуя общий счёт: у стиха, который
  /// там назван, место и связи в этой паре схем — только оттуда. При
  /// [canonOnly] места ведёт только канон, без прямых путей ([between],
  /// [secondBetween], [lostMainVerse]).
  factory Versification.fromVrs(
    Map<VerseScheme, String> files, {
    Map<VerseScheme, String> direct = const {},
    Map<VerseScheme, String> canonical = const {},
    Map<(VerseScheme, VerseScheme), String> named = const {},
    bool canonOnly = false,
  }) {
    return Versification._(
      {
        for (final scheme in VerseScheme.values)
          scheme: _VrsTable.parse(
            '${files[scheme] ?? ''}\n$secondBooksLengths\n'
            '${scheme == VerseScheme.lxx ? odesFromOne : odesLengths}',
            // Таблица, которой нет в файлах, своя целиком.
            canonical: !scheme.inFiles,
          ),
      },
      {
        for (final scheme in {...canonical.keys, ...direct.keys})
          scheme: _VrsTable.parse(
            '${canonical[scheme] ?? ''}\n${direct[scheme] ?? ''}',
            canonical: true,
          ),
      },
      {
        for (final MapEntry(:key, :value) in canonical.entries)
          key: _VrsTable.parse(value, canonical: true),
      },
      {
        for (final MapEntry(:key, :value) in named.entries)
          key: _VrsTable.parse(value, canonical: true)._pairs,
      },
      canonOnly: canonOnly,
    );
  }

  /// Шесть схем SIL из `vrs_data.dart`; разбираются при первом обращении.
  /// К `eng` и `rso` дописаны свои соответствия неканонических книг
  /// (`eng_deutero_vrs.dart`, `rso_deutero_vrs.dart`); у `eng` они стоят
  /// первыми, чтобы победить строку SIL `BAR 6:1-73 = LJE 1:1-73`. Поправки
  /// к `eng`, `rso`, `rsc` и `vul` — в `corrections_vrs.dart`. Таблицы `greek`
  /// и `greekalt` — свои целиком (`greek_order_vrs.dart`), как и `dutch`
  /// (`dutch_vrs.dart`). К `lxx` дописаны строки Даниила
  /// (`lxx_daniel_vrs.dart`). Главы Вульгаты (`vulgate_vrs.dart`) и Нав 9
  /// Септуагинты сверены сразу с каноническим
  /// счётом, а стихи, которые общий счёт сводит не по тексту, — друг с другом
  /// (`named_vrs.dart`).
  static final Versification standard = Versification.fromVrs(
    _standardFiles,
    direct: {
      ..._splitDirect,
      VerseScheme.org: orgDirectVrs,
      VerseScheme.rso: '$rsoDirectVrs\n$rsoHalvesDirectVrs\n$splitDirectVrs',
      VerseScheme.vul: '$vulEsdrasDirectVrs\n$splitDirectVrs',
    },
    canonical: const {
      VerseScheme.vul: vulgateVrs,
      VerseScheme.lxx: '$lxxOwnVrs\n$lxxProverbsVrs',
      VerseScheme.rsc: rscOwnVrs,
    },
    named: namedVrs,
  );

  /// Таблицы, по которым места переводила версия 0.31, и только через канон:
  /// прямых путей мимо него тогда не было. Нужны месту, записанному раньше
  /// в одном переводе, а показанному в другом: какой стих видел читатель,
  /// говорят только они.
  ///
  /// Составлены из строк той версии, а не из нынешних с поправкой: новая
  /// строка `standard` сюда не попадает, и `former_test.dart` это сверяет.
  /// Таблицы `greek` и `greekalt` — нынешние: места в главах, которых в той
  /// версии не было, она и не записывала.
  static final Versification former = Versification.fromVrs(
    {
      VerseScheme.eng:
          '$formerEngVrs\n$engDeuteroVrs\n$engNumbers26Vrs\n$engSplitVrs\n'
          '$engActsVrs\n$_engFixed\n$engSameVerseVrs\n$engDeuteroLengths',
      VerseScheme.org: orgVrs,
      VerseScheme.rso:
          '$formerRsoVrs\n$numbers26Vrs\n$_rsoIsaiah\n$rsoDanielVrs\n'
          '$rsoDeuteroVrs',
      VerseScheme.rsc: _standardFiles[VerseScheme.rsc]!,
      VerseScheme.lxx: '$lxxDanielVrs\n$lxxVrs',
      VerseScheme.vul: '$numbers26Vrs\n$vulMatthew17Vrs\n$_vulSong',
      VerseScheme.greek: greekOrderVrs,
      VerseScheme.greekalt: greekAltOrderVrs,
    },
    direct: _splitDirect,
    canonOnly: true,
  );

  static final Map<VerseScheme, String> _standardFiles = {
    VerseScheme.eng:
        '$engDeuteroVrs\n$engNumbers26Vrs\n$engKings22Vrs\n'
        '$engChronicles12Vrs\n$engSplitVrs\n'
        '$engActsVrs\n$engCorinthiansVrs\n'
        '$_engFixed\n'
        '$engSameVerseVrs\n$engDeuteroLengths',
    VerseScheme.org: _orgFixed,
    VerseScheme.rso: '$numbers26Vrs\n$_rsoFixed\n$rsoDanielVrs\n$rsoDeuteroVrs',
    VerseScheme.rsc: '$numbers26Vrs\n$rscVrs',
    VerseScheme.lxx:
        '$lxxDanielVrs\n$lxxDaniel6Vrs\n$lxxSongVrs\n$lxxJeremiahVrs\n'
        '$lxxVrs\n$lxxJeremiahGapsVrs',
    VerseScheme.vul:
        '$numbers26Vrs\n$vulMatthew17Vrs\n$vulEzraVrs\n'
        '$vulDanielVrs\n$_vulFixed\n$_vulPsalmLengths',
    VerseScheme.greek: greekOrderVrs,
    VerseScheme.greekalt: greekAltOrderVrs,
    VerseScheme.engalt: engAltVrs,
    VerseScheme.engalt2: engAlt2Vrs,
    VerseScheme.dutch: dutchVrs,
  };

  static const Map<VerseScheme, String> _splitDirect = {
    VerseScheme.rso: '$rsoDirectVrs\n$splitDirectVrs',
    VerseScheme.rsc: splitDirectVrs,
    VerseScheme.vul: splitDirectVrs,
  };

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
  static final String _vulSong = _fixed(
    vulVrs,
    'DAG 3:52-23 = S3Y 1:30-31',
    'DAG 3:52-53 = S3Y 1:30-31',
  );

  // А песни в Дан 3 SIL даёт счёт из 67 стихов, которого нет ни у кого.
  // Псалмы 115 и 147 издания считают с единицы, как у `rsc` и `lxx`, а не
  // продолжают английский.
  static final String _vulFixed = _fixed(
    _fixed(
      _fixed(
        _vulSong,
        'PSA 115:10-19 = PSA 116:10-19',
        'PSA 115:0 = PSA 116:10\nPSA 115:1-10 = PSA 116:10-19',
      ),
      'PSA 147:12-20 = PSA 147:12-20',
      'PSA 147:0 = PSA 147:12\nPSA 147:1-9 = PSA 147:12-20',
    ),
    'DAN 3:24-90 = S3Y 1:1-67',
    vulSongVrs.trim(),
  );

  // Последние стихи этих псалмов: SIL считает их до 19 и 20.
  static const _vulPsalmLengths = 'PSA 115:10 147:9';

  // Песнь из 67 стихов у SIL посчитана как у KJV, где их 68 ([orgSongVrs]).
  static final String _orgFixed = _fixed(orgVrs, '''
S3Y 1:1-29 = DAG 3:24-52
S3Y 1:30-31 = DAG 3:52-53
S3Y 1:33 = DAG 3:54
S3Y 1:32 = DAG 3:55
S3Y 1:34-35 = DAG 3:56-57
S3Y 1:37 = DAG 3:58
S3Y 1:36 = DAG 3:59
S3Y 1:38-68 = DAG 3:60-90
''', orgSongVrs);

  // Опечатка `rso.vrs.txt`: у той же строки в `rsc.vrs.txt` — `ISA 3:21-26`,
  // и 3:16-21 уже заняты своими стихами.
  static final String _rsoIsaiah = _fixed(
    rsoVrs,
    'ISA 3:20-25 = ISA 3:16-21',
    'ISA 3:20-25 = ISA 3:21-26',
  );

  // Диапазон Пс 115 начат с нуля и сдвигал стихи на один; у `rsc` и `lxx`
  // начало псалма — отдельной строкой. А в Дан 3 у Синодального бездны (54)
  // стоят раньше престола (55), наоборот против греческого.
  static final String _rsoFixed = _fixed(
    _fixed(
      _rsoIsaiah,
      'PSA 115:0-10 = PSA 116:10-19',
      'PSA 115:0 = PSA 116:10\nPSA 115:1-10 = PSA 116:10-19',
    ),
    'DAN 3:24-90 = DAG 3:24-90',
    'DAN 3:24-53 = DAG 3:24-53\nDAN 3:54 = DAG 3:55\n'
        'DAN 3:55 = DAG 3:54\nDAN 3:56-90 = DAG 3:56-90',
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

  // Ведёт ли места только канон, как в версии 0.31 ([former]).
  final bool _canonOnly;

  // Пары вторых книг в каноне: книга → её место → место основной, и обратно;
  // `toCommon` и `fromCommon` — то же с общим стихом вместо канонического.
  late final ({
    Map<int, Map<VerseRef, VerseRef>> toMain,
    Map<int, Map<VerseRef, VerseRef>> toSecond,
    Map<VerseRef, _SilRef> toCommon,
    Map<int, Map<_SilRef, VerseRef>> fromCommon,
  })
  _pairs = _readPairs();

  ({
    Map<int, Map<VerseRef, VerseRef>> toMain,
    Map<int, Map<VerseRef, VerseRef>> toSecond,
    Map<VerseRef, _SilRef> toCommon,
    Map<int, Map<_SilRef, VerseRef>> fromCommon,
  })
  _readPairs() {
    final toMain = <int, Map<VerseRef, VerseRef>>{};
    final toSecond = <int, Map<VerseRef, VerseRef>>{};
    final toCommon = <VerseRef, _SilRef>{};
    final fromCommon = <int, Map<_SilRef, VerseRef>>{};
    // Стих источника → последний стих второй книги с этой парой.
    final seconds = <int, Map<_SilRef, VerseRef>>{};
    // Из двух пар об одном стихе действует первая.
    final lines = _canonOnly
        ? '$formerSecondPairs$secondBooksPairs'
        : secondBooksPairs;
    for (final line in lines.trim().split('\n')) {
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
        toCommon.putIfAbsent(place, () => original);
        fromCommon
            .putIfAbsent(place.book, () => {})
            .putIfAbsent(original, () => place);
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

    return (
      toMain: toMain,
      toSecond: toSecond,
      toCommon: toCommon,
      fromCommon: fromCommon,
    );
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

  // Главы схем файлов, чьи связи ведут сразу в каноническую.
  final Map<VerseScheme, _VrsTable> _chapters;

  // Пары схем, связанные поимённо: слева — первая схема ключа.
  final Map<(VerseScheme, VerseScheme), _Pairs> _named;

  // Что о стихе [verse] схемы [from] говорят поимённые пары со схемой [to]:
  // его место и стихи, с которыми он делит текст; `null` — не говорят.
  ({_SilRef place, List<_SilRef> links})? _namedOf(
    _SilRef verse,
    VerseScheme from,
    VerseScheme to,
  ) {
    if (_named[(from, to)] case final pairs?) {
      final place = pairs.forward[verse];

      return place == null
          ? null
          : (place: place, links: pairs._rights[verse]!);
    }
    final pairs = _named[(to, from)];
    final place = pairs?.inverse[verse];

    return place == null ? null : (place: place, links: pairs!._lefts[verse]!);
  }

  // Таблица связей стиха [verse] схемы [scheme], которая ведёт сразу
  // в каноническую; `null` — его связи в файле.
  _VrsTable? _canonicalOf(VerseScheme scheme, _SilRef verse) {
    if (!scheme.inFiles) {
      return _tables[scheme];
    }
    final table = _chapters[scheme];

    return table != null && table.chapters.contains((verse.$1, verse.$2))
        ? table
        : null;
  }

  // Таблица, которая ведёт из схемы [scheme] сразу в каноническую; `null` —
  // такой нет.
  _VrsTable? _directOf(VerseScheme scheme) =>
      scheme.inFiles ? _direct[scheme] : _tables[scheme];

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
  ///
  /// Песнь трёх отроков схемы [VerseScheme.greek] и [VerseScheme.greekalt],
  /// а Вила — [VerseScheme.engalt] считают и отдельной книгой, и внутри
  /// Даниила; место — в отдельной, а с [within] — в названной книге.
  VerseRef fromCanonical(
    VerseRef ref,
    VerseScheme to, {
    ManassehHome manasseh = ManassehHome.book,
    int? within,
  }) {
    if (to == VerseScheme.eng && manasseh == ManassehHome.book) {
      return ref;
    }

    return _translate(ref, (r) {
      final direct = _directOf(to)?.inverseOf(
        _common(r),
        within: within == null ? null : _VrsTable._mappedCode(within),
      );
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

  /// Место [ref] схемы [from] в схеме [to] прямо через общий стих, а не через
  /// канон, — там, где канон стих теряет или пара схем связана поимённо
  /// (`named_vrs.dart`); прочие места — `null`, их ведут [toCanonical]
  /// и [fromCanonical].
  ///
  /// Так же — там, где стих канона вмещает по нескольку стихов с обеих сторон
  /// или стих с тем же номером у [to] держит другой текст: место — стих,
  /// связанный таблицами ([versesIn]).
  ///
  /// Английский Тов 5:8 вмещает общие 5:8 и 5:9, и место из канона
  /// возвращается первым из них: греческий 5:9 открылся бы в Синодальном
  /// на 5:8. Молитва Манассии идёт по своей карте: прямое место
  /// у неё — связанный этой картой стих там, где канон открывает другой.
  VerseRef? between(VerseRef ref, VerseScheme from, VerseScheme to) {
    final code = _VrsTable._mappedCode(ref.book);
    if (_canonOnly || code == null || ref.verse == 0 || from == to) {
      return null;
    }
    final verse = (code, ref.chapter, ref.verse);
    if (_namedOf(verse, from, to) case final named?) {
      return _refOf(named.place);
    }
    if (from == VerseScheme.eng) {
      return null;
    }
    // Молитва Манассии идёт по своей карте, мимо общего стиха.
    if (_prayerToCanonical(verse, from, ManassehHome.book) != null) {
      return _linkedBetween(ref.whole, verse, from, to, null);
    }
    final common = _isDirect(from) && _directOf(from)?.forward[verse] == null
        ? _fromCommon(_tables[from]!.forward[verse] ?? verse, to)
        : null;

    return _linkedBetween(ref.whole, verse, from, to, common) ?? common;
  }

  // Стих схемы [to], связанный таблицами со стихом [ref] схемы [from]
  // ([versesIn]), когда другие пути — [common] через общий стих, тот же номер
  // или канон — приводят к чужому; `null` — не приводят.
  //
  // Стих канона вмещает по нескольку стихов с обеих сторон: Сир 23:11 —
  // это 23:12–14 Вульгаты и 23:11–13 Синодального. Канон вернул бы первый
  // из них, а совпавший номер — чужой. То же в Притчах: 13:14 — это 13:15
  // Синодального, хотя 13:14 есть и у него. А номера Иер 32:4 у Септуагинты
  // нет вовсе: эти слова — её 39:4.
  //
  // Начало главы — не стих: надписание псалма в него и ведёт. Книга остаётся
  // той же: у Песни трёх отроков есть ещё и адрес в Данииле.
  VerseRef? _linkedBetween(
    VerseRef ref,
    _SilRef verse,
    VerseScheme from,
    VerseScheme to,
    VerseRef? common,
  ) {
    final links = versesIn(ref, from, to);
    if (links.isEmpty) {
      return null;
    }
    final canonical = toCanonical(ref, from);
    final sameNumber =
        _inChapter(to, verse) && toCanonical(ref, to) == canonical;
    final place = fromCanonical(canonical, to);
    final other = common ?? (sameNumber ? ref : place);

    if (other.verse == 0 || links.contains(other)) {
      return null;
    }

    return links.contains(place)
        ? place
        : links.where((verse) => verse.book == place.book).firstOrNull;
  }

  /// Общий стих места [ref] схемы [from], когда канон его теряет: стих канона
  /// вмещает несколько общих, и [ref] — не первый из них. Иначе `null`. Два
  /// места с одним стихом канона и разными общими — разные стихи.
  VerseRef? lostVerse(VerseRef ref, VerseScheme from) {
    final code = _VrsTable._mappedCode(ref.book);
    if (code == null || ref.verse == 0 || !_isDirect(from)) {
      return null;
    }
    final verse = (code, ref.chapter, ref.verse);
    if (_directOf(from)?.forward[verse] != null) {
      return null;
    }

    return _lost(_tables[from]!.forward[verse] ?? verse);
  }

  /// То же для стиха [ref] второй книги ([mainPlaceOf]): общий стих основной.
  VerseRef? lostMainVerse(VerseRef ref) =>
      switch (_canonOnly ? null : _pairs.toCommon[ref.whole]) {
        final common? => _lost(common),
        null => null,
      };

  VerseRef? _lost(_SilRef common) {
    final canonical = _eng.inverse[common] ?? common;

    return (_eng.forward[canonical] ?? canonical) == common
        ? null
        : _refOf(common);
  }

  /// Стих второй книги [book], которому отвечает место [ref] основной
  /// в схеме [from] ([placeInSecond]), — прямо через общий стих, как
  /// [between]; `null` — вести через канон.
  VerseRef? secondBetween(VerseRef ref, VerseScheme from, int book) {
    final code = _VrsTable._mappedCode(ref.book);
    if (code == null || ref.verse == 0 || !_isDirect(from)) {
      return null;
    }
    final verse = (code, ref.chapter, ref.verse);
    if (_directOf(from)?.forward[verse] != null) {
      return null;
    }
    final common = _tables[from]!.forward[verse] ?? verse;

    return _isShared(common)
        ? (_pairs.fromCommon[book] ?? const {})[common]
        : null;
  }

  // Ведёт ли таблица схемы в общий стих мимо канона: `eng` — сам канон,
  // схемы, которых нет в файлах, ведут сразу в него.
  bool _isDirect(VerseScheme scheme) =>
      !_canonOnly && scheme.inFiles && scheme != VerseScheme.eng;

  // Вмещает ли стих канона, где стоит общий стих [common], ещё и другой:
  // тогда из канона возвращается первый из них.
  bool _isShared(_SilRef common) {
    final canonical = _eng.inverse[common] ?? common;

    return _eng.rightsOf(canonical).length > 1 ||
        (_eng.forward[canonical] ?? canonical) != common;
  }

  // Общий стих [common], который в каноне не один, в схеме [to]; `null` —
  // один, или в [to] такого стиха нет.
  VerseRef? _fromCommon(_SilRef common, VerseScheme to) {
    if (!_isDirect(to) ||
        !_isShared(common) ||
        _directOf(to)?.inverse[_eng.inverse[common] ?? common] != null) {
      return null;
    }
    // Совпавший номер без строки таблицы — ещё не тот же стих.
    final table = _tables[to]!;
    final own = table.inverse[common] ?? common;

    return table.leftsOf(common).contains(own) && _inChapter(to, own)
        ? _refOf(own)
        : null;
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
  /// поимённо ([apartVerses]) или связи стиха названы целиком
  /// (`named_vrs.dart`). У текста с двумя адресами (Послание Иеремии —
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
    final code = _VrsTable._mappedCode(ref.book) ?? _greekEstherOf(ref.book);
    if (code == null || ref.verse == 0) {
      return const [];
    }
    final verse = (code, ref.chapter, ref.verse);
    final prayer = _prayerVersesIn(verse, from, to, manasseh, toManasseh);
    final found =
        prayer ??
        _namedOf(verse, from, to)?.links.toSet() ??
        {
          for (final place in _versesIn(verse, from, to))
            // О самой греческой Есфири таблицы файлов молчат: её связи —
            // только с главами Есфири у Вульгаты и с главами своего счёта.
            if (place.$1 == _greekEsther
                ? code != _greekEsther ||
                      _countsEsther(from, verse) ||
                      _countsEsther(to, place)
                : _inChapter(to, place) && _namedOf(place, to, from) == null)
              place,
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

  // Говорит ли таблица схемы о главе греческой Есфири, где стоит [place].
  bool _countsEsther(VerseScheme scheme, _SilRef place) =>
      !scheme.inFiles &&
      _tables[scheme]!.chapters.contains((_greekEsther, place.$2));

  // Есть ли такой стих в схеме: о нём говорит строка её таблицы (издания
  // бывают длиннее, как Тов 10:13 у Брентона) или он не дальше конца главы;
  // книга без длин в её файле не проверяется, кроме [meetingVerse].
  bool _inChapter(VerseScheme scheme, _SilRef place) {
    final (code, chapter, verse) = place;
    final table = _tables[scheme]!;
    final lasts = table.lastVerses[code];

    return lasts == null && place != meetingVerse ||
        verse <= (lasts?[chapter] ?? 0) ||
        table.forward.containsKey(place) ||
        scheme.inFiles && _canonicalOf(scheme, place) != null;
  }

  Set<_SilRef> _versesIn(_SilRef verse, VerseScheme from, VerseScheme to) {
    final own = _canonicalOf(from, verse);
    final found = <_SilRef>{};
    if (own == null && to.inFiles) {
      found.addAll(_versesByFiles(verse, from, to));
      if (!_chapters.containsKey(to)) {
        return found;
      }
      found.removeWhere((place) => _canonicalOf(to, place) != null);
    }
    // Остальное ведёт сразу в канон: общий стих — его. У Послания Иеремии
    // в каноне два адреса ([_canonicalAddresses]), и стихи берутся по обоим.
    final canonical = {
      ...switch (own) {
        final own? => own.rightsOf(verse),
        null when from == VerseScheme.eng => [verse],
        null => _versesIn(verse, from, VerseScheme.eng),
      }.map(_common),
    };
    for (final common in canonical) {
      final addresses = _canonicalAddresses(common);
      found.addAll(
        _shares(
          verse,
          from == VerseScheme.eng
              ? addresses
              : own == null
              ? _versesIn(common, VerseScheme.eng, from)
              : {for (final address in addresses) ...own.leftsOf(address)},
          switch (to) {
            VerseScheme.eng => addresses,
            // Из файла стихи схемы [to] уже взяты, если они там.
            _ when own != null && to.inFiles => _versesIn(
              common,
              VerseScheme.eng,
              to,
            ),
            _ => {
              for (final address in addresses)
                for (final place in (_chapters[to] ?? _tables[to]!).leftsOf(
                  address,
                ))
                  if (_canonicalOf(to, place) != null) place,
            },
          },
        ),
      );
    }

    return found;
  }

  // Послание Иеремии в каноне — и глава 6 Варуха, и своя книга, стих в стих.
  static List<_SilRef> _canonicalAddresses(_SilRef common) => [
    common,
    if (common case ('BAR', _letterChapter, final verse)) ('LJE', 1, verse),
  ];

  // Связи через общий стих файлов SIL.
  Set<_SilRef> _versesByFiles(_SilRef verse, VerseScheme from, VerseScheme to) {
    final source = _tables[from]!;
    final target = _tables[to]!;

    return {
      for (final common in source.rightsOf(verse))
        ..._shares(
          verse,
          {
            for (final address in _addressesOf(common))
              ...source.leftsOf(address),
          },
          {
            for (final address in _addressesOf(common))
              ...target.leftsOf(address),
          },
        ),
    }..removeWhere((place) => _apart(verse, from, place, to));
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
    VerseScheme to,
    ManassehHome home,
    ManassehHome toHome,
  ) {
    final (code, chapter, _) = verse;
    final in37 = _prayerPlace(verse, from, home);
    if (in37 == null && code != _VrsTable.manasseh) {
      return null;
    }
    // Книга MAN сама бывает со своим счётом.
    final commons = in37 == null
        ? _canonicalOf(from, verse)?.rightsOf(verse) ?? [verse]
        : _rso.prayer.rightsOf(in37);
    Iterable<_SilRef> placesOf(
      _SilRef common,
      VerseScheme scheme, {
      required int? chapter,
    }) => [
      if (chapter == null)
        ..._canonicalOf(scheme, common)?.leftsOf(common) ?? [common]
      else
        for (final (code, _, verse) in _rso.prayer.leftsOf(common))
          if (code == _VrsTable.chronicles)
            (code, chapter, chapter == 36 ? verse + _chronicles36Last : verse),
    ];

    return {
      for (final common in commons)
        ..._shares(
          verse,
          placesOf(common, from, chapter: in37 == null ? null : chapter),
          placesOf(
            common,
            to,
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
    canonical: ref,
  );

  // Послание Иеремии со схемой `eng` само себе канон; счёт в нём тот же, что
  // в Варухе 6, и таблицы говорят о нём.
  static _SilRef _common(_SilRef canonical) => switch (canonical) {
    ('LJE', 1, final verse) => ('BAR', _letterChapter, verse),
    _ => canonical,
  };

  /// Совпал ли у места [place] схемы [scheme] с каноническим местом
  /// [canonical] один только номер: главы схем, которых нет в файлах,
  /// записаны в таблице стих за стихом, и о месте, которого в ней нет, номер
  /// ничего не говорит. Иер 29:1 общего счёта — письмо пленникам, а 29:1
  /// греческой главы — слово о филистимлянах; письмо стоит в 36:1.
  bool isNumberOnly(VerseRef canonical, VerseRef place, VerseScheme scheme) {
    final code = _VrsTable._mappedCode(canonical.book);
    if (_canonOnly ||
        scheme.inFiles ||
        code == null ||
        place.whole != canonical.whole) {
      return false;
    }
    final chapter = canonical.chapter;
    final verse = max(canonical.verse, 1);
    final table = _tables[scheme]!;

    return table.chapters.contains((code, chapter)) &&
        table.inverse[_common((code, chapter, verse))] == null;
  }

  /// Книга Библии со схемами [schemes], в чьей нумерации искать каноническое
  /// место [ref]: его собственная, а для Варуха 6 у Библии, где Варуха нет или
  /// в нём пять глав, — Послание Иеремии, если оно в ней есть; и наоборот, для
  /// Послания — Варух, если в нём есть шестая глава. Дополнения к Есфири,
  /// которые Библия держит в самой Есфири по счёту Вульгаты, — в ней, если
  /// книги дополнений у Библии нет. Неемия у Библии, где она — главы 11–23
  /// Ездры (Брентон), — в Ездре; в сборнике эти главы бывают из другого
  /// перевода, чем первые десять, и схему спрашивают у них. Версия 0.31
  /// ([former]) искала в другой книге одно Послание, и то без Варуха: на прочих
  /// местах читатель видел, что книги или главы нет.
  int bookOf(VerseRef ref, BookSchemes schemes) {
    final books = schemes.schemes;
    final book = ref.book;
    // О главах Варуха Библия может и не говорить: тогда он с Посланием.
    final letterApart =
        !books.containsKey(_baruch) ||
        !_canonOnly &&
            !(schemes.lastVerses[_baruch]?.containsKey(_letterChapter) ?? true);
    if (book == _baruch &&
        ref.chapter == _letterChapter &&
        letterApart &&
        books.containsKey(_letter)) {
      return _letter;
    }
    if (books.containsKey(book) || _canonOnly) {
      return book;
    }
    if (book == _letter) {
      return schemes.lastVerses[_baruch]?.containsKey(_letterChapter) ?? false
          ? _baruch
          : book;
    }
    if (book == _esg) {
      return ref.chapter >= _estherAdditions &&
              schemes.ofChapter(_est, _vulgateEsther(ref)) == VerseScheme.vul
          ? _est
          : book;
    }
    if (book == _nehemiah && books.containsKey(_ezra)) {
      for (final scheme in {
        schemes.of(_ezra),
        ...?schemes.chapters[_ezra]?.values,
      }) {
        final place = fromCanonical(ref, scheme);
        // Греческая Ездра бывает и из десяти глав: схема у неё та же, а глав
        // Неемии в ней нет.
        if (place.book == _ezra &&
            schemes.ofChapter(_ezra, place.chapter) == scheme &&
            (schemes.lastVerses[_ezra]?.containsKey(place.chapter) ?? true)) {
          return _ezra;
        }
      }
    }

    return book;
  }

  // Глава Есфири у Вульгаты, где стоит место [ref] греческой Есфири. Схему
  // спрашивают у неё: в сборнике главы 11–16 бывают из другого перевода, чем
  // глава 10.
  int _vulgateEsther(VerseRef ref) {
    final place = fromCanonical(
      ref.verse == 0 ? VerseRef(ref.book, ref.chapter, 1) : ref.whole,
      VerseScheme.vul,
    );

    return place.book == _est ? place.chapter : _estherAdditions;
  }

  /// Место в Библии со схемами [schemes], которое ищут по схеме книги
  /// [book], а затем по схемам глав: правило — у [fromCanonicalIn]. [by] —
  /// это место по одной схеме. Место, которое схема оставила в Варухе 6,
  /// когда Послание Иеремии там своей книгой, — тот же стих Послания: так
  /// у схемы `eng`, где Послание считает стихи, как эта глава. И наоборот.
  ///
  /// [canonical] — само место: у главы, где с ним совпал один только номер
  /// ([isNumberOnly]), его не берут.
  VerseRef placeIn(
    BookSchemes schemes,
    int book,
    VerseRef Function(VerseScheme scheme) by, {
    required VerseRef canonical,
  }) {
    VerseRef at(VerseScheme scheme) {
      final place = by(scheme);
      if (book == _letter && bookOf(place, schemes) == _letter) {
        return VerseRef(_letter, 1, place.verse, place.part);
      }

      return place.book == _letter && bookOf(place, schemes) == _baruch
          ? _inBaruch(place, scheme, canonical)
          : place;
    }

    final scheme = schemes.of(book);
    if (_byChapters(canonical, schemes, book, scheme, at) case final there?) {
      return there;
    }
    final place = at(scheme);

    if (place.book == book) {
      // Глава, куда привёл счёт книги, считает по-своему, а стиха, который
      // нужен, в издании нет: конец главы, где он стоял бы, — ближе, чем
      // чужой стих с его номером. Версия 0.31 открывала чужой.
      return _canonOnly || schemes.ofChapter(book, place.chapter) == scheme
          ? place
          : _byChapters(canonical, schemes, book, scheme, at, pastEnd: true) ??
                place;
    }
    if (_byChapters(canonical, schemes, place.book, scheme, at)
        case final there?) {
      return there;
    }

    // Неемию ищут в Ездре, а стиха в её главе нет.
    return book == _ezra && place.book == _nehemiah
        ? _byChapters(canonical, schemes, book, scheme, at, pastEnd: true) ??
              place
        : place;
  }

  // Стих [place] Послания Иеремии схемы [scheme] — место [ref] канона —
  // в главе 6 её Варуха: по строкам схемы (`vul`, `greek`), а где их нет,
  // глава считает стихи, как канон.
  VerseRef _inBaruch(VerseRef place, VerseScheme scheme, VerseRef ref) {
    final own = fromCanonical(ref, scheme, within: _baruch);

    if (own.book == _baruch) {
      // У греческого порядка строки обеих книг одни, а канон сводит стихи.
      return scheme.inFiles
          ? own
          : VerseRef(_baruch, _letterChapter, place.verse, place.part);
    }

    return VerseRef(
      _baruch,
      _letterChapter,
      toCanonical(place, scheme).verse,
      place.part,
    );
  }

  // Место по первой из схем глав книги [book], которая кладёт его в свою
  // главу и в стих, который в ней есть; [scheme] — схема книги, её среди них
  // не пробуют. С [pastEnd] годится и стих за концом главы: так Неем 4:6
  // у Брентона, где этого стиха нет, — конец Езд 13, и в сборнике тоже.
  VerseRef? _byChapters(
    VerseRef canonical,
    BookSchemes schemes,
    int book,
    VerseScheme scheme,
    VerseRef Function(VerseScheme scheme) by, {
    bool pastEnd = false,
  }) {
    for (final other in {...?schemes.chapters[book]?.values}..remove(scheme)) {
      final there = by(other);
      final last = schemes.lastVerses[book]?[there.chapter];
      if (there.book == book &&
          schemes.ofChapter(book, there.chapter) == other &&
          !isNumberOnly(canonical, there, other) &&
          (last == null || pastEnd || there.verse <= last)) {
        return there;
      }
    }

    return null;
  }

  /// Лежит ли место [ref] в главе, чью нумерацию сменили таблицы версии
  /// 0.30 или позже: место, сохранённое раньше, там может быть другим
  /// ([former]).
  static bool isRenumbered(VerseRef ref) =>
      _renumbered[ref.book]?.contains(ref.chapter) ?? false;

  static final Map<int, Set<int>> _renumbered = {
    for (final MapEntry(key: code, value: chapters) in {
      'GEN': {22, 37, 43},
      'EXO': {5, 6, 22, 25, 28, 35, 36, 37, 38, 39, 40},
      'LEV': {6, 7, 8, 14},
      'NUM': {1, 12, 15, 17, 26, 27},
      'DEU': {5, 24, 29},
      'JOS': {8, 9, 19, 20, 21, 24},
      'JDG': {5},
      '1SA': {20, 21},
      '1KI': {7, 8, 11, 20, 21, 22},
      '1CH': {12},
      'EZR': {17},
      'NEH': {3, 4, 7, 8, 9},
      'EST': {10, 11, 12, 13, 14, 15, 16},
      'JOB': {16, 39, 40, 41},
      // LXX2012 считает по-своему весь Псалтирь.
      'PSA': {for (var psalm = 1; psalm <= 151; psalm++) psalm},
      'PRO': {13, 18, 24, 29, 31},
      'SNG': {5, 6, 7},
      'ISA': {3, 8, 9, 45, 46, 64},
      'JER': {9, 25, 29, 30, 32, 33, 37, 39, 46},
      'LAM': {3},
      'EZK': {7, 21},
      'DAN': {3, 4, 5, 6, 13, 14},
      'HOS': {1, 2, 6},
      'AMO': {6},
      'JON': {2},
      'MIC': {5},
      'HAG': {2},
      'ZEC': {3},
      'MAL': {3},
      'S3Y': {1},
      'BEL': {1},
      'JDT': {for (var chapter = 1; chapter <= 16; chapter++) chapter},
      'TOB': {for (var chapter = 1; chapter <= 14; chapter++) chapter},
      'WIS': {2, 4, 5, 6, 9, 10, 16, 17, 19},
      'SIR': {for (var chapter = 1; chapter <= 51; chapter++) chapter},
      '1ES': {1, 2, 3, 4, 5, 6, 8, 9},
      '2ES': {7, 8, 9, 10, 14, 16},
      '1MA': {1, 5, 10, 11, 12, 13},
      '2MA': {8, 12, 15},
      '3MA': {1, 2, 7},
      'ESG': {11, 13, 14, 15},
      'MAN': {1},
      'MAT': {17},
      'JHN': {1, 6},
      'ROM': {7},
      '2CO': {13},
      '1TH': {4},
      '2TH': {2},
      'LJE': {1},
      'BAR': {1, 3, _letterChapter},
    }.entries)
      BookCatalog.numberOfCode(code)!: chapters,
    // Оды, которые модуль может считать с единицы (`readingChapterSchemes`).
    odesBook: {5, 6, 7, 8, 9, 11, 13},
    // Второй Товит: стихи, которые канон основного держит одним.
    171: {5, 6, 7, 8, 10, 11},
    // Второй Даниил: песнь в главе 3.
    341: {3},
  };

  static final int _baruch = BookCatalog.numberOfCode('BAR')!;
  static final int _letter = BookCatalog.numberOfCode('LJE')!;
  static final int _song = BookCatalog.numberOfCode('S3Y')!;
  static final int _est = BookCatalog.numberOfCode('EST')!;
  static final int _esg = BookCatalog.numberOfCode('ESG')!;
  static final int _ezra = BookCatalog.numberOfCode('EZR')!;
  static final int _nehemiah = BookCatalog.numberOfCode('NEH')!;

  // Глава Есфири, с которой у Вульгаты идут дополнения.
  static const _estherAdditions = 10;

  // Послание Иеремии в каноне — глава Варуха.
  static const _letterChapter = 6;

  /// Держит ли Библия со схемами [schemes] в книге канонического места
  /// [canonical] стихи или главы в другом порядке: диапазон в ней может лечь
  /// кусками ([segmentsIn]). Порядок стихов Песни трёх отроков свой у каждого
  /// счёта, и о ней ответ всегда — да.
  bool isReordered(VerseRef canonical, BookSchemes schemes) {
    final book = bookOf(canonical, schemes);

    return canonical.book == _song ||
        <VerseScheme?>{
          schemes.schemes[book],
          ...?schemes.chapters[book]?.values,
          if (canonical.book == _baruch) ...?schemes.chapters[_letter]?.values,
        }.any((scheme) => scheme != null && shuffles(scheme, canonical.book));
  }

  /// Ставит ли схема [scheme] стихи канонической книги [book] в другом
  /// порядке или в другой книге: у Синодального Рим 16:25–27 — это 14:24–26,
  /// у Вульгаты Сир 12:6–7 — это 12:7 и 12:5, у обоих Дан 3:24 — Песнь трёх
  /// отроков. О схемах, которых нет в файлах, ответ всегда — да.
  bool shuffles(VerseScheme scheme, int book) =>
      !scheme.inFiles ||
      scheme != VerseScheme.eng &&
          (_shuffled[(scheme, book)] ??= _isShuffled(scheme, book));

  final Map<(VerseScheme, int), bool> _shuffled = {};

  // Порядок смотрят с обеих сторон. Сир 7:16–19 Синодального — это 7:16, 17,
  // 16 и 17 канона: канон ведёт к первым двум, и перестановки в нём не видно.
  // А Дан 3:24–90 — другая книга канона, Песнь трёх отроков.
  bool _isShuffled(VerseScheme scheme, int book) {
    VerseRef? previous;
    for (final verse in _versesOf(VerseScheme.eng, book)) {
      final place = fromCanonical(verse, scheme);
      if (previous != null &&
          place.book == previous.book &&
          _before(place, previous)) {
        return true;
      }
      previous = place;
    }
    previous = null;
    for (final verse in _versesOf(scheme, book)) {
      final canonical = toCanonical(verse, scheme);
      if (previous != null &&
          (canonical.book != previous.book || _before(canonical, previous))) {
        return true;
      }
      previous = canonical;
    }

    return false;
  }

  // Стихи книги [book] в схеме [scheme] по порядку, без начал глав.
  Iterable<VerseRef> _versesOf(VerseScheme scheme, int book) sync* {
    for (final MapEntry(key: chapter, value: last) in lastVerses(
      scheme,
      book,
    ).entries) {
      for (var verse = 1; verse <= last; verse++) {
        yield VerseRef(book, chapter, verse);
      }
    }
  }

  /// Диапазон от [from] до [to] счёта [numbering] в Библии со схемами
  /// [schemes]: куски — первый и последний стих — по порядку этого счёта.
  ///
  /// Кусок один, если книга не держит глав в греческом порядке. Иначе
  /// диапазон может лечь в разные главы: Исх 40:17–32 у Септуагинты — это
  /// 40:17–29 и 38:27. Стихи одной главы — один кусок и через пропуск, если
  /// пропущенного стиха в тексте нет или он сам из этого диапазона; так же
  /// сливаются куски соседних глав: Исх 35–40 — один кусок в любом порядке.
  ///
  /// Счёт — тот, которым диапазон назван: Дан 3:57–58 Синодального — стихи 35
  /// и 37 английской песни, а 36-й между ними — его 3:59. Номера, которых
  /// в счёте нет, — Иер 46:4–13 Септуагинты — в куски не идут. Схемы, которых
  /// нет в файлах, счётом диапазона не бывают.
  ///
  /// Место стиха диапазона в этой Библии даёт [placeOf], а стих диапазона, где
  /// стоит её место, — [sourceOf]; без них — [fromCanonicalIn]
  /// и [toCanonicalIn]. Свои нужны тому, кто находит книгу внутри другой:
  /// Песнь трёх отроков в Данииле.
  List<({VerseRef first, VerseRef last})> segmentsIn(
    VerseRef from,
    VerseRef to,
    BookSchemes schemes, {
    VerseScheme numbering = VerseScheme.eng,
    VerseRef Function(VerseRef source)? placeOf,
    VerseRef Function(VerseRef place)? sourceOf,
  }) {
    VerseRef there(VerseRef ref) =>
        placeOf?.call(ref) ??
        fromCanonicalIn(toCanonical(ref, numbering), schemes);
    final whole = [(first: there(from), last: there(to))];
    final canonical = toCanonical(from, numbering);
    // Дан 13:64–14:1 Синодального — конец Сусанны и начало Вила: концы в разных
    // книгах канона кусок не составляют.
    if (from.book != to.book ||
        canonical.book == toCanonical(to, numbering).book &&
            !shuffles(numbering, canonical.book) &&
            !isReordered(canonical, schemes)) {
      return whole;
    }
    bool fills(VerseRef gap) {
      final ref =
          sourceOf?.call(gap) ??
          fromCanonical(
            toCanonicalIn(gap, schemes),
            numbering,
            within: from.book,
          );

      return ref.book == from.book && !_before(ref, from) && !_before(to, ref);
    }

    // Стихи куска по порядку их глав: глава → первый и последний.
    final segments = <({VerseRef first, VerseRef last})>[];
    final lasts = lastVerses(numbering, from.book);
    final commons = lastVerses(VerseScheme.eng, from.book);
    for (var chapter = from.chapter; chapter <= to.chapter; chapter++) {
      // О главе, которой в счёте нет, его таблицы молчат, и её стихи — те же,
      // что в общем: у перевода на хули своё только Тов 11 и Сир 33.
      final last = lasts[chapter] ?? commons[chapter] ?? 0;
      final start = chapter == from.chapter ? from.verse : 1;
      // Начало диапазона бывает и дальше последнего стиха своей таблицы:
      // Сир 44:24 у Септуагинты 2012 года.
      final end = chapter == to.chapter ? to.verse : max(last, start);
      for (var verse = start; verse <= end; verse++) {
        final ref = VerseRef(from.book, chapter, verse);
        if (_isSkipped(ref, numbering)) {
          continue;
        }
        final place = there(ref);
        _join(segments, (first: place, last: place), fills);
      }
    }
    _joinChapters(segments, schemes, fills);

    return segments.isEmpty ? whole : segments;
  }

  // Номера, которых у Септуагинты нет, — в файле SIL это примечания «do not
  // exist»: Иер 32 начата с 13-го стиха, а 46:4–13 она не переводит. Таблицы
  // о них молчат, и по номеру они встали бы на чужой текст.
  static bool _isSkipped(VerseRef ref, VerseScheme scheme) =>
      scheme == VerseScheme.lxx &&
      ref.book == _jeremiah &&
      switch ((ref.chapter, ref.verse)) {
        (32, < 13 || 14) || (46, >= 4 && <= 13) => true,
        _ => false,
      };

  static final int _jeremiah = BookCatalog.numberOfCode('JER')!;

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
  /// и книга, чьих строк не берём (`ESG`): длины её глав знает только таблица,
  /// которой нет в файлах.
  Map<int, int> lastVerses(VerseScheme scheme, int book) {
    final code =
        _VrsTable._mappedCode(book) ??
        (scheme.inFiles ? null : _greekEstherOf(book));
    if (code == null) {
      return const {};
    }

    return Map.unmodifiable({
      ...?_tables[scheme]!.lastVerses[code],
      ...?_chapters[scheme]?.lastVerses[code],
    });
  }

  // Длины глав файла схемы без своих глав (`canonical` у [fromVrs]): схему
  // модуля выбирают по ним, и новые длины сменили бы записанные схемы.
  Map<int, int> _fileLengths(VerseScheme scheme, int book) =>
      _tables[scheme]!.lastVerses[_VrsTable._mappedCode(book)] ?? const {};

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
      final own = _fileLengths(scheme, book);
      final matched = _score(lasts, scheme, book);
      VerseScheme? rival;
      var rivalMatched = -1;
      var close = false;
      for (final other in _order(book, russianFlag, preferred)) {
        final theirs = _fileLengths(other, book);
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
        final ends = [for (final s in candidates) ?_fileLengths(s, book)[c]];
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
    final expected = _fileLengths(scheme, book);

    return lasts.entries.where((e) => expected[e.key] == e.value).length;
  }

  static bool _sameLengths(Map<int, int> a, Map<int, int> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  bool _sameAsEng(VerseScheme scheme, int book) => _sameLengths(
    _fileLengths(scheme, book),
    _fileLengths(VerseScheme.eng, book),
  );

  // Греческая Есфирь: её дополнения, 10:4–16:24, у Вульгаты — главы самой
  // Есфири (`vulgateVrs`), других соответствий у книги нет.
  static const _greekEsther = 'ESG';

  static String? _greekEstherOf(int book) =>
      BookCatalog.byNumber(book)?.silCode == _greekEsther ? _greekEsther : null;

  /// Переводит место через таблицы SIL; книга без кода SIL — в себя.
  VerseRef _translate(VerseRef ref, _SilRef Function(_SilRef) map) {
    final code = _VrsTable._mappedCode(ref.book) ?? _greekEstherOf(ref.book);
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

  /// Место справа → код другой книги слева, у которой это же место есть, →
  /// её первый стих с ним.
  final Map<_SilRef, Map<String, _SilRef>> others = {};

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
  // источник, но источник со стихом 0 уступает ненулевому из своей книги:
  // начало Вила — в нём самом, а не в Дан 13:65 другого издания.
  // [linked] — делят ли стихи текст: у строки с `~` — нет.
  void _add(List<_SilRef> from, List<_SilRef> to, {required bool linked}) {
    final count = from.length > to.length ? from.length : to.length;
    for (var i = 0; i < count; i++) {
      final a = from[i < from.length ? i : from.length - 1];
      final b = to[i < to.length ? i : to.length - 1];
      forward.putIfAbsent(a, () => b);
      final known = inverse[b];
      if (known == null || (known.$1 == a.$1 && known.$3 == 0 && a.$3 != 0)) {
        inverse[b] = a;
      } else if (known.$1 != a.$1) {
        (others[b] ??= {}).putIfAbsent(a.$1, () => a);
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

  /// [canonical] — строки ведут в каноническую нумерацию, а не в еврейскую:
  /// они свои, и книг в них не пропускают.
  factory _VrsTable.parse(String text, {bool canonical = false}) {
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
      } else if (canonical || !_skipped(from.first.$1, to.first.$1)) {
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

  /// Главы, о которых говорят строки: код книги и номер.
  late final Set<(String, int)> chapters = {
    for (final (code, chapter, _) in forward.keys) (code, chapter),
  };

  final _Pairs _pairs;

  /// Карта молитвы: 2 Пар 37 → Молитва Манассии (строки `2CH = MAN`).
  final _Pairs prayer;

  /// Место схемы → еврейская нумерация.
  Map<_SilRef, _SilRef> get forward => _pairs.forward;

  /// Еврейская нумерация → место схемы.
  Map<_SilRef, _SilRef> get inverse => _pairs.inverse;

  /// То же, что [inverse], а с [within] — место в книге с этим кодом, если
  /// у стиха [verse] есть адрес и в ней.
  _SilRef? inverseOf(_SilRef verse, {String? within}) =>
      _pairs.others[verse]?[within] ?? _pairs.inverse[verse];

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
