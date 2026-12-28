import 'dart:io';
import 'dart:math';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;

final RegExp _place = RegExp(r'(?:([A-Z0-9]{3}) )?(\d+):(\d+)(?:-(\d+))?');

/// Места через пробел: `38:4-7`, `36:24 36:26`, `BAR 6:2`.
List<VerseRef> _verses(String code, String text) {
  if (text.replaceAll(_place, '').trim().isNotEmpty) {
    throw FormatException('Место таблицы', text);
  }

  return [
    for (final match in _place.allMatches(text))
      for (
        var v = int.parse(match[3]!);
        v <= int.parse(match[4] ?? match[3]!);
        v++
      )
        VerseRef(
          BookCatalog.numberOfCode(match[1] ?? code)!,
          int.parse(match[2]!),
          v,
        ),
  ];
}

typedef _Row = ({
  VerseRef verse,
  List<VerseRef> own,
  List<VerseRef> part,
  List<VerseRef> absent,
});

/// Строки таблицы `tool/<folder>/<name>.tsv`: места без скобок, в круглых
/// и в квадратных; нет файла — пусто.
List<_Row> _rows(String name, {String folder = 'greek_order'}) {
  final code = name.split('.').first;
  final found = <_Row>[];
  final file = File('tool/$folder/$name.tsv');
  if (!file.existsSync()) {
    return found;
  }
  for (final line in file.readAsLinesSync()) {
    if (line.isEmpty || line.startsWith('#')) {
      continue;
    }
    final cells = line.split('\t');
    final left = _verses(code, cells[0]);
    final match = RegExp(r'^([^([]*)(?:\(([^)]*)\))? ?(?:\[([^\]]*)\])?$')
        .firstMatch(cells[1])!;
    final own = _verses(code, match[1]!);
    final part = _verses(code, match[2] ?? '');
    final absent = _verses(code, match[3] ?? '');
    if (left.length == 1) {
      found.add((verse: left.single, own: own, part: part, absent: absent));
    } else {
      if (own.length != left.length || part.isNotEmpty || absent.isNotEmpty) {
        throw FormatException('Диапазоны разной длины', line);
      }
      for (var i = 0; i < left.length; i++) {
        found.add((
          verse: left[i],
          own: [own[i]],
          part: const [],
          absent: const [],
        ));
      }
    }
  }

  return found;
}

/// Строки схемы [scheme] книги [code]: у `greekalt` главы своего счёта —
/// из `<code>.alt.tsv`, остальные — те же, что у `greek`, а у Сираха
/// и Притчей их нет.
/// У `vul`, `dutch`, `lxx`, `engalt` и `engalt2` — только главы своей таблицы.
List<_Row> _table(String code, VerseScheme scheme) {
  if (scheme == VerseScheme.vul) {
    return _rows(code, folder: 'vulgate');
  }
  if (scheme == VerseScheme.dutch) {
    return _rows(code, folder: 'dutch');
  }
  if (const {
    VerseScheme.lxx,
    VerseScheme.engalt,
    VerseScheme.engalt2,
  }.contains(scheme)) {
    return _rows('$code.${scheme.name}');
  }
  final rows = _rows(code);
  if (scheme == VerseScheme.greek) {
    return rows;
  }
  final own = _rows('$code.alt');
  if (const {'SIR', 'PRO'}.contains(code)) {
    return own;
  }
  final chapters = {for (final row in own) row.verse.chapter};

  return [
    ...own,
    ...rows.where((row) => !chapters.contains(row.verse.chapter)),
  ];
}

// Стихи, чьи связи с `eng` названы поимённо (`named_vrs.dart`), а таблица
// ведёт их для прочих схем: Ис 8:23 Винокурова у KJV — начало 9:1.
final _linkedByName = <(VerseScheme, VerseRef), Set<VerseRef>>{
  (VerseScheme.greekalt, const VerseRef(290, 8, 23)): {
    const VerseRef(290, 9, 1),
  },
};

