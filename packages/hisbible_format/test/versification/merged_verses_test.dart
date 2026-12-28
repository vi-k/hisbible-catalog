import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

/// Книги еврейского канона и Нового Завета, коды SIL.
const String canon =
    'GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB '
    'PSA PRO ECC SNG ISA JER LAM EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP '
    'HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI '
    '2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV';

/// Стихи канонических книг, которые делят текст больше чем с одним стихом
/// `eng`. Каждая строка прочитана рядом с KJV: `vul` — по Климентовой
/// Вульгате, `lxx` и `greek` — по Брентону, `rso` и `rsc` — по Синодальному.
/// Новая строка здесь — повод прочесть оба стиха, а не переписать эталон.
const Map<VerseScheme, String> mergedVerses = {
  VerseScheme.eng: '',
  VerseScheme.org: '''
NEH 7:67 = NEH 7:67, NEH 7:68
PSA 13:6 = PSA 13:5, PSA 13:6
ISA 63:19 = ISA 63:19, ISA 64:1
ACT 19:40 = ACT 19:40, ACT 19:41
2CO 13:12 = 2CO 13:12, 2CO 13:13
''',
  VerseScheme.rso: '''
LEV 14:55 = LEV 14:55, LEV 14:56
JOS 5:15 = JOS 5:15, JOS 5:16
2CH 37:2 = MAN 1:2, MAN 1:3, MAN 1:4, MAN 1:5
2CH 37:6 = MAN 1:7, MAN 1:8
2CH 37:7 = MAN 1:8, MAN 1:9
2CH 37:8 = MAN 1:9, MAN 1:10
2CH 37:10 = MAN 1:10, MAN 1:11
2CH 37:11 = MAN 1:12, MAN 1:13, MAN 1:14, MAN 1:15
PSA 12:6 = PSA 13:5, PSA 13:6
PSA 86:2 = PSA 87:1, PSA 87:2
PSA 89:6 = PSA 90:5, PSA 90:6
PSA 114:8 = PSA 116:8, PSA 116:9
ISA 3:19 = ISA 3:19, ISA 3:20
DAN 3:52 = S3Y 1:29, S3Y 1:30
ACT 19:40 = ACT 19:40, ACT 19:41
2CO 11:32 = 2CO 11:32, 2CO 11:33
2CO 13:12 = 2CO 13:12, 2CO 13:13
REV 13:1 = REV 12:18, REV 13:1
''',
  VerseScheme.rsc: '''
LEV 14:55 = LEV 14:55, LEV 14:56
JOS 5:15 = JOS 5:15, JOS 5:16
PSA 12:6 = PSA 13:5, PSA 13:6
PSA 86:2 = PSA 87:1, PSA 87:2
PSA 89:6 = PSA 90:5, PSA 90:6
ISA 3:19 = ISA 3:19, ISA 3:20
ACT 19:40 = ACT 19:40, ACT 19:41
2CO 11:32 = 2CO 11:32, 2CO 11:33
2CO 13:12 = 2CO 13:12, 2CO 13:13
REV 13:1 = REV 12:18, REV 13:1
''',
  VerseScheme.lxx: '''
JOS 9:2 = JOS 8:30, JOS 8:31, JOS 8:32, JOS 8:33, JOS 8:34, JOS 8:35, JOS 9:2
EZR 17:67 = NEH 7:67, NEH 7:68
PSA 12:6 = PSA 13:5, PSA 13:6
ISA 63:19 = ISA 63:19, ISA 64:1
ACT 19:40 = ACT 19:40, ACT 19:41
2CO 13:12 = 2CO 13:12, 2CO 13:13
''',
  VerseScheme.vul: '''
GEN 49:31 = GEN 49:31, GEN 49:32
GEN 50:22 = GEN 50:22, GEN 50:23
EXO 39:17 = EXO 39:17, EXO 39:18
EXO 39:34 = EXO 39:34, EXO 39:35
EXO 39:39 = EXO 39:39, EXO 39:40
EXO 40:13 = EXO 40:13, EXO 40:14, EXO 40:15
LEV 26:45 = LEV 26:45, LEV 26:46
NUM 11:34 = NUM 11:34, NUM 11:35
NUM 15:13 = NUM 15:13, NUM 15:14
NUM 15:14 = NUM 15:13, NUM 15:14
NUM 15:15 = NUM 15:15, NUM 15:16
NUM 27:3 = NUM 27:3, NUM 27:4
JOS 21:36 = JOS 21:36, JOS 21:37
JOS 21:37 = JOS 21:38, JOS 21:39
JDG 21:24 = JDG 21:24, JDG 21:25
1CH 11:46 = 1CH 11:46, 1CH 11:47
1CH 20:7 = 1CH 20:7, 1CH 20:8
NEH 3:30 = NEH 3:30, NEH 3:31
NEH 12:33 = NEH 12:33, NEH 12:34
JOB 42:16 = JOB 42:16, JOB 42:17
PSA 12:6 = PSA 13:5, PSA 13:6
PSA 14:3 = PSA 15:2, PSA 15:3
PSA 15:10 = PSA 16:10, PSA 16:11
PSA 43:22 = PSA 44:21, PSA 44:22
PSA 55:11 = PSA 56:10, PSA 56:11
PSA 145:2 = PSA 146:1, PSA 146:2
SNG 1:1 = SNG 1:1, SNG 1:2
SNG 7:1 = SNG 6:13, SNG 7:1
ISA 8:22 = ISA 8:22, ISA 9:1
ISA 9:20 = ISA 9:20, ISA 9:21
ISA 46:11 = ISA 46:11, ISA 46:12
JER 37:4 = JER 37:4, JER 37:5
EZK 2:9 = EZK 2:9, EZK 2:10
DAN 3:52 = S3Y 1:29, S3Y 1:30
HOS 6:3 = HOS 6:2, HOS 6:3
MIC 5:11 = MIC 5:11, MIC 5:12
MAT 17:14 = MAT 17:14, MAT 17:15
MRK 4:40 = MRK 4:40, MRK 4:41
ACT 7:55 = ACT 7:55, ACT 7:56
ACT 14:6 = ACT 14:6, ACT 14:7
ACT 19:40 = ACT 19:40, ACT 19:41
2CO 13:12 = 2CO 13:12, 2CO 13:13
1TH 4:11 = 1TH 4:11, 1TH 4:12
2TH 2:10 = 2TH 2:10, 2TH 2:11
''',
  VerseScheme.greek: '''
GEN 37:32 = GEN 37:32, GEN 37:33
EXO 35:19 = EXO 35:15, EXO 35:19
EXO 38:10 = EXO 37:13, EXO 37:14
EXO 38:11 = EXO 37:4, EXO 37:15
EXO 38:16 = EXO 37:20, EXO 37:21, EXO 37:22
EXO 38:19 = EXO 36:13, EXO 36:18
EXO 38:20 = EXO 36:24, EXO 36:26, EXO 36:30
EXO 38:22 = EXO 38:1, EXO 38:2
EXO 38:24 = EXO 38:4, EXO 38:5, EXO 38:6, EXO 38:7
EXO 38:27 = EXO 40:30, EXO 40:31, EXO 40:32
EXO 39:15 = EXO 39:35, EXO 39:39
LEV 8:18 = LEV 8:18, LEV 8:19
NUM 27:3 = NUM 27:3, NUM 27:4
DEU 5:17 = DEU 5:17, DEU 5:18, DEU 5:19, DEU 5:20
JOS 9:2 = JOS 8:30, JOS 8:31, JOS 8:32, JOS 8:33, JOS 8:34, JOS 8:35, JOS 9:2
1SA 21:3 = 1SA 21:2, 1SA 21:3
1KI 7:8 = 1KI 7:19, 1KI 7:22
1KI 8:53 = 1KI 8:12, 1KI 8:13, 1KI 8:53
1KI 11:1 = 1KI 11:1, 1KI 11:3
1KI 11:14 = 1KI 11:14, 1KI 11:23, 1KI 11:24
PRO 24:22 = PRO 24:22, PRO 30:1, PRO 30:2, PRO 30:3, PRO 30:4, PRO 30:5, PRO 30:6, PRO 30:7, PRO 30:8, PRO 30:9, PRO 30:10, PRO 30:11, PRO 30:12, PRO 30:13, PRO 30:14
ISA 9:14 = ISA 9:14, ISA 9:15
JER 25:18 = JER 49:34, JER 49:39
JER 29:7 = JER 47:7, JER 49:7
JER 32:16 = JER 25:30, JER 25:31
LAM 3:21 = LAM 3:21, LAM 3:22, LAM 3:23, LAM 3:24
DAN 3:52 = S3Y 1:29, S3Y 1:30
DAN 3:72 = S3Y 1:48, S3Y 1:49, S3Y 1:50
DAN 14:1 = BEL 1:1, BEL 1:2
DAN 14:7 = BEL 1:8, BEL 1:9
DAN 14:9 = BEL 1:10, BEL 1:11
''',
  VerseScheme.greekalt: '''
GEN 22:15 = GEN 22:15, GEN 22:16
GEN 37:32 = GEN 37:32, GEN 37:33
EXO 35:19 = EXO 35:15, EXO 35:19
EXO 38:10 = EXO 37:13, EXO 37:14
EXO 38:11 = EXO 37:4, EXO 37:15
EXO 38:16 = EXO 37:20, EXO 37:21, EXO 37:22
EXO 38:19 = EXO 36:13, EXO 36:18
EXO 38:20 = EXO 36:24, EXO 36:26, EXO 36:30
EXO 38:22 = EXO 38:1, EXO 38:2
EXO 38:24 = EXO 38:4, EXO 38:5, EXO 38:6, EXO 38:7
EXO 38:27 = EXO 40:30, EXO 40:31, EXO 40:32
EXO 39:15 = EXO 39:38, EXO 39:39
EXO 40:6 = EXO 40:6, EXO 40:8
LEV 6:4 = LEV 6:4, LEV 6:5
LEV 8:18 = LEV 8:18, LEV 8:19
DEU 5:17 = DEU 5:17, DEU 5:18, DEU 5:19, DEU 5:20
JOS 9:31 = JOS 8:31, JOS 8:32
JOS 9:33 = JOS 8:33, JOS 8:34, JOS 8:35
1KI 7:8 = 1KI 7:19, 1KI 7:22
1KI 8:53 = 1KI 8:12, 1KI 8:13, 1KI 8:53
1KI 11:15 = 1KI 11:15, 1KI 11:16
PSA 149:8 = PSA 149:8, PSA 149:9
PRO 24:22 = PRO 24:22, PRO 30:1, PRO 30:2, PRO 30:3, PRO 30:4, PRO 30:5, PRO 30:6, PRO 30:7, PRO 30:8, PRO 30:9, PRO 30:10, PRO 30:11, PRO 30:12, PRO 30:13, PRO 30:14
PRO 24:34 = PRO 24:34, PRO 30:15, PRO 30:16, PRO 30:17, PRO 30:18, PRO 30:19, PRO 30:20, PRO 30:21, PRO 30:22, PRO 30:23, PRO 30:24, PRO 30:25, PRO 30:26, PRO 30:27, PRO 30:28, PRO 30:29, PRO 30:30, PRO 30:31, PRO 30:32, PRO 30:33, PRO 31:1, PRO 31:2, PRO 31:3, PRO 31:4, PRO 31:5, PRO 31:6, PRO 31:7, PRO 31:8, PRO 31:9
PRO 29:27 = PRO 29:27, PRO 31:10, PRO 31:11, PRO 31:12, PRO 31:13, PRO 31:14, PRO 31:15, PRO 31:16, PRO 31:17, PRO 31:18, PRO 31:19, PRO 31:20, PRO 31:21, PRO 31:22, PRO 31:23, PRO 31:24, PRO 31:25, PRO 31:27
PRO 29:28 = PRO 31:26, PRO 31:28
ISA 3:21 = ISA 3:22, ISA 3:23
ISA 9:14 = ISA 9:14, ISA 9:15
JER 29:7 = JER 47:7, JER 49:7
JER 32:16 = JER 25:30, JER 25:31
DAN 14:5 = BEL 1:4, BEL 1:5
DAN 14:8 = BEL 1:8, BEL 1:9
HOS 6:3 = HOS 6:2, HOS 6:3
''',
  VerseScheme.engalt: '',
  VerseScheme.engalt2: 'DAN 14:40 = BEL 1:41, BEL 1:42',
  VerseScheme.dutch: '',
};

