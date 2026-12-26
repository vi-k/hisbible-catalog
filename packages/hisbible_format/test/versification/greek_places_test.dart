import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;

int n(String code) => BookCatalog.numberOfCode(code)!;

VerseRef r(String code, int chapter, int verse) =>
    VerseRef(n(code), chapter, verse);

const greek = VerseScheme.greek;
const greekalt = VerseScheme.greekalt;

BookSchemes bible(
  VerseScheme book,
  Map<String, Map<int, VerseScheme>> chapters, {
  Map<String, VerseScheme> others = const {},
}) => BookSchemes(
  schemes: {
    for (final code in chapters.keys) n(code): book,
    for (final MapEntry(:key, :value) in others.entries) n(key): value,
  },
  chapters: {
    for (final MapEntry(:key, :value) in chapters.entries) n(key): value,
  },
);

/// Наборы глав, как их ставит чтение разным изданиям.
final sets = {
  'EXO 38 and 38': {
    'EXO': {for (var c = 36; c <= 40; c++) c: greek},
  },
  'EXO 38 and 38, chapter 39 of its own': {
    'EXO': {36: greek, 37: greek, 38: greek, 39: greekalt, 40: greek},
  },
  'EXO 40 and 32': {
    'EXO': {36: greekalt, 37: greek, 38: greek, 39: greek, 40: greekalt},
  },
  'EXO 40 and 38': {
    'EXO': {36: greekalt, 37: greek, 38: greek, 39: greek, 40: greek},
  },
  'NUM': {
    'NUM': {1: greek, 25: greek, 26: greek},
  },
  'JOS': {
    'JOS': {24: greek},
  },
  '1KI all': {
    '1KI': {7: greek, 11: greek, 20: greek, 21: greek},
  },
  '1KI alt': {
    '1KI': {7: greek, 11: greekalt, 20: greek, 21: greek},
  },
  '1KI 20 and 21 Hebrew': {
    '1KI': {7: greek, 11: greek},
  },
  '1KI 7 and 11 Hebrew': {
    '1KI': {20: greek, 21: greek},
  },
  'EZK': {
    'EZK': {7: greek},
  },
  'TOB': {
    'TOB': {7: greek},
  },
  '1ES': {
    '1ES': {2: greek},
  },
};

