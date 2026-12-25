import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/src/versification/corrections_vrs.dart';
import 'package:test/test.dart';

final vs = Versification.standard;

VerseRef r(String code, int chapter, int verse) =>
    VerseRef(BookCatalog.bySilCode(code)!.number, chapter, verse);

VerseRef open(VerseRef ref, VerseScheme from, VerseScheme to) =>
    vs.between(ref, from, to) ??
    vs.fromCanonical(vs.toCanonical(ref, from), to);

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
    // 1:18 и 2:7 OpenVertaling вмещают и предыдущий стих Синодального.
    for (final (chapter, verse) in const [(1, 18), (2, 7)]) {
      final ref = r('1ES', chapter, verse);
      expect(open(ref, VerseScheme.rso, VerseScheme.dutch), ref);
      expect(
        open(ref, VerseScheme.dutch, VerseScheme.rso),
        r('1ES', chapter, verse - 1),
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
    // Каждая строка списка нужна: без неё место другое.
    for (final MapEntry(key: (from, to), value: places)
        in placesByText.entries) {
      for (final MapEntry(key: verse, value: place) in places.entries) {
        final ref = r(verse.$1, verse.$2, verse.$3);
        final reason = '$verse ${from.name} ${to.name}';
        expect(
          vs.between(ref, from, to),
          r(place.$1, place.$2, place.$3),
          reason: reason,
        );
      }
    }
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
  });
}
