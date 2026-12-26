import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

// Пары стихов, прочитанные в самих изданиях: стих издания и стих KJV с теми
// же словами. Прочие тесты сверяют код с его таблицами, а сбой на стих в самой
// таблице видно только по тексту (задача #58 трекера HisBible).
//
// Строка: стих издания, знак, стих KJV. `=` — стих ведёт туда и обратно,
// `>` — из издания в KJV, `<` — из KJV в издание.

const org = VerseScheme.org;
const eng = VerseScheme.eng;
const lxx = VerseScheme.lxx;
const rso = VerseScheme.rso;
const vul = VerseScheme.vul;

/// Издание: приметы, по которым чтение ставит главам схемы, и его пары.
typedef Edition = ({
  VerseScheme other,
  Map<String, VerseScheme> stored,
  String ends,
  String pairs,
});

const editions = <String, Edition>{
  'the Vulgate': (
    other: vul,
    stored: {},
    ends: 'NUM 27:23, TOB 14:17, JDT 5:29, SIR 50:31',
    pairs: '''
NUM 27:3 = NUM 27:3
NUM 27:3 < NUM 27:4
NUM 27:4 = NUM 27:5
NUM 27:6 = NUM 27:7
NUM 27:7 = NUM 27:8
NUM 27:8 > NUM 27:8
NUM 27:9 = NUM 27:9
TOB 14:11 < TOB 14:11
JDT 5:17 > JDT 5:17
JDT 5:18 > JDT 5:18
SIR 50:11 < SIR 50:11
''',
  ),
  'Crampon': (
    other: eng,
    stored: {'DAN': org, 'TOB': org},
    ends:
        'TOB 9:6, TOB 14:15, SIR 10:30, SIR 13:25, SIR 20:30, SIR 24:32, '
        'SIR 25:25, SIR 32:23, SIR 35:26, SIR 36:28, '
        'DAN 14:42',
    pairs: '''
TOB 9:4 = TOB 9:4
TOB 9:5 = TOB 9:5
TOB 9:5 < TOB 9:3
TOB 14:8 = TOB 14:9
TOB 14:9 = TOB 14:8
SIR 10:20 = SIR 10:20
SIR 10:20 < SIR 10:21
SIR 10:21 = SIR 10:22
SIR 13:21 = SIR 13:22
SIR 13:22 = SIR 13:23
SIR 20:2 = SIR 20:2
SIR 20:3 = SIR 20:4
SIR 20:3 < SIR 20:3
SIR 20:18 = SIR 20:19
SIR 20:21 = SIR 20:22
SIR 24:17 = SIR 24:17
SIR 24:17 < SIR 24:18
SIR 24:18 = SIR 24:19
SIR 25:11 < SIR 25:12
SIR 25:12 = SIR 25:13
SIR 32:21 = SIR 32:21
SIR 32:21 < SIR 32:22
SIR 32:22 = SIR 32:23
''',
  ),
  'the Greek one of the catalog': (
    other: lxx,
    stored: {'BEL': eng},
    ends:
        'EXO 37:21, EXO 38:27, EXO 39:23, JOS 8:29, JOS 9:33, 1SA 21:15, '
        'PRO 24:34, PRO 29:31, SIR 41:27, BEL 1:42',
    pairs: '''
1SA 21:1 > 1SA 20:42
1SA 21:2 = 1SA 21:1
1SA 21:3 = 1SA 21:2
1SA 21:3 < 1SA 21:3
1SA 21:4 = 1SA 21:4
PRO 24:22 = PRO 24:22
PRO 24:22 < PRO 30:14
PRO 24:34 = PRO 24:34
PRO 24:34 < PRO 30:15
PRO 24:34 < PRO 31:9
PRO 29:27 < PRO 31:10
PRO 29:28 = PRO 31:26
PRO 29:28 < PRO 31:28
PRO 29:31 = PRO 31:31
SIR 41:4 = SIR 41:4
SIR 41:27 = SIR 41:24
BEL 1:11 = BEL 1:11
BEL 1:11 < BEL 1:12
BEL 1:12 = BEL 1:13
BEL 1:13 = BEL 1:14
BEL 1:15 = BEL 1:15
''',
  ),
  'the Greek one of Brenton': (
    other: lxx,
    stored: {},
    ends: 'SIR 41:24',
    pairs: '''
SIR 41:3 = SIR 41:3
SIR 41:4 = SIR 41:4
SIR 41:24 = SIR 41:24
''',
  ),
  'Croatian': (
    other: org,
    stored: {},
    ends:
        'PSA 51:20, PSA 52:10, PSA 54:8, PSA 60:13, DAN 13:64, DAN 14:42, '
        'SIR 41:27',
    pairs: '''
DAN 14:8 = BEL 1:8
DAN 14:8 < BEL 1:9
DAN 14:9 = BEL 1:10
DAN 14:10 > BEL 1:10
DAN 14:11 = BEL 1:11
DAN 14:11 < BEL 1:12
DAN 14:12 = BEL 1:13
DAN 14:13 = BEL 1:14
DAN 14:14 > BEL 1:14
DAN 14:15 = BEL 1:15
SIR 41:4 = SIR 41:4
SIR 41:21 = SIR 41:20
''',
  ),
  'Shi': (
    other: org,
    stored: {'TOB': rso},
    ends:
        'TOB 9:6, TOB 11:18, TOB 14:15, MAL 3:24, DAN 13:64, DAN 14:41, '
        'SIR 41:27',
    pairs: '''
TOB 9:5 = TOB 9:5
TOB 14:8 = TOB 14:9
DAN 14:6 = BEL 1:7
DAN 14:7 = BEL 1:8
DAN 14:7 < BEL 1:9
DAN 14:8 = BEL 1:10
DAN 14:9 = BEL 1:11
DAN 14:10 = BEL 1:12
DAN 14:11 = BEL 1:13
DAN 14:12 = BEL 1:14
DAN 14:13 > BEL 1:14
DAN 14:14 = BEL 1:15
''',
  ),
  'Huli': (
    other: org,
    stored: {'TOB': eng},
    ends: 'TOB 5:21, TOB 9:6, TOB 11:18, SIR 23:27, SIR 33:32',
    pairs: '''
TOB 5:21 < TOB 5:22
TOB 9:3 = TOB 9:4
TOB 9:4 < TOB 9:3
TOB 11:13 = TOB 11:13
TOB 11:14 > TOB 11:13
TOB 11:14 < TOB 11:14
TOB 11:18 = TOB 11:18
SIR 33:18 = SIR 33:18
SIR 33:19 = SIR 33:19
SIR 33:21 = SIR 33:20
SIR 33:22 = SIR 33:21
SIR 33:23 = SIR 33:22
SIR 33:23 < SIR 33:23
SIR 33:24 = SIR 33:24
SIR 33:31 = SIR 33:31
SIR 33:32 > SIR 33:31
''',
  ),
  'Wycliffe': (
    other: eng,
    stored: {'TOB': vul},
    ends: 'S3Y 1:68, TOB 7:19',
    pairs: '''
S3Y 1:31 = S3Y 1:31
S3Y 1:32 = S3Y 1:33
S3Y 1:33 = S3Y 1:32
S3Y 1:36 = S3Y 1:37
S3Y 1:47 = S3Y 1:49
S3Y 1:49 = S3Y 1:47
S3Y 1:51 = S3Y 1:51
''',
  ),
};

