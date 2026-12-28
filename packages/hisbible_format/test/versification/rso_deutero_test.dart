import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;

VerseRef r(int b, int c, int v) => VerseRef(b, c, v);

// Через каноническую `eng`: у Послания Иеремии она — Варух 6.
VerseRef toOrg(VerseRef ref) =>
    vs.fromCanonical(vs.toCanonical(ref, VerseScheme.rso), VerseScheme.org);

VerseRef fromOrg(VerseRef ref) =>
    vs.fromCanonical(vs.toCanonical(ref, VerseScheme.org), VerseScheme.rso);

// Каноническое место: в нём модуль хранит стих.
VerseRef canonical(VerseRef ref, VerseScheme scheme) =>
    vs.toCanonical(ref, scheme);

// Греческий стих со своим стихом в `eng`. Где английский стих покрывает два
// греческих, второй своего места в `eng` не имеет и переводится в первый.
bool ownCanonical(VerseRef greek) => toOrgOf(greek) == greek;

VerseRef toOrgOf(VerseRef greek) =>
    vs.fromCanonical(canonical(greek, VerseScheme.org), VerseScheme.org);

/// Стихи, которые греческий делит иначе, чем Синодальный и английский вместе:
/// они ведут в общий счёт мимо греческого (`rsoDirectVrs`,
/// `rsoHalvesDirectVrs`).
final direct = {
  'LJE 1:1': r(320, 6, 1),
  'LJE 1:11': r(320, 6, 12),
  'TOB 6:1': r(170, 5, 22),
  'SIR 20:2': r(280, 20, 3),
  'SIR 20:3': r(280, 20, 3),
  'SIR 23:23': r(280, 23, 17),
  'SIR 23:37': r(280, 23, 28),
  'SIR 36:2': r(280, 36, 2),
  'SIR 41:6': r(280, 41, 4),
  'SIR 41:7': r(280, 41, 4),
  'SIR 41:25': r(280, 41, 20),
  'SIR 43:20': r(280, 43, 18),
  for (final (chapter, verse) in const [
    (1, 11),
    (1, 18),
    (1, 52),
    (2, 7),
    (2, 20),
    (2, 21),
    (2, 23),
    (2, 29),
    (3, 15),
    (6, 9),
  ])
    '1ES $chapter:$verse': r(165, chapter, verse),
};

/// Место таблицы `tool/rso_deutero`: `глава:стих`, `глава:стих-стих`
/// или `глава:стих-глава:стих` в одной главе.
List<(int, int)> _verses(String spec) {
  final match = RegExp(r'^(\d+):(\d+)(?:-(?:(\d+):)?(\d+))?$').firstMatch(spec);
  if (match == null) {
    throw FormatException('Место таблицы', spec);
  }
  final chapter = int.parse(match[1]!);
  final first = int.parse(match[2]!);
  final last = match[4] == null ? first : int.parse(match[4]!);
  if (match[3] != null && int.parse(match[3]!) != chapter) {
    throw FormatException('Место через главу', spec);
  }

  return [for (var v = first; v <= last; v++) (chapter, v)];
}

