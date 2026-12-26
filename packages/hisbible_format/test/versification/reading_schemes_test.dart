import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/testing.dart';
import 'package:test/test.dart';

const eng = VerseScheme.eng;
const org = VerseScheme.org;
const rso = VerseScheme.rso;
const lxx = VerseScheme.lxx;
const greek = VerseScheme.greek;
const greekalt = VerseScheme.greekalt;
const engalt2 = VerseScheme.engalt2;

int n(String code) => BookCatalog.numberOfCode(code)!;

/// Схемы глав чтения по кодам книг: [stored] — схемы книг файла, [ends] —
/// последние стихи глав, [own] — схемы глав из файла.
Map<String, Map<int, VerseScheme>> read(
  Map<String, VerseScheme> stored,
  Map<String, Map<int, int>> ends, {
  Map<String, Map<int, VerseScheme>> own = const {},
}) => {
  for (final MapEntry(:key, :value) in readingChapterSchemes(
    BookSchemes(
      schemes: {
        for (final MapEntry(:key, :value) in stored.entries) n(key): value,
      },
      chapters: {
        for (final MapEntry(:key, :value) in own.entries) n(key): value,
      },
    ),
    {for (final MapEntry(:key, :value) in ends.entries) n(key): value},
  ).entries)
    BookCatalog.codeOf(key): value,
};

/// Главы Исхода, по которым узнают Септуагинту.
const sign = {37: 21, 38: 27, 39: 23};

