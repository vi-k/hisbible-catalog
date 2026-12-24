import 'dart:io';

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

typedef _Row = ({VerseRef verse, List<VerseRef> own, List<VerseRef> part});

/// Строки таблицы `tool/greek_order/<name>.tsv`: места без скобок и в скобках.
List<_Row> _rows(String name) {
  final code = name.split('.').first;
  final found = <_Row>[];
  for (final line in File('tool/greek_order/$name.tsv').readAsLinesSync()) {
    if (line.isEmpty || line.startsWith('#')) {
      continue;
    }
    final cells = line.split('\t');
    final left = _verses(code, cells[0]);
    final match = RegExp(r'^([^(]*)(?:\(([^)]*)\))?$').firstMatch(cells[1])!;
    final own = _verses(code, match[1]!);
    final part = _verses(code, match[2] ?? '');
    if (left.length == 1) {
      found.add((verse: left.single, own: own, part: part));
    } else {
      if (own.length != left.length || part.isNotEmpty) {
        throw FormatException('Диапазоны разной длины', line);
      }
      for (var i = 0; i < left.length; i++) {
        found.add((verse: left[i], own: [own[i]], part: const []));
      }
    }
  }

  return found;
}

/// Строки схемы [scheme] книги [code]: у `greekalt` главы своего счёта —
/// из `<code>.alt.tsv`, остальные — те же, что у `greek`.
List<_Row> _table(String code, VerseScheme scheme) {
  final rows = _rows(code);
  if (scheme == VerseScheme.greek) {
    return rows;
  }
  final own = _rows('$code.alt');
  final chapters = {for (final row in own) row.verse.chapter};

  return [
    ...own,
    ...rows.where((row) => !chapters.contains(row.verse.chapter)),
  ];
}

void main() {
  final names = [
    for (final file in Directory('tool/greek_order').listSync())
      if (file.path.endsWith('.tsv'))
        file.uri.pathSegments.last.replaceAll('.tsv', ''),
  ];
  final tables = [
    for (final name in names)
      if (name.endsWith('.alt'))
        (name.replaceAll('.alt', ''), VerseScheme.greekalt)
      else
        (name, VerseScheme.greek),
  ];

  test('tables are there', () {
    expect(names, hasLength(10));
  });

  for (final (code, scheme) in tables) {
    final rows = _table(code, scheme);

    group('$code ${scheme.name}:', () {
      test('every verse goes where the table says', () {
        for (final (:verse, :own, :part) in rows) {
          expect(
            vs.toCanonical(verse, scheme),
            [...own, ...part].first,
            reason: '$verse',
          );
        }
      });

      test('and back to the verse that names it', () {
        final back = <VerseRef, VerseRef>{};
        for (final (:verse, :own, part: _) in rows) {
          // Первое место стиха — его собственное; прочие — вслед за ним.
          if (own.isNotEmpty) {
            back.putIfAbsent(own.first, () => verse);
          }
        }
        for (final (:verse, :own, part: _) in rows) {
          for (final place in own.skip(1)) {
            back.putIfAbsent(place, () => verse);
          }
        }
        for (final (:verse, own: _, :part) in rows) {
          for (final place in part) {
            back.putIfAbsent(place, () => verse);
          }
        }
        back.forEach((place, verse) {
          expect(vs.fromCanonical(place, scheme), verse, reason: '$place');
        });
      });

      // Глава набора ведёт только в главы набора, и обратно; каждый стих
      // этих глав общего счёта назван в таблице.
      test('the set of chapters is closed', () {
        final named = {
          for (final (verse: _, :own, :part) in rows) ...[...own, ...part],
        };
        final verses = {for (final row in rows) row.verse};
        final lasts = <(int, int), int>{};
        for (final place in named) {
          lasts[(place.book, place.chapter)] = vs.lastVerses(
            VerseScheme.eng,
            place.book,
          )[place.chapter]!;
        }
        for (final MapEntry(key: (book, chapter), value: last)
            in lasts.entries) {
          for (var v = 1; v <= last; v++) {
            final place = VerseRef(book, chapter, v);
            expect(named, contains(place));
            expect(verses, contains(vs.fromCanonical(place, scheme)));
          }
        }
      });

      test('a chapter start goes to the start of its text, and back', () {
        for (final chapter in {for (final row in rows) row.verse.chapter}) {
          final book = BookCatalog.numberOfCode(code)!;
          final start = VerseRef(book, chapter, 0);
          final first = vs.toCanonical(VerseRef(book, chapter, 1), scheme);
          final place = vs.toCanonical(start, scheme);
          expect(place.chapter, first.chapter, reason: '$start');
          expect(
            vs.fromCanonical(place, scheme).chapter,
            chapter,
            reason: '$start',
          );
        }
      });

      test('the lengths of its chapters are known', () {
        final book = BookCatalog.numberOfCode(code)!;
        final lasts = <int, int>{};
        for (final (:verse, own: _, part: _) in rows) {
          if (verse.verse > (lasts[verse.chapter] ?? 0)) {
            lasts[verse.chapter] = verse.verse;
          }
        }
        expect(vs.lastVerses(scheme, book), lasts);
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