void main() {
  // «Много высоких и славных, но тайны открываются смиренным»: номер
  // у Синодального и KJV один, а греческий по Ральфсу его пропускает (#87).
  test('Sirach 3:19 is the same verse in the numberings that have it', () {
    final verse = r(280, 3, 19);
    const schemes = [
      VerseScheme.rso,
      VerseScheme.eng,
      VerseScheme.lxx,
      VerseScheme.rsc,
    ];
    for (final from in schemes) {
      for (final to in schemes) {
        final reason = '${from.name} → ${to.name}';
        expect(
          vs.fromCanonical(canonical(verse, from), to),
          verse,
          reason: reason,
        );
        expect(vs.versesIn(verse, from, to), [verse], reason: reason);
      }
    }
    // Соседний стих остаётся на месте.
    expect(toOrg(r(280, 3, 18)), r(280, 3, 18));
    expect(fromOrg(r(280, 3, 18)), r(280, 3, 18));
  });

  final tables = Directory('tool/rso_deutero')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.tsv'))
      .toList();

  test('tables are there', () {
    expect(tables, hasLength(10));
  });

  for (final table in tables) {
    final code = table.uri.pathSegments.last.split('.').first;
    test('$code: every verse goes where the table says, and back', () {
      final book = BookCatalog.numberOfCode(code)!;
      final firstNamed = <(int, int), (int, int)>{};
      final inPart = <(int, int), (int, int)>{};
      for (final line in table.readAsLinesSync()) {
        if (line.isEmpty || line.startsWith('#')) {
          continue;
        }
        final cells = line.split('\t');
        final rus = _verses(cells[0]).single;
        if (cells[1] == '-') {
          continue;
        }
        // Место в скобках: в стихе лишь часть его текста, обратно оно ведёт,
        // только если без скобок его никто не назвал.
        final [main, ...rest] = cells[1].split(' (');
        final greek = _verses(main);
        final part = [
          for (final place in rest)
            ..._verses(place.substring(0, place.length - 1)),
        ];
        // Синодальный стих и его греческий — одно каноническое место, кроме
        // тех, что ведут в общий счёт мимо греческого.
        expect(
          canonical(r(book, rus.$1, rus.$2), VerseScheme.rso),
          direct['$code ${rus.$1}:${rus.$2}'] ??
              canonical(
                r(book, greek.first.$1, greek.first.$2),
                VerseScheme.org,
              ),
          reason: '$code ${cells[0]}',
        );
        for (final verse in greek) {
          firstNamed.putIfAbsent(verse, () => rus);
        }
        for (final verse in part) {
          inPart.putIfAbsent(verse, () => rus);
        }
      }
      ({...inPart, ...firstNamed}).forEach((greek, rus) {
        if (!ownCanonical(r(book, greek.$1, greek.$2))) {
          return;
        }
        expect(
          fromOrg(r(book, greek.$1, greek.$2)),
          r(book, rus.$1, rus.$2),
          reason: '$code ${greek.$1}:${greek.$2}',
        );
      });
    });

    test('$code: only a verse the table names shares its text', () {
      final book = BookCatalog.numberOfCode(code)!;
      final named = <(int, int), Set<(int, int)>>{};
      final lasts = vs.lastVerses(VerseScheme.org, book);
      for (final line in table.readAsLinesSync()) {
        if (line.isEmpty || line.startsWith('#')) {
          continue;
        }
        final cells = line.split('\t');
        final own = _verses(cells[0]).single;
        final greek = cells[1] == '-'
            ? const <(int, int)>[]
            : [
                for (final place in cells[1].split(' ('))
                  ..._verses(place.replaceAll(')', '')),
              ];
        expect(
          [
            for (final verse in vs.versesIn(
              r(book, own.$1, own.$2),
              VerseScheme.rso,
              VerseScheme.org,
            ))
              if (verse.book == book) (verse.chapter, verse.verse),
          ],
          // Прем 2:25 есть не во всех греческих изданиях, в счёте его нет.
          unorderedEquals(greek.where((verse) => verse.$2 <= lasts[verse.$1]!)),
          reason: '$code ${cells[0]}',
        );
        for (final verse in greek) {
          (named[verse] ??= {}).add(own);
        }
      }
      // Греческий стих сверенной главы, которого не назвала ни одна строка,
      // в переводе отсутствует.
      for (final chapter in {for (final verse in named.keys) verse.$1}) {
        for (var v = 1; v <= lasts[chapter]!; v++) {
          expect(
            {
              for (final verse in vs.versesIn(
                r(book, chapter, v),
                VerseScheme.org,
                VerseScheme.rso,
              ))
                if (verse.book == book) (verse.chapter, verse.verse),
            },
            named[(chapter, v)] ?? isEmpty,
            reason: '$code, греческий $chapter:$v',
          );
        }
      }
    });
  }

  test('a Greek verse without its own English verse is one verse early', () {
    // Сир 33:16 английского счёта — греческие 33:16–17: Синодальный 33:16,
    // по смыслу греческий 33:17, в греческом открывается на 33:16.
    expect(toOrg(r(280, 33, 16)), r(280, 33, 16));
    expect(canonical(r(280, 33, 16), VerseScheme.rso), r(280, 33, 16));
  });

  test('Sirach 43:15 of the Synodal is 43:14 of the Greek', () {
    expect(toOrg(r(280, 43, 15)), r(280, 43, 14));
    expect(fromOrg(r(280, 43, 14)), r(280, 43, 15));
  });

  test('a Synodal insertion goes to the Greek verse before it', () {
    // Сир 1:14 Синодального — вставка по латинскому тексту.
    expect(toOrg(r(280, 1, 14)), r(280, 1, 13));
  });
}
