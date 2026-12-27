import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;

VerseRef r(String code, int chapter, int verse) =>
    VerseRef(BookCatalog.bySilCode(code)!.number, chapter, verse);

VerseRef open(VerseRef ref, VerseScheme from, VerseScheme to) =>
    vs.between(ref, from, to) ?? _sameNumber(ref, from, to);

// Как в приложении: тот же номер, если он ведёт в то же место канона.
VerseRef _sameNumber(VerseRef ref, VerseScheme from, VerseScheme to) {
  final canonical = vs.toCanonical(ref, from);
  final last = vs.lastVerses(to, ref.book)[ref.chapter] ?? 0;

  return ref.verse <= last && vs.toCanonical(ref, to) == canonical
      ? ref
      : vs.fromCanonical(canonical, to);
}

void main() {
  test('1 Esdras of OpenVertaling opens the same verse of the Synodal', () {
    const verses = [
      (1, 11),
      (1, 52),
      (2, 20),
      (2, 21),
      (2, 23),
      (2, 29),
      (3, 15),
      (6, 9),
    ];
    for (final (chapter, verse) in verses) {
      final ref = r('1ES', chapter, verse);
      expect(open(ref, VerseScheme.dutch, VerseScheme.rso), ref);
      expect(open(ref, VerseScheme.rso, VerseScheme.dutch), ref);
    }
    // 1:18 и 2:7 OpenVertaling начинаются с конца предыдущего стиха, а почти
    // весь их текст — под тем же номером.
    for (final (chapter, verse) in const [(1, 18), (2, 7)]) {
      final ref = r('1ES', chapter, verse);
      expect(open(ref, VerseScheme.dutch, VerseScheme.rso), ref);
      expect(open(ref, VerseScheme.rso, VerseScheme.dutch), ref);
      expect(
        vs.versesIn(ref, VerseScheme.dutch, VerseScheme.rso),
        contains(r('1ES', chapter, verse - 1)),
      );
    }
  });

  test('Sirach of OpenVertaling keeps to the text of the Synodal', () {
    for (final (dutch, rso) in const [
      ((7, 32), (7, 34)),
      ((13, 10), (13, 11)),
      ((22, 15), (22, 13)),
      ((41, 6), (41, 6)),
      ((41, 7), (41, 7)),
    ]) {
      final own = r('SIR', dutch.$1, dutch.$2);
      final other = r('SIR', rso.$1, rso.$2);
      expect(open(own, VerseScheme.dutch, VerseScheme.rso), other);
      expect(open(other, VerseScheme.rso, VerseScheme.dutch), own);
    }
  });

  test('Tobit 6:1 of Crampon and of the Synodal are one verse', () {
    final ref = r('TOB', 6, 1);
    expect(open(ref, VerseScheme.greekalt, VerseScheme.rso), ref);
    expect(open(ref, VerseScheme.rso, VerseScheme.greekalt), ref);
  });

  test('a verse the canon places by its text stays there', () {
    // «Венец премудрости» и «Глаза Господа — на любящих Его».
    for (final (dutch, vul) in const [
      ((1, 18), (1, 22)),
      ((31, 22), (31, 23)),
      ((34, 17), (34, 19)),
    ]) {
      expect(
        open(r('SIR', dutch.$1, dutch.$2), VerseScheme.dutch, VerseScheme.vul),
        r('SIR', vul.$1, vul.$2),
      );
    }
  });

  // Места, прочитанные по текстам изданий, — какой бы дорогой к ним ни шли:
  // поимённой строкой, таблицей или каноном.
  test('every place named by the text is where the text is', () {
    for (final line in _named.trim().split('\n')) {
      final [from, to, book, ...places] = line.split(RegExp(',? '));
      final a = VerseScheme.values.byName(from);
      final b = VerseScheme.values.byName(to);
      for (final pair in places) {
        final [verse, place] = pair.split('=');
        final there = place.contains('/') ? place : '$book/$place';
        expect(
          open(_at('$book/$verse'), a, b),
          _at(there),
          reason: '$from $to $book $pair',
        );
      }
    }
  });

  test('Jeremiah 25:13 opens the verse of the Septuagint with its text', () {
    // Вторая половина стиха у неё — 32:13, и у Брентона он пуст.
    final ref = r('JER', 25, 13);
    for (final scheme in const [
      VerseScheme.eng,
      VerseScheme.org,
      VerseScheme.rso,
      VerseScheme.vul,
    ]) {
      expect(open(ref, scheme, VerseScheme.lxx), ref);
      expect(open(r('JER', 32, 13), VerseScheme.lxx, scheme), ref);
    }
  });

  test('words of Jeremiah the Septuagint leaves out open where they would '
      'stand', () {
    // Её собственные 33:14 и 39:4 — о суде над Иеремией и о покупке поля.
    for (final (chapter, verses, there) in [
      (33, [for (var v = 14; v <= 26; v++) v], r('JER', 40, 13)),
      (39, [for (var v = 4; v <= 13; v++) v], r('JER', 46, 3)),
    ]) {
      for (final verse in verses) {
        final ref = r('JER', chapter, verse);
        for (final scheme in const [
          VerseScheme.eng,
          VerseScheme.org,
          VerseScheme.rso,
          VerseScheme.vul,
        ]) {
          expect(open(ref, scheme, VerseScheme.lxx), there, reason: '$ref');
          expect(vs.versesIn(ref, scheme, VerseScheme.lxx), isEmpty);
        }
      }
    }
    // Стихи вокруг пропуска — на своих местах, и туда, и обратно.
    for (final (common, own) in [
      (r('JER', 33, 13), r('JER', 40, 13)),
      (r('JER', 39, 3), r('JER', 46, 3)),
      (r('JER', 39, 14), r('JER', 46, 14)),
      (r('JER', 26, 14), r('JER', 33, 14)),
    ]) {
      expect(open(common, VerseScheme.eng, VerseScheme.lxx), own);
      expect(open(own, VerseScheme.lxx, VerseScheme.eng), common);
    }
  });

  test('a passage around a named place keeps its order', () {
    // Иер 25:13 Септуагинты — конец слов о Вавилоне и у Брентона.
    for (final verse in const [12, 13]) {
      final ref = r('JER', 25, verse);
      expect(open(ref, VerseScheme.greek, VerseScheme.lxx), ref);
    }
  });

  test('tables of another set do not take the named places', () {
    final own = Versification.fromVrs(const {
      VerseScheme.eng: 'SIR 1:30',
      VerseScheme.dutch: 'SIR 1:30',
      VerseScheme.vul: 'SIR 1:30',
    });
    final ref = r('SIR', 1, 18);
    final place = own.between(ref, VerseScheme.dutch, VerseScheme.vul);
    expect(place ?? ref, ref);
  });

  test('a verse with no text in common does not open by its number', () {
    // Канон свёл 3:8 и 3:9 OpenVertaling, а текст 3:9 Вульгаты — в 3:8.
    expect(
      open(r('SIR', 3, 9), VerseScheme.vul, VerseScheme.dutch),
      r('SIR', 3, 8),
    );
    expect(
      vs.between(r('SIR', 3, 9), VerseScheme.vul, VerseScheme.dutch),
      r('SIR', 3, 8),
    );
  });

  test('the Prayer of Manasseh is led by its homes only', () {
    for (var verse = 1; verse <= 15; verse++) {
      expect(
        vs.between(r('MAN', 1, verse), VerseScheme.greek, VerseScheme.rso),
        isNull,
      );
    }
    // Канон привёл бы 2 Пар 36:29 и 37:6 к стиху 6, а их текст — в седьмом.
    for (final (chapter, verse) in const [(36, 29), (37, 6)]) {
      expect(
        vs.between(
          r('2CH', chapter, verse),
          VerseScheme.rso,
          VerseScheme.dutch,
        ),
        r('MAN', 1, 7),
      );
    }
  });
}