/// Стихи канонических книг, которым в `eng` пары нет, кроме надписаний
/// псалмов (они — стих 0). Причины:
///
/// - греческий порядок и греческие добавления, которых в еврейском тексте
///   нет: Нав 24:34–36, Пс 151, Притчи, Исх 39–40, 3 Цар 11 и 20–21,
///   Езд 14, 17 и 19 (`2 Ездры` Септуагинты), Иер 25, 32 и 46;
/// - дополнения Есфири у `vul`: у `eng` они — отдельная книга;
/// - длины глав SIL, которым у таблицы нет строки: Пс 115, Пс 147
///   и Иона 2:11 у `vul`.
const Map<VerseScheme, String> lonelyVerses = {
  VerseScheme.eng: '',
  VerseScheme.org: '',
  VerseScheme.rso: '''
JOS 24:34-36
PSA 151:1-7
PRO 4:28-29
PRO 13:14
PRO 18:8
''',
  VerseScheme.rsc: '',
  VerseScheme.lxx: '''
EXO 39:2-10,13-23
JOS 9:14-19
1KI 21:30-43
EZR 14:18-23
EZR 17:73
EZR 19:38
PSA 151:1-7
PRO 18:8
JER 32:1-12,14
JER 46:4-13
''',
  VerseScheme.vul: '''
EXO 39:18
EST 1:23-32
EST 4:18-47
EST 5:15-28
EST 8:18-41
EST 15:1-3
DAN 14:42
JON 2:11
''',
  VerseScheme.greek: '''
EXO 35:13
EXO 39:12
EXO 40:7,11,28,30,32
1KI 8:12-13
1KI 11:3,23-24,39
EZR 17:68
PRO 31:1-9
LAM 3:22-24,29
DAN 3:67-70
HAG 2:1
''',
  VerseScheme.greekalt: '''
GEN 37:2
EXO 35:13
EXO 39:11
JOS 9:28-29,32
1KI 8:12-13
1KI 11:16,39
JER 25:14-33
DAN 14:42
''',
  VerseScheme.engalt: '',
  VerseScheme.engalt2: 'DAN 14:41',
  VerseScheme.dutch: '',
};

