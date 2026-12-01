import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

VerseRef r(int b, int c, int v) => VerseRef(b, c, v);

final vs = Versification.standard;
final hosea = BookCatalog.numberOfCode('HOS')!;

// Осия перевода, где главы 1–2 по еврейскому счёту (1:9, 2:25), а 11–12 —
// по Синодальному (11:12, 12:14).
final mixed = BookSchemes(
  schemes: {hosea: VerseScheme.rsc},
  chapters: {
    hosea: {1: VerseScheme.org, 2: VerseScheme.org},
  },
);

void main() {
  test('a chapter scheme overrides the scheme of its book', () {
    expect(mixed.ofChapter(hosea, 2), VerseScheme.org);
    expect(mixed.ofChapter(hosea, 11), VerseScheme.rsc);
    expect(mixed.ofChapter(10, 1), VerseScheme.eng);
  });

  test('places go to the canon by the scheme of their chapter', () {
    expect(vs.toCanonicalIn(r(hosea, 1, 9), mixed), r(hosea, 1, 9));
    expect(vs.toCanonicalIn(r(hosea, 2, 1), mixed), r(hosea, 1, 10));
    expect(vs.toCanonicalIn(r(hosea, 2, 25), mixed), r(hosea, 2, 23));
    expect(vs.toCanonicalIn(r(hosea, 11, 12), mixed), r(hosea, 11, 12));
    expect(vs.toCanonicalIn(r(hosea, 12, 14), mixed), r(hosea, 12, 14));
    expect(vs.toCanonicalIn(r(hosea, 14, 1), mixed), r(hosea, 13, 16));
  });

  test('places come from the canon to the chapter that takes them', () {
    // По схеме книги `rsc` место попало бы в главу 1, а она — `org`.
    expect(vs.fromCanonicalIn(r(hosea, 1, 10), mixed), r(hosea, 2, 1));
    expect(vs.fromCanonicalIn(r(hosea, 1, 1), mixed), r(hosea, 1, 1));
    expect(vs.fromCanonicalIn(r(hosea, 2, 23), mixed), r(hosea, 2, 25));
    // По `org` это было бы 12:1.
    expect(vs.fromCanonicalIn(r(hosea, 11, 12), mixed), r(hosea, 11, 12));
    expect(vs.fromCanonicalIn(r(hosea, 13, 16), mixed), r(hosea, 14, 1));
  });

  test('a place no chapter takes stays in the scheme of the book', () {
    // Глава 1 — `org`, книга — `eng`: Ос 1:10 по `org` — 2:1, а глава 2
    // своей схемы не имеет.
    final schemes = BookSchemes(
      chapters: {
        hosea: {1: VerseScheme.org},
      },
    );
    expect(vs.fromCanonicalIn(r(hosea, 1, 10), schemes), r(hosea, 1, 10));
    expect(vs.fromCanonicalIn(r(hosea, 1, 5), schemes), r(hosea, 1, 5));
  });

  test('without chapter schemes places go by the book', () {
    const synodal = BookSchemes(schemes: {230: VerseScheme.rsc});
    expect(vs.toCanonicalIn(r(230, 9, 22), synodal), r(230, 10, 0));
    expect(vs.fromCanonicalIn(r(230, 23, 1), synodal), r(230, 22, 1));
  });

  test('a book with chapter schemes is not doubted', () {
    final lasts = {...vs.lastVerses(VerseScheme.rsc, hosea), 1: 9, 2: 25};
    expect(vs.doubts({hosea: lasts}, mixed, russianFlag: true), isEmpty);
    expect(
      vs.doubts(
        {hosea: lasts},
        BookSchemes(schemes: {hosea: VerseScheme.rsc}),
        russianFlag: true,
      ),
      isNotEmpty,
    );
  });
}