void main() {
  // Каждое место канона глав набора берёт глава набора, и схемы книги, под
  // которыми эти издания лежат в каталоге, его не перехватывают.
  for (final MapEntry(key: name, value: chapters) in sets.entries) {
    for (final book in [
      VerseScheme.lxx,
      VerseScheme.org,
      VerseScheme.eng,
      VerseScheme.rsc,
      VerseScheme.rso,
      VerseScheme.vul,
    ]) {
      test('$name in a book ${book.name}: a place of the set stays in it', () {
        final schemes = bible(book, chapters);
        final MapEntry(key: code, value: own) = chapters.entries.single;
        final lasts = vs.lastVerses(VerseScheme.eng, n(code));
        for (final chapter in own.keys) {
          for (var v = 0; v <= lasts[chapter]!; v++) {
            final place = vs.fromCanonicalIn(r(code, chapter, v), schemes);
            expect(own.keys, contains(place.chapter), reason: '$chapter:$v');
            final scheme = own[place.chapter]!;
            expect(
              vs.fromCanonical(r(code, chapter, v), scheme),
              place,
              reason: '$chapter:$v',
            );
          }
        }
      });
    }
  }

  // Стих 25:19 есть только у еврейского счёта: это начало 26:1.
  test('Hebrew Numbers 25:19 is 26:1 of the Septuagint', () {
    for (final book in [VerseScheme.org, VerseScheme.lxx]) {
      final schemes = bible(book, sets['NUM']!);
      final canonical = vs.toCanonical(r('NUM', 25, 19), VerseScheme.org);
      expect(vs.fromCanonicalIn(canonical, schemes), r('NUM', 26, 1));
      expect(vs.fromCanonicalIn(r('NUM', 25, 18), schemes), r('NUM', 25, 18));
      expect(vs.fromCanonicalIn(r('NUM', 26, 1), schemes), r('NUM', 26, 1));
    }
  });

  group('Letter of Jeremiah', () {
    for (final book in [
      VerseScheme.lxx,
      VerseScheme.org,
      VerseScheme.rso,
      VerseScheme.rsc,
    ]) {
      for (final baruch in [true, false]) {
        test('in a book ${book.name}, Baruch: $baruch', () {
          final schemes = bible(
            book,
            {
              'LJE': {1: greek},
            },
            others: {if (baruch) 'BAR': book},
          );
          for (var v = 0; v <= 72; v++) {
            final canonical = vs.toCanonicalIn(r('LJE', 1, v), schemes);
            expect(canonical.book, n('BAR'), reason: '1:$v');
            final back = vs.fromCanonicalIn(canonical, schemes);
            // Стих, чьего текста в общем счёте нет отдельно, — на соседнем.
            const merged = {16: 15, 43: 42, 56: 55};
            expect(back, r('LJE', 1, merged[v] ?? v), reason: '1:$v');
          }
        });
      }
    }

    test('a module that keeps the letter in its own canon meets it too', () {
      final schemes = bible(VerseScheme.lxx, {
        'LJE': {1: greek},
      });
      for (var v = 2; v <= 73; v++) {
        expect(
          vs.fromCanonicalIn(r('LJE', 1, v), schemes),
          vs.fromCanonicalIn(r('BAR', 6, v), schemes),
          reason: '1:$v',
        );
      }
    });

    test('the Synodal letter is a verse behind the common one', () {
      // Стих → стих общего счёта; прочие — на один больше.
      const others = {1: 1, 2: 2, 3: 3, 4: 4, 5: 5, 14: 15, 15: 17, 16: 17};
      for (var v = 1; v <= 72; v++) {
        final expected = v >= 44 && v <= 50 || v == 43 ? v : others[v] ?? v + 1;
        expect(
          vs.toCanonical(r('LJE', 1, v), VerseScheme.rso),
          r('BAR', 6, expected),
          reason: '1:$v',
        );
      }
      // Заглавие письма: «Список послания, которое послал Иеремия».
      for (final v in [1, 2]) {
        expect(
          vs.fromCanonical(r('BAR', 6, v), VerseScheme.rso),
          r('LJE', 1, v),
        );
      }
      for (final v in [11, 12, 40, 56, 62]) {
        expect(
          vs.fromCanonical(r('BAR', 6, v + 1), VerseScheme.rso),
          r('LJE', 1, v),
        );
      }
    });

    test('the start of the letter is the start of Baruch 6', () {
      for (final scheme in [VerseScheme.rso, VerseScheme.lxx, greek]) {
        expect(vs.toCanonical(r('LJE', 1, 0), scheme), r('BAR', 6, 0));
        expect(vs.fromCanonical(r('BAR', 6, 0), scheme), r('LJE', 1, 0));
      }
    });

    test('without Baruch and the letter the place stays in Baruch', () {
      expect(
        vs.fromCanonicalIn(r('BAR', 6, 7), const BookSchemes()),
        r('BAR', 6, 7),
      );
    });

    test('the letter of the common count without Baruch is found', () {
      for (final own in <String, Map<int, VerseScheme>>{
        'the common count': const {},
        'the Greek one': const {1: greek},
      }.entries) {
        final schemes = bible(VerseScheme.eng, {'LJE': own.value});
        for (var v = 0; v <= 73; v++) {
          expect(
            vs.fromCanonicalIn(r('BAR', 6, v), schemes),
            own.value.isEmpty
                ? r('LJE', 1, v)
                : vs.fromCanonical(r('BAR', 6, v), greek),
            reason: '${own.key}, 6:$v',
          );
        }
      }
      // У Библии с Варухом Послание — его глава.
      final both = bible(
        VerseScheme.eng,
        {'LJE': const {}},
        others: {'BAR': VerseScheme.eng},
      );
      expect(vs.fromCanonicalIn(r('BAR', 6, 7), both), r('BAR', 6, 7));
    });

    test('a common chapter in a letter of another count is found', () {
      final schemes = bible(VerseScheme.rso, {
        'LJE': {1: VerseScheme.eng},
      });
      for (var v = 1; v <= 73; v++) {
        expect(
          vs.fromCanonicalIn(r('BAR', 6, v), schemes),
          r('LJE', 1, v),
          reason: '6:$v',
        );
      }
    });

    // Издания каталога: Послание своей книгой, а в Варухе пять глав;
    // Послание — шестая глава Варуха, и книги нет.
    const five = {1: 22, 2: 35, 3: 38, 4: 37, 5: 9};
    final apart = {
      for (final (scheme, last) in [
        (VerseScheme.eng, 73),
        (VerseScheme.lxx, 72),
        (VerseScheme.rso, 72),
      ])
        scheme.name: BookSchemes(
          schemes: {n('LJE'): scheme, n('BAR'): scheme},
          lastVerses: {
            n('LJE'): {1: last},
            n('BAR'): five,
          },
        ),
    };
    final inBaruch = {
      for (final (scheme, last) in [
        (VerseScheme.eng, 73),
        (VerseScheme.vul, 72),
        (VerseScheme.org, 73),
      ])
        '${scheme.name} BAR': BookSchemes(
          schemes: {n('BAR'): scheme},
          lastVerses: {
            n('BAR'): {...five, 6: last},
          },
        ),
    };

    test('it opens where the Bible keeps it, with Baruch of five chapters', () {
      final all = {...apart, ...inBaruch};
      all.forEach((from, source) {
        final (book, chapter) = apart.containsKey(from)
            ? (n('LJE'), 1)
            : (n('BAR'), 6);
        all.forEach((to, target) {
          for (var v = 0; v <= source.lastVerses[book]![chapter]!; v++) {
            final verse = VerseRef(book, chapter, v);
            final place = vs.fromCanonicalIn(
              vs.toCanonicalIn(verse, source),
              target,
            );
            expect(
              place.verse,
              lessThanOrEqualTo(
                target.lastVerses[place.book]?[place.chapter] ?? -1,
              ),
              reason: '$from $verse → $to $place',
            );
          }
        });
      });
    });

    test('its verses are the same words in Baruch and in its own book', () {
      for (final (from, verse, to, there) in [
        // «Beholding the multitude before them and behind them».
        ('eng', r('LJE', 1, 6), 'vul BAR', r('BAR', 6, 5)),
        ('vul BAR', r('BAR', 6, 5), 'eng', r('LJE', 1, 6)),
        ('eng', r('LJE', 1, 73), 'vul BAR', r('BAR', 6, 72)),
        ('vul BAR', r('BAR', 6, 72), 'eng', r('LJE', 1, 73)),
        ('rso', r('LJE', 1, 1), 'eng', r('LJE', 1, 1)),
        ('lxx', r('LJE', 1, 72), 'eng', r('LJE', 1, 73)),
      ]) {
        expect(
          vs.fromCanonicalIn(
            vs.toCanonicalIn(verse, (apart[from] ?? inBaruch[from])!),
            (apart[to] ?? inBaruch[to])!,
          ),
          there,
          reason: '$from $verse in $to',
        );
      }
      final part = VerseRef(n('LJE'), 1, 6, 'b');
      expect(vs.fromCanonicalIn(part, inBaruch['eng BAR']!).part, 'b');
    });

    test('Baruch 5 is not looked for in the letter', () {
      final schemes = bible(VerseScheme.lxx, {
        'LJE': {1: greek},
      });
      expect(vs.fromCanonicalIn(r('BAR', 5, 3), schemes), r('BAR', 5, 3));
    });
  });

  // Хорватское издание: Дан 3 — по Вульгате и без сотого стиха, прочее —
  // по еврейскому счёту, где под 3:33 стоит «не можем открыть уст наших».
  test('a verse the edition lacks is not the verse of another count', () {
    final croatian = BookSchemes(
      schemes: {n('DAN'): VerseScheme.org},
      chapters: {
        n('DAN'): const {3: VerseScheme.vul},
      },
      lastVerses: {
        n('DAN'): const {2: 49, 3: 99, 4: 34},
      },
    );
    for (final (canonical, there) in [
      (r('DAN', 4, 2), r('DAN', 3, 99)),
      (r('DAN', 4, 3), r('DAN', 3, 100)),
      (r('DAN', 4, 4), r('DAN', 4, 1)),
    ]) {
      expect(vs.fromCanonicalIn(canonical, croatian), there);
    }
    expect(
      Versification.former.fromCanonicalIn(r('DAN', 4, 3), croatian),
      r('DAN', 3, 33),
    );
  });

  group('segments of a range', () {
    final exodus = bible(VerseScheme.lxx, sets['EXO 38 and 38']!);

    test('fall into different chapters', () {
      expect(vs.segmentsIn(r('EXO', 40, 17), r('EXO', 40, 32), exodus), [
        (first: r('EXO', 40, 17), last: r('EXO', 40, 29)),
        (first: r('EXO', 38, 27), last: r('EXO', 38, 27)),
      ]);
    });

    test('verses in another order are one piece', () {
      final kings = bible(VerseScheme.lxx, sets['1KI all']!);
      expect(vs.segmentsIn(r('1KI', 7, 19), r('1KI', 7, 21), kings), [
        (first: r('1KI', 7, 7), last: r('1KI', 7, 9)),
      ]);
    });

    test('pass over chapters', () {
      expect(vs.segmentsIn(r('EXO', 38, 30), r('EXO', 39, 3), exodus), [
        (first: r('EXO', 39, 8), last: r('EXO', 39, 9)),
        (first: r('EXO', 36, 8), last: r('EXO', 36, 10)),
      ]);
    });

    test('of neighbouring chapters are one piece in any order', () {
      expect(vs.segmentsIn(r('EXO', 1, 3), r('EXO', 3, 5), exodus), [
        (first: r('EXO', 1, 3), last: r('EXO', 3, 5)),
      ]);
      // Скиния целиком: главы 36–39 идут в другом порядке, а стихи те же.
      expect(vs.segmentsIn(r('EXO', 35, 1), r('EXO', 40, 38), exodus), [
        (first: r('EXO', 35, 1), last: r('EXO', 40, 38)),
      ]);
      final kings = bible(VerseScheme.lxx, sets['1KI 7 and 11 Hebrew']!);
      expect(vs.segmentsIn(r('1KI', 20, 1), r('1KI', 21, 29), kings), [
        (first: r('1KI', 20, 1), last: r('1KI', 21, 43)),
      ]);
      // Начало рассказа о Навуфее соседней главы не достаёт.
      expect(vs.segmentsIn(r('1KI', 20, 40), r('1KI', 21, 3), kings), [
        (first: r('1KI', 21, 40), last: r('1KI', 21, 43)),
        (first: r('1KI', 20, 1), last: r('1KI', 20, 3)),
      ]);
    });

    test('a single verse', () {
      expect(vs.segmentsIn(r('EXO', 40, 30), r('EXO', 40, 30), exodus), [
        (first: r('EXO', 38, 27), last: r('EXO', 38, 27)),
      ]);
    });

    test('are the two ends without the Greek order', () {
      const synodal = BookSchemes(schemes: {230: VerseScheme.rsc});
      expect(
        vs.segmentsIn(
          const VerseRef(230, 9, 1),
          const VerseRef(230, 10, 18),
          synodal,
        ),
        [
          (
            first: vs.fromCanonicalIn(const VerseRef(230, 9, 1), synodal),
            last: vs.fromCanonicalIn(const VerseRef(230, 10, 18), synodal),
          ),
        ],
      );
    });
  });

  test('the list of renumbered chapters covers the tables', () {
    for (final chapters in sets.values) {
      for (final MapEntry(key: code, value: own) in chapters.entries) {
        // Числам 25 своя схема дана ради 25:19, а номера её стихов прежние.
        for (final chapter in own.keys.where((c) => (code, c) != ('NUM', 25))) {
          expect(
            Versification.isRenumbered(r(code, chapter, 1)),
            isTrue,
            reason: '$code $chapter',
          );
        }
      }
    }
    expect(Versification.isRenumbered(r('DAN', 6, 4)), isTrue);
    expect(Versification.isRenumbered(r('LJE', 1, 4)), isTrue);
    expect(Versification.isRenumbered(r('BAR', 6, 4)), isTrue);
    expect(Versification.isRenumbered(r('2ES', 8, 4)), isTrue);
    expect(Versification.isRenumbered(r('NUM', 25, 4)), isFalse);
    expect(Versification.isRenumbered(r('DAN', 2, 4)), isFalse);
    expect(Versification.isRenumbered(r('GEN', 1, 1)), isFalse);
  });
}