VerseRef _place(String text) {
  final [code, numbers] = text.split(' ');
  final [chapter, verse] = numbers.split(':').map(int.parse).toList();

  return VerseRef(BookCatalog.numberOfCode(code)!, chapter, verse);
}

void main() {
  final vs = Versification.standard;

  for (final MapEntry(key: name, value: edition) in editions.entries) {
    test('$name opens on the verse with the same words', () {
      final lasts = <int, Map<int, int>>{};
      for (final end in edition.ends.split(', ')) {
        final place = _place(end);
        (lasts[place.book] ??= {})[place.chapter] = place.verse;
      }
      final stored = {
        for (final book in lasts.keys)
          book: edition.stored[BookCatalog.codeOf(book)] ?? edition.other,
      };
      final schemes = BookSchemes(
        schemes: stored,
        chapters: readingChapterSchemes(BookSchemes(schemes: stored), lasts),
        lastVerses: lasts,
      );
      for (final line in edition.pairs.trim().split('\n')) {
        final [code, numbers, sign, commonCode, common] = line.split(' ');
        final own = _place('$code $numbers');
        final kjv = _place('$commonCode $common');
        if (sign != '<') {
          expect(vs.toCanonicalIn(own, schemes), kjv, reason: line);
        }
        if (sign != '>') {
          // Вила в Данииле ищут по схеме его главы: книги у издания нет.
          final there = own.book == kjv.book || lasts.containsKey(kjv.book)
              ? vs.fromCanonicalIn(kjv, schemes)
              : vs.fromCanonical(
                  kjv,
                  schemes.ofChapter(own.book, own.chapter),
                  within: own.book,
                );
          expect(there, own, reason: line);
        }
      }
    });
  }
}