VerseRef _at(String place) {
  final [book, verse] = place.split('/');
  final [chapter, number] = verse.split(':');
  return r(book, int.parse(chapter), int.parse(number));
}

// Схемы, книга и пары «стих=место», прочитанные по текстам изданий.
const _named = '''
dutch vul 1MA 1:22=1:22
vul dutch SIR 7:35=7:33, 9:13=9:11, 28:17=28:16, 33:32=33:31, 38:38=38:39
vul dutch JDT 3:13=3:11
dutch vul SIR 36:19=36:18
dutch vul JDT 3:11=3:13
dutch rso 1ES 3:19=3:18
dutch rso SIR 22:11=22:10, 36:19=36:18
rso dutch SIR 36:18=36:19
eng dutch SIR 42:14=42:17
eng dutch 1MA 1:35=1:37
org dutch TOB 5:5=5:7
lxx dutch TOB 5:5=5:7
greekalt dutch TOB 5:5=5:7
dutch greek TOB 5:6=5:5, 6:23=6:17
dutch greekalt TOB 13:5=13:7, 13:6=13:8
dutch engalt JDT 4:5=4:6, 4:6=4:7
engalt2 greekalt DAN 14:41=14:42
greekalt engalt2 DAN 14:42=14:41
engalt2 vul DAN 14:40=14:40, 14:41=14:42
vul engalt2 DAN 14:40=14:40, 14:41=14:40, 14:42=14:41
dutch vul BAR 6:11=6:11, 6:12=6:12, 6:13=6:13
dutch vul JDT 6:18=6:21, 7:7=7:6, 11:16=11:15
dutch vul SIR 1:18=1:22, 3:16=3:16, 13:10=13:10, 31:22=31:23, 31:31=31:33
dutch vul SIR 34:17=34:19, 38:31=38:29, 39:18=39:19, 41:26=41:26, 44:12=44:12
dutch vul SIR 47:27=47:29, 50:7=50:7
dutch vul TOB 1:6=1:6, 1:16=1:16, 2:15=2:22, 5:6=5:6, 5:24=5:21, 6:20=6:19
dutch vul TOB 10:10=10:9, 13:18=13:21
vul dutch 1MA 1:22=1:22, 1:52=1:53, 1:54=1:55
vul dutch BAR 6:11=6:11, 6:12=6:12
vul dutch JDT 7:6=7:7, 9:14=9:12, 9:17=9:16, 11:11=11:10, 13:7=13:6
vul dutch SIR 1:19=1:12, 1:22=1:18, 1:23=1:17, 13:9=13:9, 24:3=24:1
vul dutch SIR 24:15=24:11, 31:23=31:22, 31:24=31:21, 31:33=31:31, 34:19=34:17
vul dutch SIR 38:29=38:31, 38:30=38:32, 39:22=39:21, 44:12=44:12, 47:28=47:26
vul dutch SIR 50:7=50:7, 51:8=51:8
vul dutch TOB 1:6=1:6, 1:16=1:16, 1:18=1:17, 5:15=5:9, 5:19=5:16, 5:21=5:24
vul dutch TOB 10:13=10:12, 11:17=11:12, 13:7=13:6, 13:8=13:7, 13:21=13:18
dutch rso 2ES 9:16=9:16
dutch rso SIR 13:17=13:18, 38:31=38:29, 47:27=47:29
dutch rso TOB 11:15=11:14
rso dutch 1ES 1:11=1:11
rso dutch 2CH 36:29=MAN/1:7, 37:6=MAN/1:7
rso dutch 2ES 9:16=9:16
rso dutch SIR 3:19=3:21, 17:8=17:8, 28:25=28:25, 37:13=37:12, 38:30=38:32
rso dutch SIR 39:19=39:19, 45:13=45:13, 47:28=47:26
rso dutch TOB 1:14=1:15, 5:5=5:7
rsc dutch 2CH 36:29=MAN/1:7
dutch greek SIR 20:21=20:20, 22:22=22:16
dutch greek TOB 10:9=10:7
dutch greekalt TOB 6:22=6:18, 10:9=10:7
greek dutch SIR 10:20=10:23, 13:22=13:27, 20:21=20:22
greek dutch TOB 10:8=10:10
greek rso SIR 13:22=13:28, 16:3=16:2, 20:2=20:1
greek vul LJE 1:56=BAR/6:55
greek vul SIR 10:20=10:24, 13:22=13:28, 20:21=20:24
greek vul TOB 13:16=13:21
rso greek SIR 20:20=20:19, 22:20=22:16, 29:21=29:18
vul greek SIR 22:23=22:16
greekalt rso SIR 41:20=41:24, 41:25=41:28
greekalt vul JDT 4:11=4:12, 4:12=4:13, 4:13=4:14
greekalt vul SIR 35:19=35:18
greekalt vul TOB 10:12=10:13
rso eng 1ES 4:14=4:14
rso eng TOB 8:10=8:10
rso vul SIR 31:22=31:24, 31:23=31:23, 36:2=36:2
vul rso SIR 31:23=31:23, 31:24=31:22, 36:2=36:2
lxx dutch SIR 43:18=43:19
lxx dutch TOB 6:19=6:23
eng dutch SIR 3:22=3:23, 38:28=38:31
org dutch SIR 3:22=3:23, 38:28=38:31, 43:18=43:19
greekalt dutch SIR 41:14=41:17, 41:20=41:24
greekalt dutch TOB 6:19=6:23
dutch lxx SIR 23:20=23:17
dutch lxx TOB 6:22=6:18
dutch org SIR 23:20=23:17
greek eng SIR 10:20=10:20
lxx greek SIR 10:20=10:20, 17:9=17:8, 20:21=20:20, 29:17=29:16
eng greek SIR 10:20=10:20
greek lxx JER 25:13=25:13
greek lxx SIR 17:8=17:10
vul greekalt BAR 6:14=6:15
vul greekalt DAN 14:42=14:42
vul greekalt JDT 4:11=4:10, 4:12=4:11, 4:13=4:12, 4:14=4:13
rso eng SIR 23:23=23:17, 43:20=43:18
eng rso SIR 23:17=23:23, 43:18=43:20
org vul SIR 23:17=23:22, 43:18=43:19
vul org SIR 23:22=23:17, 23:23=23:17, 43:18=43:17, 43:19=43:18
lxx vul SIR 23:17=23:22, 43:18=43:19
vul lxx SIR 23:22=23:17, 23:23=23:17, 43:18=43:17, 43:19=43:18
eng dutch BAR 3:35=3:36, 3:36=3:37, 3:37=3:37
org dutch BAR 3:37=3:37, 3:38=3:37
dutch eng BAR 3:35=3:34, 3:36=3:35, 3:37=3:36
rso dutch WIS 12:28=12:27
rso dutch 3MA 5:35=5:35, 5:36=5:35
eng dutch 3MA 5:20=5:12, 5:51=5:35
org dutch SIR 20:2=20:1, 20:3=20:1, 20:4=20:2
dutch rso SIR 20:7=20:2
rso eng 1ES 4:13=4:13
''';
