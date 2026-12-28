import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

const eng = VerseScheme.eng;
const org = VerseScheme.org;
const rso = VerseScheme.rso;
const rsc = VerseScheme.rsc;
const vul = VerseScheme.vul;
const lxx = VerseScheme.lxx;
const greek = VerseScheme.greek;
const greekalt = VerseScheme.greekalt;
const dutch = VerseScheme.dutch;
const engalt = VerseScheme.engalt;
const engalt2 = VerseScheme.engalt2;

int n(String code) => BookCatalog.numberOfCode(code)!;

/// Схемы глав чтения строкой на схему: `greek: LEV 8, NUM 27`. [ends] — главы
/// `EXO 37:21`, [stored] — схемы книг файла, прочие книги — [other].
Map<VerseScheme, String> read(
  String ends, {
  Map<String, VerseScheme> stored = const {},
  VerseScheme other = eng,
}) {
  final lasts = <int, Map<int, int>>{};
  for (final place in ends.split(', ')) {
    final [code, numbers] = place.split(' ');
    final [chapter, last] = numbers.split(':').map(int.parse).toList();
    (lasts[n(code)] ??= {})[chapter] = last;
  }
  final chapters = readingChapterSchemes(
    BookSchemes(
      schemes: {
        for (final book in lasts.keys)
          book: stored[BookCatalog.codeOf(book)] ?? other,
      },
    ),
    lasts,
  );
  final found = <VerseScheme, List<String>>{};
  for (final book in chapters.keys.toList()..sort()) {
    final value = chapters[book]!;
    for (final MapEntry(key: chapter, value: scheme) in value.entries) {
      (found[scheme] ??= []).add('${BookCatalog.codeOf(book)} $chapter');
    }
  }

  return {
    for (final MapEntry(:key, :value) in found.entries) key: value.join(', '),
  };
}

/// Главы, которые узнают по длине: глава и последний стих, схемы книги, схема
/// главы.
const byLength = '''
EXO 22:31 lxx eng
EXO 40:36 eng vul
LEV 14:57 rsc eng
NUM 12:16 rsc eng
NUM 17:28 rsc org
DEU 5:30 org greek
DEU 29:29 org,lxx eng
JOS 21:43 eng vul
JDG 5:32 eng vul
1SA 21:15 org eng
1SA 21:15 lxx greek
1KI 22:54 eng org
1CH 12:40 org eng
NEH 3:37 eng org
NEH 4:17 eng org
JOB 16:23 rsc vul
JOB 41:25 rsc vul
PSA 2:13 lxx vul
PSA 15:11 vul lxx
PSA 101:9 org greek
SNG 5:17 eng vul
SNG 6:12 eng vul
PRO 18:22 eng,rsc lxx
JER 9:26 lxx eng
JER 37:20 eng vul
EZK 21:37 eng org
DAN 4:37 org,rso eng
DAN 13:64 org rso
DAN 14:42 org rso
AMO 6:15 eng vul
JON 2:11 vul org
MIC 5:14 eng vul
HAG 2:24 eng vul
MAL 3:24 eng org
2ES 7:70 eng rso
2ES 10:60 lxx rso
SIR 33:33 eng engalt
SIR 35:26 eng vul
SIR 36:28 eng vul
SIR 41:24 org,lxx eng
SIR 41:27 org,lxx greekalt
BAR 6:72 org vul
MAT 17:26 eng vul
JHN 6:72 eng vul
''';

/// Приметы Септуагинты: главы об устройстве скинии.
const sign = 'EXO 37:21, EXO 38:27, EXO 39:23';

