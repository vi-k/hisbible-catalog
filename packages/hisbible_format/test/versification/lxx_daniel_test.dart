import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

VerseRef r(int b, int c, int v) => VerseRef(b, c, v);

final vs = Versification.standard;
final daniel = BookCatalog.numberOfCode('DAN')!;

// Даниил Винокурова: книга — по Синодальному счёту, глава 4 — по греческому,
// остальные главы — по английскому и еврейскому.
final vinokurov = BookSchemes(
  schemes: {daniel: VerseScheme.rso},
  chapters: {
    daniel: {
      for (final chapter in const [1, 2, 7, 8, 9, 10, 11, 12])
        chapter: VerseScheme.eng,
      4: VerseScheme.lxx,
      5: VerseScheme.org,
      6: VerseScheme.org,
    },
  },
);

void main() {
  test('greek Daniel 4 is the english one verse for verse', () {
    for (var verse = 1; verse <= 37; verse++) {
      final place = r(daniel, 4, verse);
      expect(vs.toCanonical(place, VerseScheme.lxx), place);
      expect(vs.fromCanonical(place, VerseScheme.lxx), place);
    }
  });

  test('greek Daniel 3:91-97 is 3:24-30, there and back', () {
    for (var verse = 91; verse <= 97; verse++) {
      final greek = r(daniel, 3, verse);
      final english = r(daniel, 3, verse - 67);
      expect(vs.toCanonical(greek, VerseScheme.lxx), english);
      expect(vs.fromCanonical(english, VerseScheme.lxx), greek);
    }
  });

  test('greek Daniel has no chapter lengths: detection stays the same', () {
    expect(vs.lastVerses(VerseScheme.lxx, daniel), isEmpty);
    final greek = {
      daniel: {1: 21, 2: 49, 3: 97, 4: 37, 5: 30, 6: 29, 7: 28, 8: 27},
    };
    expect(
      vs
          .detect(greek, russianFlag: false, preferred: VerseScheme.lxx)
          .of(daniel),
      isNot(VerseScheme.lxx),
    );
  });

  test('a chapter with its own scheme takes the place before the book', () {
    // По схеме книги `rso` это 3:98–100, глава 3 — её собственная.
    for (var verse = 1; verse <= 37; verse++) {
      expect(
        vs.fromCanonicalIn(r(daniel, 4, verse), vinokurov),
        r(daniel, 4, verse),
      );
    }
    expect(vs.fromCanonicalIn(r(daniel, 3, 24), vinokurov), r(daniel, 3, 91));
    expect(vs.fromCanonicalIn(r(daniel, 5, 31), vinokurov), r(daniel, 6, 1));
  });

  group('Susanna and Bel in the second Daniel', () {
    Set<int> homes(Map<int, Iterable<int>> chapters) =>
        BookSchemes.danielLxxOf(chapters);
    const twelve = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
    const fourteen = [...twelve, 13, 14];

    test('are there when neither a book nor Daniel holds them', () {
      expect(homes({340: twelve, 341: fourteen}), {325, 345});
      expect(
        homes({
          340: twelve,
          341: twelve.followedBy([13]),
        }),
        {325},
      );
      expect(homes({341: fourteen}), {325, 345});
    });

    test('are not there without the second Daniel or its chapters', () {
      expect(homes({340: twelve}), isEmpty);
      expect(homes({340: twelve, 341: twelve}), isEmpty);
    });

    test('stay in their own books and in Daniel itself', () {
      expect(
        homes({
          325: [1],
          340: twelve,
          341: fourteen,
          345: [1],
        }),
        isEmpty,
      );
      expect(
        homes({
          325: [1],
          340: twelve,
          341: fourteen,
        }),
        {345},
      );
      expect(homes({340: fourteen, 341: fourteen}), isEmpty);
    });
  });
}