String show(VerseRef ref) =>
    '${BookCatalog.codeOf(ref.book)} ${ref.chapter}:${ref.verse}';

/// `JOS 24:34`, … — стихи строк [text] вида `EXO 39:2-10,13`.
Set<String> versesIn(String text) => {
  for (final line in text.split('\n'))
    if (line.split(':') case [final chapter, final spans])
      for (final span in spans.split(','))
        if (span.split('-').map(int.parse).toList() case final ends)
          for (var verse = ends.first; verse <= ends.last; verse++)
            '$chapter:$verse',
};

void main() {
  final vs = Versification.standard;

  for (final from in VerseScheme.values) {
    test('${from.name}: verses that hold several, and verses with no pair', () {
      final merged = <String>[];
      final lonely = <String>{};
      for (final code in canon.split(' ')) {
        final book = BookCatalog.numberOfCode(code)!;
        for (final MapEntry(key: chapter, value: last)
            in vs.lastVerses(from, book).entries) {
          for (var verse = 1; verse <= last; verse++) {
            final ref = VerseRef(book, chapter, verse);
            final there = vs.versesIn(ref, from, VerseScheme.eng);
            if (there.length > 1) {
              merged.add('${show(ref)} = ${there.map(show).join(', ')}');
            }
            if (there.isEmpty && vs.toCanonical(ref, from).verse != 0) {
              lonely.add(show(ref));
            }
          }
        }
      }

      expect(merged.join('\n'), mergedVerses[from]!.trim());
      expect(lonely, versesIn(lonelyVerses[from]!));
    });
  }

  test('every scheme that has Nehemiah 7:68 pairs it with the same verse', () {
    final nehemiah = BookCatalog.numberOfCode('NEH')!;
    const own = [
      VerseScheme.eng,
      VerseScheme.rso,
      VerseScheme.rsc,
      VerseScheme.vul,
    ];
    for (final from in own) {
      for (final to in own) {
        for (var verse = 66; verse <= 73; verse++) {
          final ref = VerseRef(nehemiah, 7, verse);
          expect(vs.versesIn(ref, from, to), [
            ref,
          ], reason: '${from.name} → ${to.name} 7:$verse');
        }
      }
      // У еврейского текста коней и лошаков нет: 7:68 — его 7:67.
      for (final (verse, there) in const [(67, 67), (68, 67), (69, 68)]) {
        expect(
          vs.versesIn(VerseRef(nehemiah, 7, verse), from, VerseScheme.org),
          [VerseRef(nehemiah, 7, there)],
          reason: '${from.name} → org 7:$verse',
        );
      }
    }
  });
}