void main() {
  group('a chapter known by its last verse', () {
    for (final line in byLength.trim().split('\n')) {
      final [code, numbers, from, to] = line.split(' ');
      final [chapter, last] = numbers.split(':').map(int.parse).toList();
      final schemes = [for (final name in from.split(',')) schemeOf(name)];
      final scheme = schemeOf(to);

      test('$code $chapter', () {
        for (final stored in VerseScheme.values.where((s) => s.inFiles)) {
          expect(
            read('$code $numbers', other: stored)[scheme],
            schemes.contains(stored) ? '$code $chapter' : isNull,
            reason: stored.name,
          );
        }
        for (final stored in schemes) {
          expect(
            read('$code $chapter:${last - 1}', other: stored),
            isEmpty,
            reason: 'обрезанная глава',
          );
          expect(
            read('$code $chapter:${last + 1}', other: stored)[scheme],
            isNull,
            reason: 'глава длиннее',
          );
        }
      });

      test('$code $chapter: the scheme has all its verses', () {
        expect(
          Versification.standard.lastVerses(scheme, n(code))[chapter],
          greaterThanOrEqualTo(last),
        );
      });
    }
  });

  group('Vulgate', () {
    test('Douay-Rheims: Exodus 39 and Daniel 3 go by Sirach 24', () {
      const chapters = 'EXO 39:43, DAN 3:100';
      expect(
        read('$chapters, SIR 24:47', stored: const {'DAN': rso, 'SIR': vul}),
        {vul: 'EXO 39, DAN 3'},
      );
      expect(
        read('$chapters, SIR 24:34', stored: const {'DAN': rso, 'SIR': vul}),
        isEmpty,
      );
    });

    test('Isaiah 45 and 46, 1 Thessalonians 4, 2 Thessalonians 2', () {
      const own = 'ISA 45:26, ISA 46:12, 1TH 4:17, 2TH 2:16';
      const common = 'ISA 45:25, ISA 46:13, 1TH 4:18, 2TH 2:17';
      const chapters = 'ISA 45, ISA 46, 1TH 4, 2TH 2';
      expect(read(own), {vul: chapters});
      expect(read(own, other: vul), isEmpty);
      expect(read(common, other: vul), {eng: chapters});
      expect(read(common), isEmpty);
    });

    test('Isaiah 8 goes by Sirach 24', () {
      expect(read('ISA 8:22, SIR 24:47'), {rsc: 'ISA 8'});
      expect(read('ISA 8:23, SIR 24:47'), isEmpty);
      expect(read('ISA 8:22, SIR 24:34'), isEmpty);
    });

    test('Hosea 6 goes by Sirach 24', () {
      const stored = {'HOS': rsc};
      expect(read('HOS 6:11, SIR 24:47', stored: stored), {vul: 'HOS 6'});
      expect(read('HOS 6:11, SIR 24:32', stored: stored), isEmpty);
    });

    test('Bel after Susanna of 65 verses', () {
      expect(read('DAN 13:65, DAN 14:42'), {vul: 'DAN 13, DAN 14'});
      // Библия 1939 года.
      expect(read('DAN 13:65, DAN 14:41'), {vul: 'DAN 13', engalt2: 'DAN 14'});
      expect(read('DAN 13:64, DAN 14:42', other: rso), isEmpty);
    });

    test('the additions of Esther', () {
      const ends =
          'EST 10:13, EST 11:12, EST 12:6, EST 13:18, EST 14:19, EST 16:24';
      expect(read('$ends, EST 15:19'), {
        vul: [for (var c = 10; c <= 16; c++) 'EST $c'].join(', '),
      });
      expect(read('$ends, EST 15:16'), isEmpty);
    });

    test('Sirach 29, Judith 4 and Tobit 7 of Douay-Rheims', () {
      expect(read('SIR 29:34, JDT 4:16', other: vul), {
        greekalt: 'JDT 4, SIR 29',
      });
      expect(read('TOB 7:20, JDT 4:16', other: vul), {
        greekalt: 'TOB 7, JDT 4',
      });
      expect(read('TOB 7:20, JDT 4:17', other: vul), isEmpty);
      expect(read('TOB 7:20, JDT 4:16'), isEmpty);
      expect(read('SIR 29:35, JDT 4:17', other: vul), isEmpty);
      expect(read('SIR 29:34, JDT 4:16'), isEmpty);
    });
  });

  group('one translation', () {
    test('Crampon goes by Sirach 35 and 36', () {
      const ends =
          'MAT 17:27, DAN 14:42, TOB 5:22, TOB 6:19, TOB 8:21, TOB 9:6, '
          'TOB 14:15, 1MA 12:54, 2MA 12:46, SIR 3:29, SIR 17:27, SIR 19:27, '
          'SIR 32:23, SIR 42:25';
      const stored = {'DAN': org, 'TOB': org};
      expect(read('$ends, SIR 35:26, SIR 36:28', stored: stored), {
        eng: 'TOB 8',
        vul: 'SIR 36, 1MA 12, 2MA 12, MAT 17',
        greek: 'SIR 3, SIR 17, SIR 19, SIR 42',
        greekalt: 'TOB 5, TOB 6, TOB 9, TOB 14, SIR 32, SIR 35, DAN 14',
      });
      // Без приметы главы той же длины считаются как все.
      expect(read('$ends, SIR 35:20, SIR 36:27', stored: stored), {
        rso: 'DAN 14',
      });
      // Глава, которую оборвали, счёта издания не получает.
      expect(read('SIR 17:26, SIR 35:26, SIR 36:28'), {
        vul: 'SIR 36',
        greekalt: 'SIR 35',
      });
    });

    test('Wycliffe: the Song goes by Tobit of the Vulgate', () {
      expect(read('S3Y 1:68', stored: const {'S3Y': eng}), isEmpty);
      expect(read('S3Y 1:68, TOB 7:19', stored: const {'TOB': vul}), {
        rsc: 'S3Y 1',
      });
      expect(read('S3Y 1:67, TOB 7:19', stored: const {'TOB': vul}), isEmpty);
      // Главы Сираха длиной с KJV, а делит он их по Вульгате.
      const own = 'S3Y 1:68, TOB 7:19';
      const sirach = 'SIR 14:27, SIR 17:32, SIR 20:32, SIR 23:28';
      expect(read('$own, $sirach', stored: const {'TOB': vul}), {
        rsc: 'SIR 14, SIR 17, SIR 20, SIR 23, S3Y 1',
      });
      expect(read(sirach), isEmpty);
      expect(read('$own, ISA 8:22', stored: const {'TOB': vul}), {
        rsc: 'ISA 8, S3Y 1',
      });
      expect(read('$own, ISA 8:23', stored: const {'TOB': vul}), {
        rsc: 'S3Y 1',
      });
      const slave = 'SIR 32:24, SIR 33:31';
      expect(read('$own, $slave', stored: const {'TOB': vul}), {
        rsc: 'S3Y 1',
        engalt: 'SIR 32',
        engalt2: 'SIR 33',
      });
      expect(read(slave), isEmpty);
    });

    test('the World English Bible: Sirach 17 and Bel', () {
      expect(read('SIR 17:32, SIR 33:33'), {org: 'SIR 17', engalt: 'SIR 33'});
      expect(read('SIR 17:32, SIR 33:31'), isEmpty);
      const daniel = 'DAN 3:97, DAN 5:31, DAN 6:28';
      expect(read('$daniel, DAN 14:42', other: rso), {
        greekalt: 'DAN 3',
        engalt: 'DAN 14',
      });
      // У Синодального в третьей главе сто стихов.
      expect(
        read('DAN 3:100, DAN 5:31, DAN 6:28, DAN 14:42', other: rso),
        isEmpty,
      );
    });

    test('First Samuel 20 goes by the English chapter 21', () {
      expect(read('1SA 20:42, 1SA 21:15', other: org), {eng: '1SA 20, 1SA 21'});
      expect(read('1SA 20:42, 1SA 21:16', other: org), isEmpty);
    });

    test('Sirach 22 and 29, whose length the scheme of the book has', () {
      const ends = 'SIR 22:27, SIR 29:28';
      const croatian = 'PSA 51:20, PSA 52:10, PSA 54:8, PSA 60:13';
      expect(read('$croatian, $ends', other: org), {
        greek: 'PSA 51, PSA 52, PSA 54, PSA 60, SIR 29',
        greekalt: 'SIR 22',
      });
      expect(read('DAN 13:64, DAN 14:41, $ends', other: org), {
        rso: 'DAN 13',
        greek: 'SIR 29, DAN 14',
        greekalt: 'SIR 22',
      });
      expect(read(ends, other: org), isEmpty);
    });

    test('the Dutch Bible of 1939: Sirach 22 goes by Sirach 16', () {
      const stored = {'SIR': org};
      expect(read('SIR 16:31, SIR 22:27', stored: stored), {
        greekalt: 'SIR 16, SIR 22',
      });
      expect(read('SIR 16:30, SIR 22:27', stored: stored), isEmpty);
      const own =
          'TOB 7:20, WIS 16:29, SIR 12:18, SIR 23:27, SIR 29:28, SIR 41:27, '
          'SIR 45:26, SIR 47:25, BAR 6:73, 2MA 8:36';
      expect(read('SIR 16:31, SIR 22:27, $own', stored: stored), {
        greekalt: 'SIR 16, SIR 22',
        greek: 'SIR 29',
        engalt:
            'TOB 7, WIS 16, SIR 12, SIR 23, SIR 41, SIR 45, SIR 47, BAR 6, '
            '2MA 8',
      });
    });

    test('Hui and Tok Pisin: Tobit 5 and 9', () {
      const tobit = 'TOB 5:21, TOB 9:6';
      const stored = {'SIR': org};
      expect(read('$tobit, TOB 11:18, SIR 23:27, SIR 33:32', stored: stored), {
        greek: 'TOB 5, TOB 9',
        engalt: 'TOB 11',
        rsc: 'SIR 33',
        eng: 'SIR 23',
      });
      const rest = 'TOB 11:19, TOB 12:22, TOB 13:18, TOB 14:15';
      expect(read('$tobit, $rest, SIR 23:27, SIR 33:33', stored: stored), {
        greek: 'TOB 5, TOB 9',
        engalt: 'TOB 11, TOB 12, TOB 13, TOB 14',
        eng: 'SIR 23',
      });
      expect(read('TOB 5:22, TOB 9:6'), isEmpty);
      expect(read(tobit, other: org), isEmpty);
    });

    test('Baruch 6 of the Croatian and the Shi goes by Judith 5', () {
      expect(read('BAR 6:72, JDT 5:24', other: org), {greek: 'BAR 6'});
      expect(read('BAR 6:72, JDT 5:29', other: org), {vul: 'BAR 6'});
    });

    test('Shi: Tobit 3 and 8', () {
      const stored = {'TOB': rso, 'MAL': org};
      const own = 'TOB 11:18, MAL 3:24';
      expect(read('$own, TOB 3:17, TOB 8:21', stored: stored), {
        eng: 'TOB 3',
        greek: 'TOB 8',
        greekalt: 'TOB 11',
      });
      expect(read('$own, TOB 6:19', stored: stored)[greekalt], 'TOB 6, TOB 11');
      expect(
        read(
          '$own, TOB 12:21, TOB 13:17, JDT 4:15',
          stored: const {'TOB': rso, 'MAL': org, 'JDT': org},
        ),
        {greekalt: 'TOB 11', engalt: 'TOB 12, TOB 13, JDT 4'},
      );
    });

    test('Shi: Tobit 9, 11, 14 and Bel', () {
      const tobit = 'TOB 9:6, TOB 11:18, TOB 14:15';
      expect(read('$tobit, MAL 3:24', stored: const {'TOB': rso, 'MAL': org}), {
        greekalt: 'TOB 9, TOB 11, TOB 14',
      });
      expect(
        read('TOB 11:18, MAL 3:18', stored: const {'TOB': rso, 'MAL': eng}),
        isEmpty,
      );
      expect(read('DAN 13:64, DAN 14:41', other: org), {
        rso: 'DAN 13',
        greek: 'DAN 14',
      });
      expect(read('DAN 13:63, DAN 14:41', other: org), isEmpty);
      expect(
        read(
          'DAN 13:64, DAN 14:41, SIR 22:27',
          stored: const {'DAN': org, 'SIR': org},
        ),
        {rso: 'DAN 13', greek: 'DAN 14', greekalt: 'SIR 22'},
      );
      expect(read('SIR 22:27', other: org), isEmpty);
    });

    test('Dutch: the count of the Statenvertaling goes by Exodus 5 and 6', () {
      const ends =
          'NEH 7:73, NEH 8:19, JOB 38:38, JOB 39:38, JOB 40:28, JOB 41:25, '
          'HOS 1:12, HOS 2:22, JHN 1:52, ROM 7:26';
      const stored = {'HOS': org};
      expect(read('EXO 5:24, EXO 6:29, $ends', stored: stored), {
        greek: 'EXO 5, EXO 6, JOB 39, HOS 1, HOS 2, JHN 1, ROM 7',
        greekalt: 'NEH 7, NEH 8',
        vul: 'JOB 40, JOB 41',
      });
      // Глава обычной длины читается по схеме книги.
      expect(read('EXO 5:24, EXO 6:29, NEH 8:18, JHN 1:51'), {
        greek: 'EXO 5, EXO 6',
      });
      // У амхарского в Ин 1 тоже 52 стиха, а Исход обычный.
      expect(read('EXO 5:23, EXO 6:30, $ends', stored: stored), isEmpty);
      expect(read('JHN 1:52'), isEmpty);
      // NBG 1951; у греческой Септуагинты в главе тоже 72 стиха.
      expect(read('EXO 5:24, EXO 6:29, NEH 7:72'), {
        greek: 'EXO 5, EXO 6',
        org: 'NEH 7',
      });
      expect(read('EXO 5:23, EXO 6:30, NEH 7:72'), isEmpty);
    });

    test('OpenVertaling: the deuterocanon goes by Tobit 5 too', () {
      const other =
          'WIS 5:24, WIS 6:25, WIS 9:19, SIR 48:28, SIR 49:19, '
          'WIS 12:27, 1MA 12:54, 1MA 13:54, 2MA 12:46, 2MA 15:40, 1ES 4:63';
      const books = 'TOB JDT ESG WIS SIR BAR S3Y BEL 1MA 3MA 1ES 2ES MAN';
      const stored = {
        'TOB': rso, 'WIS': rso, 'SIR': rso, '2MA': rso, '3MA': rso, //
        '1ES': rso, '2ES': rso,
      };
      // Все главы таблиц `tool/dutch`, их длины называет сама схема.
      final own = [
        for (final code in books.split(' '))
          for (final MapEntry(:key, :value)
              in Versification.standard.lastVerses(dutch, n(code)).entries)
            '$code $key:$value',
      ];
      expect(own, hasLength(101));
      final ends = '$other, ${own.join(', ')}';
      final found = read('EXO 5:24, EXO 6:29, $ends', stored: stored);
      expect(found.keys, unorderedEquals([greek, dutch, vul, eng]));
      expect(
        sorted(found[dutch]!),
        sorted([for (final place in own) place.split(':').first].join(', ')),
      );
      expect(
        sorted(found[vul]!),
        sorted('WIS 5, WIS 9, SIR 48, SIR 49, 1MA 12, 1MA 13, 2MA 12, 2MA 15'),
      );
      expect(sorted(found[eng]!), sorted('WIS 6, WIS 12, 1ES 4'));
      // Без Товита 5 из 29 стихов — ни одной главы схемы `dutch`.
      final without = ends.replaceFirst('TOB 5:29', 'TOB 5:22');
      expect(
        read('EXO 5:24, EXO 6:29, $without', stored: stored)[dutch],
        isNull,
      );
      expect(read('EXO 5:23, EXO 6:30, $ends', stored: stored)[dutch], isNull);
    });

    test('Croatian: the title of a psalm in one verse', () {
      const ends = 'PSA 51:20, PSA 52:10, PSA 54:8';
      expect(read('$ends, PSA 60:13', other: org), {
        greek: 'PSA 51, PSA 52, PSA 54, PSA 60',
      });
      expect(read('$ends, PSA 60:13, TOB 13:18', other: org), {
        greek: 'PSA 51, PSA 52, PSA 54, PSA 60',
        greekalt: 'TOB 13',
      });
      expect(read('$ends, PSA 60:13, SIR 32:23, DAN 14:42', other: org), {
        lxx: 'DAN 14',
        greek: 'PSA 51, PSA 52, PSA 54, PSA 60',
        greekalt: 'SIR 32',
      });
      expect(read('$ends, PSA 60:14, TOB 13:18', other: org), isEmpty);
      expect(read('$ends, PSA 60:13'), isEmpty);
    });
  });

  // Все главы, о которых говорят правила изданий; длины у изданий разные, но
  // правило смотрит не на них.
  group('an edition of the Septuagint', () {
    const chapters =
        'GEN 22:24, GEN 37:36, GEN 43:34, EXO 25:40, EXO 28:39, EXO 35:35, '
        'LEV 6:23, LEV 7:38, LEV 8:36, NUM 27:23, DEU 24:22, JOS 19:51, '
        'JOS 20:9, 1KI 8:66, EZR 17:73, PSA 1:6, PSA 150:6, PRO 24:62, '
        'ISA 3:26, ISA 9:21, JER 25:19, JER 29:7, JER 30:11, JER 32:24, '
        'LAM 3:66, HOS 6:11, ZEC 3:10, TOB 4:21, PSA 12:6, TOB 13:18, '
        'SIR 22:27, SIR 31:26, '
        'SIR 32:20, SIR 33:12, SIR 34:31, SIR 35:24, SIR 36:31';

    Map<VerseScheme, String> edition(String own) {
      final found = read('$chapters, $sign, $own', other: org);

      return {
        for (final MapEntry(:key, :value) in found.entries)
          // Исход 37–39 — примета, их схемы проверяет другой тест.
          if (value.split(', ').where((c) => !sign.contains('$c:')).toList()
              case final rest when rest.isNotEmpty)
            key: rest.join(', '),
      };
    }

    test('LXX2012', () {
      expect(edition('1KI 7:51, JOS 9:33'), {
        greek: 'GEN 37, LEV 8, NUM 27',
        greekalt:
            'GEN 22, EXO 28, EXO 35, LEV 6, LEV 7, DEU 24, '
            'JOS 9, JOS 19, JOS 20, 1KI 8, PSA 1, PSA 12, PSA 150, ISA 3, '
            'JER 25, '
            'JER 29, JER 30, HOS 6, ZEC 3',
      });
    });

    test('LXX2012 before and after Genesis 37:1 got its number', () {
      const lxx2012 = '1KI 7:51, JOS 9:33';
      VerseRef genesis(int chapter, int verse) =>
          VerseRef(BookCatalog.numberOfCode('GEN')!, chapter, verse);
      VerseRef first(String end, VerseScheme scheme) {
        expect(edition('$lxx2012, $end')[scheme], contains('GEN 37'));

        return Versification.standard.toCanonical(genesis(37, 1), scheme);
      }

      // Слова об Иакове — 36:44, а 37:1 — это «1–2», родословие.
      expect(first('GEN 36:44', greekalt), genesis(37, 2));
      expect(first('GEN 36:43', greek), genesis(37, 1));
    });

    test('LXX2012: Isaiah 8 ends as in the Synodal', () {
      const lxx2012 = '1KI 7:51, JOS 9:33';
      expect(edition('$lxx2012, ISA 8:22')[rsc], 'ISA 8');
      expect(edition('$lxx2012, ISA 8:23')[rsc], isNull);
    });

    test('Brenton', () {
      const all =
          'LEV 8, NUM 27, JOS 9, JOS 19, 1KI 8, EZR 17, PRO 24, SIR 30, '
          'SIR 31, SIR 32, SIR 33, SIR 34, SIR 35, SIR 36';
      expect(
        sorted(edition('SIR 30:40, JOS 9:27')[greek]!),
        sorted('$all, LAM 3, TOB 4, TOB 13'),
      );
      expect(
        sorted(edition('SIR 30:40, JOS 9:27, PRO 30:33')[greek]!),
        sorted(all),
      );
    });

    test('the Greek one of the catalog', () {
      final found = edition('JOS 8:29, JOS 9:33');
      expect(found[lxx], 'JOS 9');
      expect(
        sorted(found[greek]!),
        sorted(
          'GEN 43, EXO 25, EXO 28, EXO 35, NUM 27, JOS 19, 1KI 8, ISA 9, '
          'JER 25, JER 29, JER 30, JER 32',
        ),
      );
    });

    test('chapters of Sirach the English count fits', () {
      expect(
        edition(
          'SIR 30:40, JOS 9:27, SIR 17:32, SIR 23:27, SIR 28:26, SIR 29:28, '
          'SIR 43:33, SIR 47:25',
        )[eng],
        'SIR 17, SIR 23, SIR 28, SIR 29, SIR 43, SIR 47',
      );
      // Конец KJV 41:23–24 стоит у LXX2012 в 42:1.
      expect(
        edition('1KI 7:51, JOS 9:33, SIR 41:22, SIR 42:25')[greek],
        contains('SIR 42'),
      );
      expect(
        edition('1KI 7:51, JOS 9:33, SIR 41:24, SIR 42:25')[greek],
        isNot(contains('SIR 42')),
      );
      expect(
        edition('JOS 8:29, JOS 9:33, SIR 17:32, SIR 28:26, SIR 29:28')[engalt],
        'SIR 17, SIR 28, SIR 29',
      );
      // Русская Септуагинта: глава 20 делится, как у Брентона.
      const russian = 'EXO 36:38, JOS 24:34';
      expect(edition('$russian, SIR 20:31')[lxx], contains('SIR 20'));
      expect(edition('$russian, SIR 20:32')[lxx], isNot(contains('SIR 20')));
    });

    test('chapters that do not begin with their first verse', () {
      // Притч 31 у Брентона — с десятого стиха, Аггей 2 у LXX2012 — со второго.
      const brenton = 'SIR 30:40, JOS 9:27, PRO 31:31';
      expect(edition('$brenton, PRO 30:14')[greek], contains('PRO 31'));
      expect(edition('$brenton, PRO 30:33')[greek], isNot(contains('PRO 31')));
      expect(edition('$brenton, PRO 30:33')[engalt], contains('PRO 31'));
      const lxx2012 = '1KI 7:51, JOS 9:33';
      expect(edition('$lxx2012, HAG 2:24')[greek], contains('HAG 2'));
      expect(edition('$lxx2012, HAG 2:23')[greek], isNot(contains('HAG 2')));
    });

    test('Bel in a book of its own', () {
      expect(edition('JOS 8:29, JOS 9:33, BEL 1:42')[rsc], 'BEL 1');
    });

    test('Psalm 12 with the title in its first verse', () {
      const own = 'SIR 30:40, JOS 9:27';
      for (final proverbs in const ['', ', PRO 30:33']) {
        expect(edition('$own$proverbs')[greekalt], 'PSA 12, SIR 22');
      }
      expect(edition('$own, PRO 30:1')[greekalt], 'SIR 22');
    });

    test('Vinokurov: only Joshua 9 and Sirach 43', () {
      const ends = 'EXO 36:38, JOS 9:27, JOS 24:34';
      expect(edition('$ends, SIR 43:35'), {greek: 'EXO 36, JOS 9, SIR 43'});
      expect(edition('$ends, SIR 43:36'), {greek: 'EXO 36, JOS 9'});
    });

    test('Vinokurov: Proverbs 18 has the verse of the Greek text', () {
      const ends = 'EXO 36:38, JOS 9:27, JOS 24:34';
      expect(edition('$ends, PRO 18:22')[lxx], 'PRO 18');
      expect(edition('$ends, PRO 18:24')[lxx], isNull);
    });

    test('Vinokurov: the last verse of Isaiah 8 is its own', () {
      const ends = 'EXO 36:38, JOS 9:27, JOS 24:34';
      expect(edition('$ends, ISA 8:23, ISA 9:21')[greekalt], 'ISA 8');
      // Без лишнего стиха и с еврейским счётом глава считает, как книга.
      expect(edition('$ends, ISA 8:22, ISA 9:21')[greekalt], isNull);
      expect(edition('$ends, ISA 8:23, ISA 9:20')[greekalt], isNull);
    });

    test('its chapters stand in the tables they are given', () {
      for (final own in const [
        '1KI 7:51, JOS 9:33',
        'SIR 30:40, JOS 9:27',
        'JOS 8:29, JOS 9:33',
        'EXO 36:38, JOS 9:27, JOS 24:34, SIR 43:35, ISA 8:23, ISA 9:21',
      ]) {
        for (final MapEntry(key: scheme, :value) in edition(own).entries) {
          for (final place in value.split(', ')) {
            final [code, chapter] = place.split(' ');
            expect(
              Versification.standard.lastVerses(scheme, n(code)),
              contains(int.parse(chapter)),
              reason: '$own: $place, $scheme',
            );
          }
        }
      }
    });

    test('an unknown one keeps its chapters', () {
      expect(edition('JOS 9:27'), isEmpty);
    });

    test('no sign of the Septuagint — no edition', () {
      expect(read('$chapters, SIR 30:40, JOS 9:27'), isEmpty);
    });
  });

  // У файла схемы Нав 9 кончается стихом 27, а Ис 45 — стихом 25.
  test('a chapter of its own table has the length of that table', () {
    final vs = Versification.standard;
    expect(vs.lastVerses(lxx, n('JOS'))[9], 33);
    expect(vs.lastVerses(vul, n('ISA'))[45], 26);
    expect(vs.lastVerses(vul, n('ISA'))[44], 28);
    // Схему модуля выбирают по-прежнему — по длинам файла.
    final latin = vs.detect(
      {
        n('ISA'): {45: 25},
        n('1TH'): {4: 18},
      },
      russianFlag: false,
      preferred: vul,
    );
    expect(latin.of(n('1TH')), eng);
  });

  test('the additions of Esther open in their own book, if there is one', () {
    final vs = Versification.standard;
    final esther = {for (var c = 10; c <= 16; c++) c: vul};
    final own = VerseRef(n('ESG'), 15, 1);
    final inEsther = BookSchemes(
      schemes: {n('EST'): eng},
      chapters: {n('EST'): esther},
    );
    final both = BookSchemes(
      schemes: {n('EST'): eng, n('ESG'): eng},
      chapters: {n('EST'): esther},
    );
    expect(vs.fromCanonicalIn(own, inEsther), VerseRef(n('EST'), 15, 4));
    expect(vs.fromCanonicalIn(own, both), own);
  });

  test('Nehemiah opens in the book of Ezra that holds it', () {
    // Брентон: Неемия — главы 11–23 Ездры, а глава 17 — своего счёта.
    final vs = Versification.standard;
    final brenton = BookSchemes(
      schemes: {n('EZR'): lxx},
      chapters: {
        n('EZR'): {17: greek},
      },
    );
    for (final (chapter, verse, there) in const [
      (1, 1, 11),
      (7, 1, 17),
      (7, 73, 17),
      (8, 1, 18),
      (13, 31, 23),
    ]) {
      final canonical = VerseRef(n('NEH'), chapter, verse);
      final place = VerseRef(n('EZR'), there, verse);
      expect(vs.fromCanonicalIn(canonical, brenton), place);
      expect(vs.toCanonicalIn(place, brenton), canonical);
    }
    expect(
      vs.fromCanonicalIn(VerseRef(n('EZR'), 2, 70), brenton),
      VerseRef(n('EZR'), 2, 70),
    );
    // У Библии с одной Ездрой Неемии нет, а с обеими книгами она — своя.
    final ezra = BookSchemes(schemes: {n('EZR'): eng});
    final both = BookSchemes(schemes: {n('EZR'): lxx, n('NEH'): eng});
    final verse = VerseRef(n('NEH'), 7, 73);
    expect(vs.fromCanonicalIn(verse, ezra), verse);
    expect(vs.fromCanonicalIn(verse, both), verse);
  });

  test('Nehemiah opens in an Ezra whose chapters 11-23 are lent', () {
    // Сборник: Ездра 1–10 из KJV, 11–23 — из Брентона. Неемия в нём там же,
    // где у самого Брентона.
    final vs = Versification.standard;
    final brenton = BookSchemes(
      schemes: {n('EZR'): lxx},
      chapters: {
        n('EZR'): {17: greek},
      },
    );
    final stack = BookSchemes(
      schemes: {n('EZR'): eng},
      chapters: {
        n('EZR'): {
          for (var chapter = 11; chapter <= 23; chapter++)
            chapter: chapter == 17 ? greek : lxx,
        },
      },
    );
    for (var chapter = 1; chapter <= 13; chapter++) {
      final last = vs.lastVerses(eng, n('NEH'))[chapter]!;
      for (var verse = 1; verse <= last; verse++) {
        final nehemiah = VerseRef(n('NEH'), chapter, verse);
        final place = vs.fromCanonicalIn(nehemiah, stack);
        expect(place.book, n('EZR'), reason: '$nehemiah');
        expect(place, vs.fromCanonicalIn(nehemiah, brenton));
        expect(
          vs.toCanonicalIn(place, stack),
          vs.toCanonicalIn(place, brenton),
        );
      }
    }
    final ezra = VerseRef(n('EZR'), 10, 44);
    expect(vs.fromCanonicalIn(ezra, stack), ezra);
    // Глав Неемии не дал никто, кроме семнадцатой: прочих в книге нет.
    final one = BookSchemes(
      schemes: {n('EZR'): eng},
      chapters: {
        n('EZR'): {17: greek},
      },
    );
    final first = VerseRef(n('NEH'), 1, 1);
    expect(vs.fromCanonicalIn(first, one), first);
    // Дали только двенадцатую: схема у неё та же, что у прочих глав Неемии,
    // но место — лишь у второй главы.
    final twelfth = BookSchemes(
      schemes: {n('EZR'): eng},
      chapters: {
        n('EZR'): {12: lxx},
      },
    );
    expect(vs.bookOf(first, twelfth), n('NEH'));
    expect(vs.bookOf(VerseRef(n('NEH'), 2, 1), twelfth), n('EZR'));
    // Ездра без глав Неемии вовсе.
    final alone = BookSchemes(schemes: {n('EZR'): eng});
    expect(vs.bookOf(first, alone), n('NEH'));
  });

  test('a verse Brenton leaves out of Nehemiah is the end of its chapter', () {
    // Неем 4:6 — стих 38 главы, в которой у Брентона их 37.
    final vs = Versification.standard;
    final left = VerseRef(n('NEH'), 4, 6);
    for (final own in const [eng, rso, rsc, vul, org, lxx]) {
      final stack = BookSchemes(
        schemes: {n('EZR'): own},
        chapters: {
          n('EZR'): {
            for (var chapter = 11; chapter <= 23; chapter++)
              chapter: chapter == 17 ? greek : lxx,
          },
        },
        lastVerses: {
          n('EZR'): {...vs.lastVerses(lxx, n('EZR')), 13: 37},
        },
      );
      expect(vs.bookOf(left, stack), n('EZR'), reason: '$own');
      expect(
        vs.fromCanonicalIn(left, stack),
        VerseRef(n('EZR'), 13, 38),
        reason: '$own',
      );
    }
  });

  test('a Greek Ezra of ten chapters has no Nehemiah', () {
    final vs = Versification.standard;
    final short = BookSchemes(
      schemes: {n('EZR'): lxx},
      lastVerses: {
        n('EZR'): {for (var chapter = 1; chapter <= 10; chapter++) chapter: 10},
      },
    );
    final first = VerseRef(n('NEH'), 1, 1);
    expect(vs.bookOf(first, short), n('NEH'));
    expect(vs.fromCanonicalIn(first, short), first);
  });

  test('version 0.31 found the Letter of Jeremiah without Baruch', () {
    final letter = BookSchemes(schemes: {n('LJE'): eng});
    final place = VerseRef(n('BAR'), 6, 5);
    for (final vs in [Versification.former, Versification.standard]) {
      expect(vs.bookOf(place, letter), n('LJE'));
      expect(vs.fromCanonicalIn(place, letter), VerseRef(n('LJE'), 1, 5));
    }
  });

  test('version 0.31 did not look for a book inside another', () {
    final brenton = BookSchemes(schemes: {n('EZR'): lxx});
    final douay = BookSchemes(schemes: {n('EST'): vul});
    for (final (place, schemes) in [
      (VerseRef(n('NEH'), 7, 73), brenton),
      (VerseRef(n('ESG'), 15, 1), douay),
    ]) {
      expect(Versification.former.bookOf(place, schemes), place.book);
      expect(Versification.standard.bookOf(place, schemes), isNot(place.book));
    }
  });

  test('the chapter of Esther a verse leads to says where it opens', () {
    // Сборник: десять глав из одного перевода, 11–16 — из Douay-Rheims.
    final vs = Versification.standard;
    final stack = BookSchemes(
      schemes: {n('EST'): eng},
      chapters: {
        n('EST'): {for (var c = 11; c <= 16; c++) c: vul},
      },
    );
    VerseRef there(int chapter, int verse) =>
        vs.fromCanonicalIn(VerseRef(n('ESG'), chapter, verse), stack);
    expect(there(15, 1), VerseRef(n('EST'), 15, 4));
    expect(there(16, 0), VerseRef(n('EST'), 16, 0));
    // 10:4 в сборнике нет.
    expect(there(10, 4), VerseRef(n('ESG'), 10, 4));
    expect(Versification.isRenumbered(VerseRef(n('BEL'), 1, 1)), isTrue);
  });

  VerseRef at(String place) {
    final [code, numbers] = place.split(' ');
    final [chapter, verse] = numbers.split(':').map(int.parse).toList();

    return VerseRef(n(code), chapter, verse);
  }

  test(
    'the deuterocanon of the Dutch and of Crampon opens on the same text',
    () {
      final vs = Versification.standard;

      // Стих издания, схема его главы и стих KJV (в 3 Макк — WEB) с тем же
      // текстом; [file] — схема книги в файле.
      for (final (file, own, scheme, common) in const [
        // OpenVertaling и OpenWoord.
        (rso, 'TOB 5:9', dutch, 'TOB 5:6'),
        (rso, 'TOB 14:17', dutch, 'TOB 14:15'),
        (eng, 'JDT 8:28', dutch, 'JDT 8:33'),
        (rso, 'SIR 2:9', dutch, 'SIR 2:7'),
        (rso, 'SIR 20:7', dutch, 'SIR 20:3'),
        (rso, 'SIR 36:10', vul, 'SIR 36:8'),
        (rso, 'WIS 5:24', vul, 'WIS 5:23'),
        (eng, 'BAR 6:10', dutch, 'BAR 6:11'),
        (eng, 'ESG 11:3', dutch, 'ESG 11:4'),
        (eng, 'ESG 15:9', dutch, 'ESG 15:11'),
        (eng, 'MAN 1:12', dutch, 'MAN 1:13'),
        (lxx, 'S3Y 1:59', dutch, 'S3Y 1:36'),
        (eng, 'BEL 1:5', dutch, 'BEL 1:6'),
        (rso, '1ES 8:50', dutch, '1ES 8:49'),
        (eng, '1MA 1:30', dutch, '1MA 1:29'),
        (rso, '3MA 7:17', dutch, '3MA 7:20'),
        // Crampon.
        (eng, 'SIR 3:20', greek, 'SIR 3:21'),
        (eng, 'SIR 19:18', greek, 'SIR 19:20'),
        (eng, 'SIR 33:29', greekalt, 'SIR 33:30'),
        (rso, 'DAN 14:20', greekalt, 'BEL 1:21'),
        (org, 'TOB 5:22', greekalt, 'TOB 5:21'),
        (org, 'TOB 6:1', greekalt, 'TOB 5:22'),
        (org, 'TOB 14:8', greekalt, 'TOB 14:9'),
        // Библия 1939 года.
        (org, 'SIR 22:9', greekalt, 'SIR 22:7'),
        (org, 'SIR 41:22', engalt, 'SIR 41:21'),
        (eng, 'BAR 6:50', engalt, 'BAR 6:49'),
        (eng, '2MA 8:33', engalt, '2MA 8:30'),
        (eng, 'BAR 6:16', engalt, 'BAR 6:17'),
        (org, 'SIR 12:18', engalt, 'SIR 12:17'),
        (org, 'SIR 47:25', engalt, 'SIR 47:24'),
        (eng, 'DAN 14:40', engalt2, 'BEL 1:41'),
      ]) {
        final verse = at(own);
        final schemes = BookSchemes(
          schemes: {verse.book: file},
          chapters: {
            verse.book: {verse.chapter: scheme},
          },
        );
        expect(vs.toCanonicalIn(verse, schemes), at(common), reason: own);
        expect(
          vs.fromCanonical(at(common), scheme, within: verse.book),
          verse,
          reason: common,
        );
        expect(vs.versesIn(verse, scheme, eng), contains(at(common)));
        expect(vs.versesIn(at(common), eng, scheme), contains(verse));
        expect(Versification.isRenumbered(verse), isTrue, reason: own);
      }
    },
  );

  test('a verse opens where its text is: the Dutch of 1939 and Crampon', () {
    final vs = Versification.standard;
    for (final (scheme, common, own) in [
      // Библия 1939 года: текст стоит в соседнем стихе.
      (engalt, 'TOB 7:4', 'TOB 7:4'),
      (engalt, 'TOB 7:7', 'TOB 7:7'),
      (engalt, 'TOB 7:18', 'TOB 7:20'),
      (engalt, 'WIS 16:17', 'WIS 16:16'),
      (engalt, 'SIR 12:16', 'SIR 12:16'),
      (engalt, 'SIR 12:17', 'SIR 12:18'),
      (engalt, 'SIR 45:21', 'SIR 45:20'),
      (engalt, 'SIR 47:23', 'SIR 47:23'),
      (engalt, 'SIR 47:24', 'SIR 47:25'),
      (engalt, 'BAR 6:16', 'BAR 6:15'),
      (engalt, 'BAR 6:17', 'BAR 6:16'),
      (engalt2, 'BEL 1:42', 'DAN 14:40'),
      // Crampon.
      (greek, 'SIR 10:19', 'SIR 10:19'),
      (greek, 'SIR 10:20', 'SIR 10:20'),
      (greek, 'SIR 13:22', 'SIR 13:21'),
      (greek, 'SIR 13:23', 'SIR 13:22'),
      (greek, 'SIR 17:9', 'SIR 17:8'),
      (greek, 'SIR 20:3', 'SIR 20:3'),
      (greek, 'SIR 20:4', 'SIR 20:3'),
      (greek, 'SIR 20:20', 'SIR 20:19'),
      (greek, 'SIR 22:18', 'SIR 22:16'),
    ]) {
      final verse = at(own);
      expect(
        vs.fromCanonical(at(common), scheme, within: verse.book),
        verse,
        reason: '$common, ${scheme.name}',
      );
    }
    // И обратно: по первому из мест стиха.
    for (final (scheme, own, common) in [
      (engalt, 'TOB 7:5', 'TOB 7:5'),
      (engalt, 'SIR 12:17', 'SIR 12:16'),
      (engalt, 'SIR 47:24', 'SIR 47:23'),
      (engalt, 'BAR 6:17', 'BAR 6:17'),
      (greek, 'SIR 13:21', 'SIR 13:22'),
      (greek, 'SIR 20:3', 'SIR 20:4'),
      (greek, 'SIR 20:18', 'SIR 20:19'),
    ]) {
      expect(vs.toCanonical(at(own), scheme), at(common), reason: own);
    }
  });

  test('the Prayer of Manasseh of the Dutch meets the one in 2 Chronicles', () {
    final vs = Versification.standard;
    final chronicles = n('2CH');
    final prayer = n('MAN');
    // Нидерландский шестой стих — шестой и седьмой KJV.
    for (final (verse, links) in [
      (6, [4, 5]),
      (12, [11]),
    ]) {
      final there = vs.versesIn(
        VerseRef(prayer, 1, verse),
        dutch,
        rso,
        toManasseh: ManassehHome.chronicles37,
      );
      expect(there.map((ref) => (ref.book, ref.chapter)).toSet(), {
        (chronicles, 37),
      });
      expect(there.map((ref) => ref.verse), links);
      for (final ref in there) {
        expect(
          vs.versesIn(ref, rso, dutch, manasseh: ManassehHome.chronicles37),
          contains(VerseRef(prayer, 1, verse)),
        );
      }
    }
  });

  test('verses open on the same text', () {
    final vs = Versification.standard;
    for (final (code, scheme, chapter, verse, toChapter, to) in const [
      ('NUM', greek, 27, 4, 27, 5),
      ('PSA', greekalt, 12, 1, 13, 1),
      ('PSA', greekalt, 12, 6, 13, 6),
      ('SIR', greek, 43, 33, 43, 31),
      ('SIR', greek, 43, 35, 43, 33),
      ('TOB', greekalt, 13, 9, 13, 7),
      ('TOB', greekalt, 13, 13, 13, 11),
    ]) {
      final own = VerseRef(n(code), chapter, verse);
      final common = VerseRef(n(code), toChapter, to);
      expect(vs.toCanonical(own, scheme), common, reason: '$own');
      expect(vs.fromCanonical(common, scheme), own, reason: '$common');
    }
  });

  test(
    'the chapters of the Dutch count and of Crampon open on the same text',
    () {
      final vs = Versification.standard;
      final dutch = BookSchemes(
        schemes: {
          for (final code in const ['EXO', 'NEH', 'JOB', 'JHN', 'ROM'])
            n(code): eng,
          n('HOS'): org,
        },
        chapters: {
          n('EXO'): {5: greek, 6: greek},
          n('NEH'): {7: greekalt, 8: greekalt},
          n('JOB'): {39: greek, 40: vul, 41: vul},
          n('HOS'): {1: greek, 2: greek},
          n('JHN'): {1: greek},
          n('ROM'): {7: greek},
        },
      );
      final crampon = BookSchemes(
        schemes: {n('DEU'): org, n('PSA'): org},
        chapters: {
          n('DEU'): {5: greek},
          n('PSA'): {101: greek},
        },
      );
      VerseRef at(String place) {
        final [code, numbers] = place.split(' ');
        final [chapter, verse] = numbers.split(':').map(int.parse).toList();

        return VerseRef(n(code), chapter, verse);
      }

      // Стих издания и стих KJV с тем же текстом.
      for (final (schemes, own, common) in [
        (dutch, 'EXO 5:23', 'EXO 5:23'),
        (dutch, 'EXO 5:24', 'EXO 6:1'),
        (dutch, 'EXO 6:1', 'EXO 6:2'),
        (dutch, 'EXO 6:29', 'EXO 6:30'),
        (dutch, 'NEH 7:73', 'NEH 7:73'),
        (dutch, 'NEH 8:2', 'NEH 8:1'),
        (dutch, 'NEH 8:19', 'NEH 8:18'),
        (dutch, 'JOB 38:38', 'JOB 38:38'),
        (dutch, 'JOB 39:1', 'JOB 38:39'),
        (dutch, 'JOB 39:4', 'JOB 39:1'),
        (dutch, 'JOB 39:33', 'JOB 39:30'),
        (dutch, 'JOB 39:38', 'JOB 40:5'),
        (dutch, 'JOB 40:1', 'JOB 40:6'),
        (dutch, 'JOB 40:20', 'JOB 41:1'),
        (dutch, 'JOB 40:28', 'JOB 41:9'),
        (dutch, 'JOB 41:1', 'JOB 41:10'),
        (dutch, 'JOB 41:25', 'JOB 41:34'),
        (dutch, 'HOS 1:11', 'HOS 1:11'),
        (dutch, 'HOS 1:12', 'HOS 2:1'),
        (dutch, 'HOS 2:22', 'HOS 2:23'),
        (dutch, 'JHN 1:38', 'JHN 1:38'),
        (dutch, 'JHN 1:40', 'JHN 1:39'),
        (dutch, 'JHN 1:52', 'JHN 1:51'),
        (dutch, 'ROM 7:25', 'ROM 7:25'),
        (crampon, 'DEU 5:16', 'DEU 5:16'),
        (crampon, 'DEU 5:17', 'DEU 5:17'),
        (crampon, 'DEU 5:18', 'DEU 5:21'),
        (crampon, 'DEU 5:30', 'DEU 5:33'),
        (crampon, 'PSA 101:1', 'PSA 101:0'),
        (crampon, 'PSA 101:2', 'PSA 101:1'),
        (crampon, 'PSA 101:9', 'PSA 101:8'),
      ]) {
        expect(vs.toCanonicalIn(at(own), schemes), at(common), reason: own);
        expect(
          vs.fromCanonicalIn(at(common), schemes),
          at(own),
          reason: common,
        );
        expect(
          Versification.isRenumbered(at(own)),
          own != 'JOB 38:38',
          reason: own,
        );
      }

      // Стих, разделённый надвое, и четыре заповеди одним стихом.
      for (final (scheme, own, common) in const [
        (greek, 'JHN 1:39', 'JHN 1:38'),
        (greek, 'ROM 7:26', 'ROM 7:25'),
        (greekalt, 'NEH 8:1', 'NEH 7:73'),
        (greek, 'DEU 5:17', 'DEU 5:18'),
        (greek, 'DEU 5:17', 'DEU 5:19'),
        (greek, 'DEU 5:17', 'DEU 5:20'),
      ]) {
        expect(vs.versesIn(at(own), scheme, eng), contains(at(common)));
        expect(vs.versesIn(at(common), eng, scheme), contains(at(own)));
      }
    },
  );

  test('Croatian psalms open on the same verse', () {
    final vs = Versification.standard;
    final psalm = VerseRef(n('PSA'), 51, 2);
    expect(vs.toCanonical(psalm, greek), VerseRef(n('PSA'), 51, 1));
    expect(vs.fromCanonical(VerseRef(n('PSA'), 51, 1), greek), psalm);
  });

  // Одна схема держит и книгу, и главу Даниила — у разных изданий: Вил
  // меланезийского и хули и Дан 14 Библии 1939 года — оба `engalt`.
  test('a book of its own opens in it, not in a chapter of Daniel', () {
    final vs = Versification.standard;
    final daniel = BookCatalog.numberOfCode('DAN')!;
    final checked = <String>{};
    for (final scheme in VerseScheme.values.where((s) => !s.inFiles)) {
      for (final code in ['S3Y', 'BEL']) {
        final book = BookCatalog.numberOfCode(code)!;
        final own = vs.lastVerses(scheme, book);
        if (own.isEmpty || vs.lastVerses(scheme, daniel).isEmpty) {
          continue;
        }
        checked.add('${scheme.name} $code');
        for (var verse = 1; verse <= own[1]!; verse++) {
          final place = vs.fromCanonical(VerseRef(book, 1, verse), scheme);
          expect(place.book, book, reason: '${scheme.name} $code 1:$verse');
        }
      }
    }
    expect(checked, containsAll(['engalt BEL', 'engalt S3Y', 'greek S3Y']));

    final bel = BookCatalog.numberOfCode('BEL')!;
    for (final (verse, own, chapter, inside) in const [
      (0, 0, 14, 0),
      (1, 1, 14, 1),
      (2, 2, 14, 2),
      (12, 11, 14, 12),
    ]) {
      final place = VerseRef(bel, 1, verse);
      expect(vs.fromCanonical(place, engalt), VerseRef(bel, 1, own));
      expect(
        vs.fromCanonical(place, engalt, within: daniel),
        VerseRef(daniel, chapter, inside),
      );
    }
  });
}

List<String> sorted(String chapters) => chapters.split(', ')..sort();

VerseScheme schemeOf(String name) => VerseScheme.values.byName(name);