void main() {
  group('Daniel 5 and 6', () {
    Map<int, VerseScheme>? daniel(VerseScheme scheme, Map<int, int> ends) =>
        read({'DAN': scheme}, {'DAN': ends})['DAN'];
    const hebrew = {5: org, 6: org};

    test('with Hebrew numbers are read as Hebrew', () {
      expect(daniel(rso, {4: 34, 5: 30, 6: 29, 14: 42}), hebrew);
      expect(daniel(eng, {4: 37, 5: 30, 6: 29}), hebrew);
    });

    test('with the numbers of their scheme stay', () {
      expect(daniel(rso, {5: 31, 6: 28}), isNull);
      expect(daniel(eng, {5: 31, 6: 28}), isNull);
      expect(daniel(VerseScheme.rsc, {5: 30, 6: 29}), isNull);
      expect(daniel(org, {5: 30, 6: 29}), isNull);
    });

    // Схему получает и пропавшая глава 5: по ней 5:31 общего счёта находит
    // свой текст в 6:1.
    test('without chapter 5 chapter 6 is enough', () {
      expect(daniel(rso, {6: 29}), hebrew);
      expect(daniel(eng, {6: 29}), hebrew);
      for (final stored in [rso, eng]) {
        final schemes = BookSchemes(
          schemes: {n('DAN'): stored},
          chapters: {
            n('DAN'): daniel(stored, {6: 29})!,
          },
        );
        VerseRef place(int chapter, int verse) => Versification.standard
            .fromCanonicalIn(VerseRef(n('DAN'), chapter, verse), schemes);
        expect(place(5, 31), VerseRef(n('DAN'), 6, 1));
        expect(place(6, 1), VerseRef(n('DAN'), 6, 2));
        expect(place(5, 30), VerseRef(n('DAN'), 5, 30));
      }
    });

    test('a cut chapter 6 goes by chapter 5, but only from rso', () {
      expect(daniel(rso, {5: 30, 6: 10}), hebrew);
      expect(daniel(rso, {5: 30}), {5: org});
      expect(daniel(eng, {5: 30, 6: 10}), isNull);
      expect(daniel(rso, {5: 31, 6: 10}), isNull);
    });
  });

  test('Nehemiah 7 with 73 verses is read as the English one', () {
    final vs = Versification.standard;
    final book = n('NEH');
    Map<int, VerseScheme>? nehemiah(VerseScheme scheme, Map<int, int> ends) =>
        read({'NEH': scheme}, {'NEH': ends})['NEH'];
    expect(nehemiah(org, {7: 73}), {7: eng});
    expect(nehemiah(org, {7: 72}), isNull);
    expect(nehemiah(org, {8: 18}), isNull);
    for (final scheme in [eng, rso, VerseScheme.rsc]) {
      expect(nehemiah(scheme, {7: 73}), isNull);
    }

    final french = BookSchemes(
      schemes: {book: org},
      chapters: {
        book: const {7: eng},
      },
    );
    for (final (chapter, last) in [(6, 19), (7, 73), (8, 18)]) {
      for (var verse = 1; verse <= last; verse++) {
        final ref = VerseRef(book, chapter, verse);
        expect(vs.toCanonicalIn(ref, french), ref);
        expect(vs.fromCanonicalIn(ref, french), ref);
      }
    }
  });

  test('Isaiah 63 and 64 with 64:12 are read as the English ones', () {
    Map<int, VerseScheme>? isaiah(VerseScheme scheme, Map<int, int> ends) =>
        read({'ISA': scheme}, {'ISA': ends})['ISA'];
    const english = {63: eng, 64: eng};
    for (final scheme in [org, lxx]) {
      expect(isaiah(scheme, {63: 19, 64: 12}), english);
      expect(isaiah(scheme, {63: 19, 64: 11}), isNull);
      expect(isaiah(scheme, {63: 19}), isNull);
      expect(isaiah(scheme, {64: 12}), {64: eng});
    }
    for (final scheme in [eng, rso, VerseScheme.rsc]) {
      expect(isaiah(scheme, {63: 19, 64: 12}), isNull);
    }
  });

  test('every verse of Isaiah 63 and 64 of a Dutch Bible is its own', () {
    final vs = Versification.standard;
    final book = n('ISA');
    final dutch = BookSchemes(
      schemes: {book: org},
      chapters: {
        book: const {63: eng, 64: eng},
      },
    );
    for (final (chapter, last) in [(62, 12), (63, 19), (64, 12), (65, 25)]) {
      for (var verse = 1; verse <= last; verse++) {
        final ref = VerseRef(book, chapter, verse);
        expect(vs.toCanonicalIn(ref, dutch), ref);
        expect(vs.fromCanonicalIn(ref, dutch), ref);
      }
    }
  });

  test('2 Esdras 8 not numbered as the Synodal is read as the common one', () {
    Map<int, VerseScheme>? esdras(VerseScheme scheme, Map<int, int> ends) =>
        read({'2ES': scheme}, {'2ES': ends})['2ES'];
    expect(esdras(rso, {7: 70, 8: 63, 10: 60, 14: 48}), isNull);
    expect(esdras(rso, {8: 63}), isNull);
    expect(esdras(rso, {8: 63, 10: 60, 14: 47}), {8: org, 14: VerseScheme.vul});
    expect(esdras(rso, {8: 63, 10: 59, 14: 48}), {8: org});
    expect(esdras(eng, {8: 63, 10: 59, 14: 48}), isNull);
  });

  group('chapters that editions of one scheme number in several ways', () {
    const vul = VerseScheme.vul;
    // Дан 5 и 6 по-еврейски и по-английски.
    const hebrew = {5: 30, 6: 29};
    const english = {5: 31, 6: 28};
    Map<int, VerseScheme>? daniel(
      VerseScheme scheme,
      Map<int, int> ends, {
      bool septuagint = false,
    }) => read(
      {'DAN': scheme},
      {'DAN': ends, if (septuagint) 'EXO': sign},
    )['DAN'];

    test('2 Corinthians 13', () {
      Map<int, VerseScheme>? letter(VerseScheme scheme, int last) => read(
        {'2CO': scheme},
        {
          '2CO': {12: 21, 13: last},
        },
      )['2CO'];
      expect(letter(eng, 13), {13: org});
      expect(letter(eng, 14), isNull);
      for (final scheme in [org, rso, VerseScheme.rsc, lxx]) {
        expect(letter(scheme, 13), isNull);
        expect(letter(scheme, 14), {13: eng});
      }
    });

    test('2 Esdras 14 and 16', () {
      Map<int, VerseScheme>? esdras(VerseScheme scheme, Map<int, int> ends) =>
          read({'2ES': scheme}, {'2ES': ends})['2ES'];
      expect(esdras(rso, {14: 48, 16: 78}), isNull);
      expect(esdras(rso, {14: 47, 16: 78}), {14: vul});
      expect(esdras(lxx, {14: 47, 16: 78}), {14: vul, 16: vul});
      expect(esdras(lxx, {14: 48, 16: 78}), isNull);
      expect(esdras(eng, {14: 47, 16: 78}), isNull);
    });

    test('Tobit 10 and 11', () {
      final tob = BookCatalog.numberOfCode('TOB')!;
      Map<int, VerseScheme>? tobit(VerseScheme scheme, Map<int, int> ends) =>
          read({'TOB': scheme}, {'TOB': ends})['TOB'];
      expect(tobit(eng, {10: 12, 11: 19}), isNull);
      expect(tobit(eng, {10: 13, 11: 19}), {10: greek});
      expect(tobit(eng, {10: 14, 11: 19}), {10: greekalt});
      // Схема главы из файла, в которой 14 стихов нет.
      expect(
        readingChapterSchemes(
          BookSchemes(
            schemes: {tob: lxx},
            chapters: {
              tob: const {10: eng, 11: eng},
            },
          ),
          {
            tob: {10: 14, 11: 19},
          },
        )[tob],
        {10: greekalt, 11: eng},
      );
      // Счёт издания Ральфса: его выдаёт Тов 5:23.
      for (final (fifth, expected) in [
        (23, {5: org, 10: greekalt, 11: engalt2}),
        (22, {10: greekalt, 11: eng}),
      ]) {
        expect(
          readingChapterSchemes(
            BookSchemes(
              schemes: {tob: lxx},
              chapters: {
                tob: const {10: eng, 11: eng},
              },
            ),
            {
              tob: {5: fifth, 10: 14, 11: 19},
            },
          )[tob],
          expected,
        );
      }
      expect(tobit(rso, {10: 13, 11: 18}), isNull);
      expect(tobit(org, {10: 14, 11: 18}), isNull);
      expect(tobit(org, {10: 13, 11: 18}), {10: rso});
      expect(tobit(lxx, {10: 13, 11: 18}), {10: rso});
      expect(tobit(org, {10: 14, 11: 19}), {10: greekalt, 11: engalt2});
    });

    test('Daniel 3 with the Song', () {
      expect(daniel(rso, {3: 100, ...english}), isNull);
      expect(daniel(rso, {3: 33, ...english}), isNull);
      expect(daniel(eng, {3: 30, ...english}), isNull);
      expect(daniel(org, {3: 33, ...hebrew}), isNull);
      expect(daniel(org, {3: 100, ...hebrew}), {3: vul});
      expect(daniel(rso, {3: 100, ...hebrew}), {3: vul, 5: org, 6: org});
      expect(daniel(rso, {3: 97, ...hebrew}), {3: vul, 5: org, 6: org});
      expect(daniel(rso, {3: 97, ...english}), {3: greekalt});
      expect(daniel(org, {3: 97, ...hebrew}, septuagint: true), {3: greek});
      expect(daniel(org, {3: 97, ...hebrew}), isNull);
    });

    test('the Song in a book of its own', () {
      Map<int, VerseScheme>? song(VerseScheme scheme, int last, {int? kings}) =>
          read(
            {'S3Y': scheme},
            {
              'S3Y': {1: last},
              if (kings != null) ...{
                'EXO': sign,
                '1KI': {7: kings},
              },
            },
          )['S3Y'];
      expect(song(eng, 68), isNull);
      expect(song(org, 67), isNull);
      expect(song(org, 90), {1: lxx});
      expect(song(eng, 91), {1: lxx});
      expect(song(lxx, 90), isNull);
      expect(song(org, 67, kings: 50), {1: greek});
      expect(song(org, 67, kings: 49), {1: greek});
      expect(song(org, 67, kings: 51), {1: greekalt});
      // Вырезанная из Даниила: порядок её стихов известен.
      expect(song(vul, 67, kings: 50), isNull);
    });
  });

  group('Septuagint', () {
    test('Ralfs with the numbers of his edition', () {
      expect(
        read(
          {for (final c in 'EXO NUM JOS 1KI EZK'.split(' ')) c: lxx},
          {
            'EXO': {35: 35, 36: 40, ...sign, 40: 32},
            'NUM': {1: 54, 2: 34, 25: 18, 26: 65},
            'JOS': {24: 33},
            '1KI': {7: 49, 11: 44, 20: 29, 21: 43},
            'EZK': {7: 27},
          },
        ),
        {
          'EXO': {36: greekalt, 37: greek, 38: greek, 39: greek, 40: greekalt},
          'NUM': {1: greek, 25: greek, 26: greek},
          'JOS': {24: greek},
          '1KI': {7: greek, 11: greekalt, 20: greek, 21: greek},
          'EZK': {7: greek},
        },
      );
    });

    test('Brenton, with other schemes in the file', () {
      expect(
        read(
          {'EXO': lxx, 'NUM': org, '1KI': lxx},
          {
            'EXO': {36: 38, ...sign, 40: 38},
            'NUM': {1: 54, 25: 18, 26: 65},
            '1KI': {7: 50, 11: 43, 20: 29, 21: 43},
          },
        ),
        {
          'EXO': {for (var c = 36; c <= 40; c++) c: greek},
          'NUM': {1: greek, 25: greek, 26: greek},
          '1KI': {7: greek, 11: greek, 20: greek, 21: greek},
        },
      );
    });

    test('LXX2012, whose Kings go in the Hebrew order', () {
      expect(
        read(
          {'EXO': eng, 'NUM': VerseScheme.rsc, 'JOS': eng, '1KI': eng},
          {
            'EXO': {36: 40, ...sign, 40: 38},
            'NUM': {1: 54, 25: 18, 26: 65},
            'JOS': {24: 33},
            '1KI': {7: 51, 11: 43, 20: 29, 21: 43},
          },
        ),
        {
          'EXO': {36: greekalt, 37: greek, 38: greek, 39: greek, 40: greek},
          'NUM': {1: greek, 25: greek, 26: greek},
          '1KI': {20: greek, 21: greek},
        },
      );
    });

    test('a translation with 1 Kings 20 and 21 in the Hebrew order', () {
      final found = read(
        {for (final c in 'EXO JOS 1KI TOB 1ES LJE'.split(' ')) c: lxx},
        {
          'EXO': {36: 38, ...sign, 40: 38},
          'JOS': {24: 34},
          '1KI': {7: 50, 11: 43, 20: 43, 21: 29},
          'TOB': {5: 23, 7: 17},
          '1ES': {2: 26},
          'LJE': {1: 72},
        },
      );
      expect(found['EXO'], {
        36: greek,
        37: greek,
        38: greek,
        39: greekalt,
        40: greek,
      });
      expect(found['JOS'], {24: greek});
      expect(found['1KI'], {7: greek, 11: greek});
      expect(found['TOB'], {7: greek});
      expect(found['1ES'], {2: greek});
      expect(found['LJE'], {1: greek});
    });

    test('Tobit 5 without verse 23: these books go by their scheme', () {
      final found = read(
        {'EXO': lxx, 'TOB': lxx, '1ES': lxx, 'LJE': lxx},
        {
          'EXO': sign,
          'TOB': {5: 22, 7: 17},
          '1ES': {2: 26},
          'LJE': {1: 72},
        },
      );
      expect(found.keys, ['EXO']);
    });

    test('a chapter of another length keeps the scheme of the file', () {
      expect(
        read(
          {'EXO': lxx, 'NUM': lxx},
          {
            'EXO': {36: 39, ...sign, 40: 30},
            'NUM': {1: 53, 26: 65},
          },
        ),
        {
          'EXO': {37: greek, 38: greek, 39: greek},
          'NUM': {26: greek},
        },
      );
    });

    test('Numbers of a common translation next to the Greek Exodus stay', () {
      final found = read(
        {'EXO': lxx, 'NUM': eng},
        {
          'EXO': sign,
          'NUM': {1: 54, 25: 18, 26: 65},
        },
      );
      expect(found.keys, ['EXO']);
    });

    test('nothing without the sign', () {
      expect(
        read(
          {'EXO': eng, 'NUM': lxx, '1KI': lxx},
          {
            'EXO': {36: 38, 37: 29, 38: 31, 39: 43, 40: 38},
            'NUM': {1: 54, 25: 18, 26: 65},
            '1KI': {7: 50, 20: 29, 21: 43},
          },
        ),
        isEmpty,
      );
    });
  });

  test('the scheme of the file wins over the rule', () {
    expect(
      read(
        {'EXO': lxx, 'DAN': rso},
        {
          'EXO': {36: 38, ...sign},
          'DAN': {5: 30, 6: 29},
        },
        own: {
          'EXO': {37: org},
          'DAN': {6: VerseScheme.rsc},
        },
      ),
      {
        'EXO': {36: greek, 37: org, 38: greek, 39: greek},
        'DAN': {5: org, 6: VerseScheme.rsc},
      },
    );
  });

  test('a module gives both the schemes of the file and of the reading', () {
    final dir = Directory.systemTemp.createTempSync('reading_schemes');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/m.hb';
    writeBibleFixture(
      path,
      books: const [FixtureBook(340, 'Dan'), FixtureBook(10, 'Gen')],
      verses: {
        (10, 1, 1): 'a',
        (340, 5, 30): 'b',
        (340, 6, 29): 'c',
        (340, 14, 42): 'd',
      },
      schemes: {340: rso, 10: eng},
      chapterSchemes: {
        340: {14: org},
      },
    );
    final module = BibleModule.open(path);
    addTearDown(module.close);
    final daniel = module.book(340)!;

    expect(daniel.scheme, rso);
    expect(daniel.chapterSchemes, {5: org, 6: org, 14: org});
    expect(daniel.storedChapterSchemes, {14: org});
    expect(daniel.replacedSchemes, {5: rso, 6: rso});
    expect(module.schemes.chapters, {340: daniel.chapterSchemes});
    expect(module.schemes.replaced, {340: daniel.replacedSchemes});
    expect(module.storedSchemes.chapters, {
      340: {14: org},
    });
    expect(module.storedSchemes.replaced, isEmpty);
    expect(module.book(10)!.replacedSchemes, isEmpty);

    // Главы 5 в файле нет: схема у неё есть, а мест в ней не ставили.
    final short = '${dir.path}/short.hb';
    writeBibleFixture(
      short,
      books: const [FixtureBook(340, 'Dan')],
      verses: {(340, 6, 29): 'c'},
      schemes: {340: rso},
    );
    final cut = BibleModule.open(short);
    addTearDown(cut.close);
    expect(cut.book(340)!.chapterSchemes, {5: org, 6: org});
    expect(cut.book(340)!.replacedSchemes, {6: rso});
  });

  group('Odes', () {
    const odes = Versification.odesBook;
    const songs = [5, 6, 7, 8, 9, 11, 13];
    final standard = Versification.standard;

    // Модуль с Одами, у которых есть стихи [verses]: глава → номера;
    // [empty] — номера с пустым текстом.
    BibleModule moduleOf(
      Map<int, List<int>> verses, {
      Map<int, List<int>> empty = const {},
    }) {
      final dir = Directory.systemTemp.createTempSync('odes');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/m.hb';
      writeBibleFixture(
        path,
        books: const [FixtureBook(odes, 'Odes')],
        verses: {
          for (final MapEntry(:key, :value) in empty.entries)
            for (final verse in value) (odes, key, verse): '',
          for (final MapEntry(:key, :value) in verses.entries)
            for (final verse in value) (odes, key, verse): 'song',
        },
      );
      final module = BibleModule.open(path);
      addTearDown(module.close);

      return module;
    }

    List<int> upTo(int last, {int from = 1}) => [
      for (var verse = from; verse <= last; verse++) verse,
    ];

    test('numbered from one are read as SIL numbers them', () {
      final module = moduleOf({1: upTo(19), 5: upTo(12), 6: upTo(8)});
      final book = module.book(odes)!;
      expect(book.chapterSchemes, {5: lxx, 6: lxx});
      expect(book.storedChapterSchemes, isEmpty);
      expect(book.replacedSchemes, {5: eng, 6: eng});
      const third = VerseRef(odes, 5, 3);
      final canonical = standard.toCanonicalIn(third, module.schemes);
      expect(canonical, const VerseRef(odes, 5, 11));
      expect(standard.fromCanonicalIn(canonical, module.schemes), third);
    });

    test('one song from one tells the numbers of the others', () {
      expect(moduleOf({5: upTo(12), 7: upTo(20)}).schemes.chapters, {
        odes: {5: lxx, 7: lxx},
      });
      // Обрывок без начала песни считает так же, как её соседка.
      expect(
        moduleOf({
          5: [9, 10],
          6: upTo(8),
        }).schemes.chapters,
        {
          odes: {5: lxx, 6: lxx},
        },
      );
    });

    test('any song tells the numbers alone', () {
      const counts = {5: 12, 6: 8, 7: 20, 8: 37, 9: 22, 11: 11, 13: 4};
      counts.forEach((ode, count) {
        expect(moduleOf({ode: upTo(count)}).schemes.chapters, {
          odes: {ode: lxx},
        });
      });
    });

    test('a song past the count from one keeps the source numbers', () {
      final module = moduleOf({
        5: upTo(12),
        9: [...upTo(55, from: 46), ...upTo(79, from: 68)],
      });
      expect(module.schemes.chapters, {
        odes: {5: lxx},
      });
    });

    test('a verse past the song but before its source has no pair', () {
      final module = moduleOf(
        {
          5: upTo(12),
          13: [5],
        },
        empty: {13: upTo(4)},
      );
      final own = standard.toCanonicalIn(
        const VerseRef(odes, 13, 5),
        module.schemes,
      );
      expect(standard.mainPlaceOf(own), isNull);
    });

    test('the last verse of a song is still counted from one', () {
      expect(
        moduleOf({
          5: [12],
          6: upTo(8),
        }).schemes.chapters,
        {
          odes: {5: lxx, 6: lxx},
        },
      );
    });

    test('a song without its first verse still counts from one', () {
      expect(moduleOf({5: upTo(12, from: 2)}).schemes.chapters, {
        odes: {5: lxx},
      });
    });

    test('with the numbers of the source stay', () {
      expect(moduleOf({5: upTo(20, from: 9)}).schemes.chapters, isEmpty);
      expect(moduleOf({5: upTo(12, from: 9)}).schemes.chapters, isEmpty);
      expect(moduleOf({1: upTo(19), 14: upTo(46)}).schemes.chapters, isEmpty);
    });

    test('empty verses before a song do not count', () {
      final module = moduleOf(
        {5: upTo(20, from: 9), 13: upTo(32, from: 29)},
        empty: {5: upTo(8), 13: upTo(28)},
      );
      expect(module.schemes.chapters, isEmpty);
    });

    test('the seven songs are renumbered and have lengths in both', () {
      for (var ode = 1; ode <= 14; ode++) {
        expect(
          Versification.isRenumbered(VerseRef(odes, ode, 1)),
          songs.contains(ode),
          reason: 'ode $ode',
        );
      }
      for (final scheme in [eng, lxx]) {
        final lasts = standard.lastVerses(scheme, odes);
        for (final ode in songs) {
          expect(lasts[ode], isNotNull, reason: '${scheme.name} $ode');
        }
      }
      expect(standard.lastVerses(lxx, odes)[5], 12);
      expect(standard.lastVerses(eng, odes)[5], 20);
    });
  });
}