void main() {
  List<String> namesIn(String folder) => [
    for (final file in Directory('tool/$folder').listSync())
      if (file.path.endsWith('.tsv'))
        file.uri.pathSegments.last.replaceAll('.tsv', ''),
  ];
  final names = namesIn('greek_order');
  final tables = [
    for (final name in names)
      if (name.endsWith('.alt'))
        (name.replaceAll('.alt', ''), VerseScheme.greekalt)
      else if (name.endsWith('.lxx'))
        (name.replaceAll('.lxx', ''), VerseScheme.lxx)
      else if (name.endsWith('.engalt'))
        (name.replaceAll('.engalt', ''), VerseScheme.engalt)
      else if (name.endsWith('.engalt2'))
        (name.replaceAll('.engalt2', ''), VerseScheme.engalt2)
      else
        (name, VerseScheme.greek),
    for (final name in namesIn('vulgate')) (name, VerseScheme.vul),
    for (final name in namesIn('dutch')) (name, VerseScheme.dutch),
  ];

  test('tables are there', () {
    expect(names, hasLength(59));
    expect(namesIn('vulgate'), hasLength(12));
    expect(namesIn('dutch'), hasLength(13));
  });

  for (final (code, scheme) in tables) {
    final rows = _table(code, scheme);

    group('$code ${scheme.name}:', () {
      test('every verse goes where the table says', () {
        for (final (:verse, :own, :part, :absent) in rows) {
          expect(
            vs.toCanonical(verse, scheme),
            [...own, ...part, ...absent].first,
            reason: '$verse',
          );
        }
      });

      test('and back to the verse that names it', () {
        final back = <VerseRef, VerseRef>{};
        for (final (:verse, :own, part: _, absent: _) in rows) {
          // Первое место стиха — его собственное; прочие — вслед за ним.
          if (own.isNotEmpty) {
            back.putIfAbsent(own.first, () => verse);
          }
        }
        for (final (:verse, :own, part: _, absent: _) in rows) {
          for (final place in own.skip(1)) {
            back.putIfAbsent(place, () => verse);
          }
        }
        for (final (:verse, own: _, :part, absent: _) in rows) {
          for (final place in part) {
            back.putIfAbsent(place, () => verse);
          }
        }
        // Стих, которого в каноне нет, — после всех, у кого текст общий.
        for (final (:verse, own: _, part: _, :absent) in rows) {
          for (final place in absent) {
            back.putIfAbsent(place, () => verse);
          }
        }
        back.forEach((place, verse) {
          expect(
            // Песнь трёх отроков схемы держат и отдельной книгой, и в Данииле.
            vs.fromCanonical(place, scheme, within: verse.book),
            verse,
            reason: '$place',
          );
        });
      });

      test('it shares its text with what the table names, not in []', () {
        final holders = <VerseRef, Set<VerseRef>>{};
        for (final (:verse, :own, :part, :absent) in rows) {
          // Начало главы — не стих и связей не имеет.
          if (verse.verse == 0) {
            continue;
          }
          // Чис 25:19 есть только у еврейского счёта, у общего такого стиха
          // нет, и в ответ он не входит.
          // Надписание псалма — тоже начало главы.
          final places =
              {
                  ...(_linkedByName[(scheme, verse)] ?? {...own, ...part}),
                }
                ..remove(const VerseRef(40, 25, 19))
                ..removeWhere((place) => place.verse == 0);
          expect(
            vs.versesIn(verse, scheme, VerseScheme.eng).toSet(),
            containsAll(places),
            reason: '$verse',
          );
          expect(
            vs
                .versesIn(verse, scheme, VerseScheme.eng)
                .toSet()
                .intersection(absent.toSet().difference(places)),
            isEmpty,
            reason: '$verse',
          );
          for (final place in places) {
            (holders[place] ??= {}).add(verse);
          }
          for (final place in absent) {
            holders[place] ??= {};
          }
        }
        holders.forEach((place, verses) {
          expect(
            vs
                .versesIn(place, VerseScheme.eng, scheme)
                .where((verse) => verse.book == rows.first.verse.book)
                .toSet(),
            verses,
            reason: '$place',
          );
        });
      });

      // Глава набора ведёт только в главы набора, и обратно; каждый стих
      // этих глав общего счёта назван в таблице. Не назван он, только если
      // остался в главе без таблицы, как Нав 8:1–29, и возвращается в неё.
      test('the set of chapters is closed', () {
        final named = {
          for (final (verse: _, :own, :part, :absent) in rows) ...[
            ...own,
            ...part,
            ...absent,
          ],
        };
        final verses = {for (final row in rows) row.verse};
        final chapters = {for (final verse in verses) verse.chapter};
        final home = rows.first.verse.book;
        final lasts = <(int, int), int>{};
        for (final place in named) {
          // Дополнений Есфири в длинах `eng` нет: до последнего названного.
          lasts[(place.book, place.chapter)] =
              vs.lastVerses(VerseScheme.eng, place.book)[place.chapter] ??
              [
                for (final other in named)
                  if ((other.book, other.chapter) ==
                      (place.book, place.chapter))
                    other.verse,
              ].reduce(max);
        }
        for (final MapEntry(key: (book, chapter), value: last)
            in lasts.entries) {
          for (var v = 1; v <= last; v++) {
            final place = VerseRef(book, chapter, v);
            final own = vs.fromCanonical(place, scheme, within: home);
            if (named.contains(place)) {
              expect(verses, contains(own), reason: '$place');
            } else {
              expect(
                own.book == home && chapters.contains(own.chapter),
                isFalse,
                reason: '$place',
              );
              expect(vs.toCanonical(own, scheme), place);
            }
          }
        }
      });

      test('a chapter start goes to the start of its text, and back', () {
        for (final chapter in {for (final row in rows) row.verse.chapter}) {
          final book = BookCatalog.numberOfCode(code)!;
          final start = VerseRef(book, chapter, 0);
          final first = vs.toCanonical(VerseRef(book, chapter, 1), scheme);
          final place = vs.toCanonical(start, scheme);
          // Первый стих — хвост стиха из другой главы (Неем 8:1
          // у нидерландских — конец 7:73): таблица сама ведёт начало главы
          // в начало.
          final named = [
            for (final row in rows)
              if (row.verse == start) ...row.own,
          ];
          expect(
            place.chapter,
            (named.firstOrNull ?? first).chapter,
            reason: '$start',
          );
          expect(
            // Вил у нидерландских есть и отдельной книгой.
            vs.fromCanonical(place, scheme, within: book).chapter,
            chapter,
            reason: '$start',
          );
        }
      });

      test('the lengths of its chapters are known', () {
        final book = BookCatalog.numberOfCode(code)!;
        final lasts = <int, int>{};
        for (final (:verse, own: _, part: _, absent: _) in rows) {
          // У изданий, чья глава 10 по этой схеме, четырнадцатого стиха
          // нет: строка о нём — для глав 10 другого счёта рядом с этой 11.
          if (code == 'TOB' &&
              scheme == VerseScheme.greek &&
              (verse.chapter, verse.verse) == (10, 14)) {
            continue;
          }
          if (verse.verse > (lasts[verse.chapter] ?? 0)) {
            lasts[verse.chapter] = verse.verse;
          }
        }
        // У схем файлов длины SIL: по ним узнают схему издания, и у нескольких
        // глав они не те, что в тексте.
        if (!scheme.inFiles) {
          expect(vs.lastVerses(scheme, book), lasts);
        }
      });
    });
  }

  test('the same number is another verse in the two schemes', () {
    const verse = VerseRef(20, 36, 30);
    expect(
      vs.toCanonical(verse, VerseScheme.greek),
      const VerseRef(20, 39, 23),
    );
    expect(
      vs.toCanonical(verse, VerseScheme.greekalt),
      const VerseRef(20, 39, 22),
    );
  });

  test('neither scheme is offered for a book', () {
    for (final scheme in [VerseScheme.greek, VerseScheme.greekalt]) {
      for (final book in [20, 40, 60, 110]) {
        final chapters = {
          book: {
            ...vs.lastVerses(VerseScheme.lxx, book),
            ...vs.lastVerses(scheme, book),
          },
        };
        for (final preferred in [null, VerseScheme.lxx]) {
          final found = vs.detect(
            chapters,
            russianFlag: false,
            preferred: preferred,
          );
          expect(found.of(book).inFiles, isTrue);
          for (final doubt in vs.doubts(
            chapters,
            found,
            russianFlag: false,
            preferred: preferred,
          )) {
            expect(doubt.rival?.inFiles, isNot(false));
            expect(doubt.better?.inFiles, isNot(false));
          }
        }
      }
    }
  });
}
