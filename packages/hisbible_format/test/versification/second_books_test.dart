import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;

VerseRef r(int b, int c, int v) => VerseRef(b, c, v);

const judges = 70;
const judgesB = 71;
const tobitS = 171;
const psalmsOfSolomon = 235;
const odes = 245;
const danielLxx = 341;
const enoch = 810;

/// Место `глава:стих` книги [book].
VerseRef _place(int book, String spec) {
  final [chapter, verse] = spec.split(':').map(int.parse).toList();

  return r(book, chapter, verse);
}

/// Строки таблицы `tool/second_books/<file>.tsv`: место книги [book]
/// и место пары.
List<(VerseRef, VerseRef)> _table(String file, int book) => [
  for (final line in File('tool/second_books/$file.tsv').readAsLinesSync())
    if (line.isNotEmpty && !line.startsWith('#'))
      if (line.split('\t') case [final own, final code, final main, ...])
        (_place(book, own), _place(BookCatalog.numberOfCode(code)!, main)),
];

void main() {
  test('the tables name every verse that has a pair', () {
    expect(_table('TBS', tobitS), hasLength(248));
    expect(_table('H341', danielLxx), hasLength(529));
    expect(_table('ODA', odes), hasLength(229));
  });

  test('Tobit of Sinaiticus goes where the table says', () {
    for (final (own, main) in _table('TBS', tobitS)) {
      expect(
        vs.mainPlaceOf(own),
        vs.toCanonical(main, VerseScheme.org),
        reason: '$own',
      );
    }
  });

  // Опорные стихи по словам текста, местами Синодального и английского:
  // `TBS.tsv` и таблица в коде — одна и та же сверка, и общую ошибку они друг
  // у друга не находят.
  test('Tobit of Sinaiticus stands beside the same words', () {
    for (final (own, russian, english) in [
      // «И Една, жена его, оплакала его» и договор о браке.
      ('7:7', '7:8', '7:8'),
      ('7:13', '7:12', '7:13'),
      ('7:14', '7:13', '7:14'),
      // «Останься, дитя»; «Една говорит Товии». Английский счёт этой главы —
      // Брентона, у WEB и KJV он другой.
      ('10:9', '10:8', null),
      ('10:13', '10:12', null),
      // Рафаил говорит с Товией у Касерина.
      ('11:1', '11:1', '11:2'),
      // Анна высматривает сына, видит его и бежит к нему.
      ('11:5', '11:4', '11:5'),
      ('11:6', '11:5', '11:6'),
      ('11:9', '11:8', '11:9'),
      ('11:10', '11:9', '11:10'),
      // Товит выходит к невестке; Ахиахар.
      ('11:16', '11:15', '11:16'),
      ('11:19', '11:17', '11:18'),
    ]) {
      final main = vs.mainPlaceOf(_place(tobitS, own))!;
      expect(
        vs.fromCanonical(main, VerseScheme.rso),
        _place(170, russian),
        reason: own,
      );
      if (english != null) {
        expect(main, _place(170, english), reason: own);
      }
    }
  });

  test('chapters are as long as the tables of the pairs', () {
    for (final (file, book) in [('TBS', tobitS), ('H341', danielLxx)]) {
      final lasts = <int, int>{};
      for (final (own, _) in _table(file, book)) {
        lasts[own.chapter] = own.verse;
      }
      expect(vs.lastVerses(VerseScheme.eng, book), lasts, reason: file);
    }
    expect(vs.lastVerses(VerseScheme.eng, psalmsOfSolomon).values, [
      ...[8, 37, 12, 25, 19, 6, 10, 34, 11],
      ...[8, 9, 6, 12, 10, 13, 15, 46, 12],
    ]);
  });

  for (final (file, book) in [('H341', danielLxx), ('ODA', odes)]) {
    test('$file goes where the table says', () {
      for (final (own, main) in _table(file, book)) {
        expect(vs.mainPlaceOf(own), main, reason: '$own');
      }
    });
  }

  test('Judges of Vaticanus go verse by verse with Judges, both ways', () {
    final lengths = vs.lastVerses(VerseScheme.eng, judgesB);
    expect(lengths, vs.lastVerses(VerseScheme.eng, judges));
    expect(lengths, hasLength(21));
    for (final MapEntry(key: chapter, value: last) in lengths.entries) {
      for (var verse = 0; verse <= last; verse++) {
        final own = r(judgesB, chapter, verse);
        final main = r(judges, chapter, verse);
        expect(vs.mainPlaceOf(own), main);
        final back = vs.placeInSecond(main, judgesB);
        expect((back?.place, back?.exact), (own, true));
      }
    }
  });

  test('Enoch has chapters and no pair', () {
    expect(vs.lastVerses(VerseScheme.eng, enoch), hasLength(20));
    expect(vs.mainPlaceOf(r(enoch, 10, 4)), isNull);
  });

  test('every second book has lengths, the pairs are named', () {
    for (final book in BookSchemes.secondBooks) {
      expect(BookCatalog.byNumber(book), isNotNull, reason: '$book');
      expect(vs.lastVerses(VerseScheme.eng, book), isNotEmpty);
      for (final scheme in VerseScheme.values) {
        if (book == odes && scheme == VerseScheme.lxx) {
          continue;
        }
        expect(vs.toCanonical(r(book, 1, 2), scheme), r(book, 1, 2));
      }
    }
    expect(
      BookSchemes.secondBooks.where(vs.hasPairs),
      unorderedEquals([judgesB, tobitS, odes, danielLxx]),
    );
    expect(vs.hasPairs(judges), isFalse);
    expect(
      [for (final book in BookCatalog.all) book.number]
          .where(Versification.ownCount),
      [enoch],
    );
  });

  test('the way back finds a verse with the same pair', () {
    for (final (file, book) in [
      ('TBS', tobitS),
      ('H341', danielLxx),
      ('ODA', odes),
    ]) {
      for (final (own, _) in _table(file, book)) {
        final main = vs.mainPlaceOf(own)!;
        final back = vs.placeInSecond(main, book)!;
        expect(back.exact, isTrue, reason: '$own');
        expect(vs.mainPlaceOf(back.place), main, reason: '$own');
      }
    }
  });

  test('chapter 11 of Tobit begins past the end of chapter 10', () {
    // Одна пара на два стиха разных глав вернула бы соседнее окно назад.
    expect(
      vs.mainPlaceOf(r(tobitS, 11, 1)),
      isNot(vs.mainPlaceOf(r(tobitS, 10, 14))),
    );
    expect(
      vs.fromCanonical(vs.mainPlaceOf(r(tobitS, 11, 1))!, VerseScheme.lxx),
      r(170, 11, 1),
    );
  });

  test('every English half of a verse finds the second book', () {
    // Греческий стих английская нумерация делит надвое. Если и вторая книга
    // делит его, второй половине отвечает её второй стих.
    for (final (main, own) in [
      (r(323, 1, 29), r(odes, 8, 52)),
      (r(323, 1, 30), r(odes, 8, 52)),
      (r(323, 1, 30), r(danielLxx, 3, 52)),
      (r(170, 7, 11), r(tobitS, 7, 11)),
      (r(170, 7, 12), r(tobitS, 7, 12)),
      (r(170, 8, 10), r(tobitS, 8, 10)),
      (r(170, 10, 7), r(tobitS, 10, 7)),
      (r(170, 10, 8), r(tobitS, 10, 8)),
    ]) {
      expect(vs.placeInSecond(main, own.book), (
        place: own,
        exact: true,
      ), reason: '$main');
    }
  });

  test('the start of a chapter keeps to the start', () {
    expect(vs.mainPlaceOf(r(danielLxx, 2, 0)), r(340, 2, 0));
    expect(vs.mainPlaceOf(r(danielLxx, 4, 0)), r(340, 4, 4));
    expect(vs.mainPlaceOf(r(danielLxx, 13, 0)), r(325, 1, 0));
    expect(vs.mainPlaceOf(r(tobitS, 3, 0)), r(170, 3, 0));
    expect(vs.mainPlaceOf(r(odes, 1, 0)), r(20, 15, 0));
    expect(vs.mainPlaceOf(r(odes, 5, 0)), r(290, 26, 9));
  });

  test('a verse before the song is its first verse, after it is nothing', () {
    // Выбор Оды 5 в списке глав ставит стих 1, а песнь начинается с 9-го.
    expect(vs.mainPlaceOf(r(odes, 5, 1)), r(290, 26, 9));
    expect(vs.mainPlaceOf(r(odes, 13, 1)), r(490, 2, 29));
    expect(vs.mainPlaceOf(r(odes, 5, 21)), isNull);
    // Между песнями Богородицы и Захарии.
    expect(vs.mainPlaceOf(r(odes, 9, 60)), isNull);
  });

  test('Ode 14, the Psalms of Solomon and other books have no pair', () {
    expect(vs.mainPlaceOf(r(odes, 14, 1)), isNull);
    expect(vs.mainPlaceOf(r(psalmsOfSolomon, 1, 1)), isNull);
    expect(vs.mainPlaceOf(r(340, 2, 1)), isNull);
    expect(vs.placeInSecond(r(20, 15, 1), psalmsOfSolomon), isNull);
    expect(vs.placeInSecond(r(20, 15, 1), 340), isNull);
  });

  test('a verse the second book lacks goes to the one before it', () {
    // Сон царя у Семидесяти без вступления Дан 4:1–3.
    expect(vs.placeInSecond(r(340, 4, 1), danielLxx), (
      place: r(danielLxx, 4, 1),
      exact: false,
    ));
    expect(vs.placeInSecond(r(170, 13, 17), tobitS)!.exact, isFalse);
  });

  test('a verse outside the song is its near edge, and says so', () {
    expect(vs.placeInSecond(r(290, 26, 9), odes, ode: 5), (
      place: r(odes, 5, 9),
      exact: true,
    ));
    expect(vs.placeInSecond(r(290, 26, 3), odes, ode: 5), (
      place: r(odes, 5, 9),
      exact: false,
    ));
    expect(vs.placeInSecond(r(290, 26, 21), odes, ode: 5), (
      place: r(odes, 5, 20),
      exact: false,
    ));
    // Начало главы — ещё не песнь.
    expect(vs.placeInSecond(r(290, 26, 0), odes, ode: 5), (
      place: r(odes, 5, 9),
      exact: false,
    ));
    expect(vs.placeInSecond(r(20, 15, 0), odes, ode: 1), (
      place: r(odes, 1, 0),
      exact: true,
    ));
    expect(vs.placeInSecond(r(290, 27, 1), odes, ode: 5), isNull);
    expect(vs.placeInSecond(r(290, 26, 3), odes), isNull);
  });

  test('Daniel 3 around the song of the three is still the source chapter', () {
    for (final (ref, own) in [
      (r(340, 3, 10), r(odes, 7, 26)),
      (r(323, 1, 1), r(odes, 7, 26)),
      (r(323, 1, 25), r(odes, 7, 45)),
      (r(340, 3, 28), r(odes, 7, 45)),
    ]) {
      expect(vs.placeInSecond(ref, odes, ode: 7), (place: own, exact: false));
    }
    expect(vs.placeInSecond(r(340, 4, 1), odes, ode: 7), isNull);
    // Дошли до следующей песни той же главы — это уже Ода 8.
    expect(vs.placeInSecond(r(323, 1, 60), odes, ode: 7), (
      place: r(odes, 8, 82),
      exact: true,
    ));
  });

  test('no scheme moves the second books, lengths are known in all', () {
    for (final scheme in VerseScheme.values) {
      for (final (book, chapters) in [
        (tobitS, 14),
        (psalmsOfSolomon, 18),
        (danielLxx, 14),
        (odes, 14),
      ]) {
        expect(
          vs.lastVerses(scheme, book),
          hasLength(chapters),
          reason: '$scheme $book',
        );
        if (book == odes && scheme == VerseScheme.lxx) {
          continue;
        }
        final place = r(book, 5, 9);
        expect(vs.toCanonical(place, scheme), place, reason: '$scheme $book');
        expect(vs.fromCanonical(place, scheme), place, reason: '$scheme $book');
      }
    }
  });

  test('odes numbered from one (lxx) come to the numbers of the source', () {
    const counts = {5: 12, 6: 8, 7: 20, 8: 37, 9: 22, 11: 11, 13: 4};
    const firsts = {5: 9, 6: 3, 7: 26, 8: 52, 9: 46, 11: 10, 13: 29};
    final lengths = vs.lastVerses(VerseScheme.lxx, odes);
    counts.forEach((ode, count) {
      expect(lengths[ode], count, reason: 'Ода $ode');
      expect(
        vs.toCanonical(r(odes, ode, 1), VerseScheme.lxx),
        r(odes, ode, firsts[ode]!),
      );
      for (var verse = 1; verse <= count; verse++) {
        final own = r(odes, ode, verse);
        final canonical = vs.toCanonical(own, VerseScheme.lxx);
        expect(vs.mainPlaceOf(canonical), isNotNull, reason: '$own');
        expect(vs.fromCanonical(canonical, VerseScheme.lxx), own);
      }
      // Порядок стихов песни не меняется, а лишний стих пары не получает.
      var last = 0;
      for (var verse = 1; verse <= count + 1; verse++) {
        final canonical = vs.toCanonical(r(odes, ode, verse), VerseScheme.lxx);
        expect(canonical.verse, greaterThan(last), reason: '$ode:$verse');
        last = canonical.verse;
      }
      for (var verse = count + 1; verse <= 40; verse++) {
        final past = vs.toCanonical(r(odes, ode, verse), VerseScheme.lxx);
        expect(vs.mainPlaceOf(past), isNull, reason: '$ode:$verse');
      }
    });
    expect(vs.toCanonical(r(odes, 9, 11), VerseScheme.lxx), r(odes, 9, 68));
    expect(vs.toCanonical(r(odes, 1, 3), VerseScheme.lxx), r(odes, 1, 3));
  });

  test('detection keeps the second books in eng', () {
    // Счёт Од узнаёт чтение модуля, а не распознавание схемы.
    for (final preferred in [null, VerseScheme.lxx]) {
      final found = vs.detect(
        {
          odes: vs.lastVerses(VerseScheme.lxx, odes),
          danielLxx: {4: 36, 6: 29},
        },
        russianFlag: false,
        preferred: preferred,
      );
      expect(found.of(odes), VerseScheme.eng);
      expect(found.of(danielLxx), VerseScheme.eng);
    }
  });

  test('a second book of a missing translation keeps its places', () {
    const schemes = BookSchemes(
      secondChapters: {
        245: {1},
      },
      unloaded: {171},
    );
    expect(schemes.holdsSecond(171, 5), isFalse);
    expect(schemes.keepsSecond(171, 5), isTrue);
    expect(schemes.keepsSecond(245, 1), isTrue);
    expect(schemes.keepsSecond(245, 5), isFalse);
  });
}
