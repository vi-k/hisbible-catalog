import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;
final numbers = BookCatalog.numberOfCode('NUM')!;
final daniel = BookCatalog.numberOfCode('DAN')!;

VerseRef r(int b, int c, int v) => VerseRef(b, c, v);

VerseRef between(VerseRef ref, VerseScheme from, VerseScheme to) =>
    vs.fromCanonical(vs.toCanonical(ref, from), to);

void main() {
  test('Daniel 5:31 and 6 of the full Synodal are the English ones', () {
    for (final (chapter, verse) in [
      (5, 30),
      (5, 31),
      for (var v = 1; v <= 28; v++) (6, v),
    ]) {
      final ref = r(daniel, chapter, verse);
      expect(vs.toCanonical(ref, VerseScheme.rso), ref);
      expect(vs.fromCanonical(ref, VerseScheme.rso), ref);
      expect(between(ref, VerseScheme.rso, VerseScheme.rsc), ref);
      expect(between(ref, VerseScheme.rso, VerseScheme.vul), ref);
    }
  });

  test('Daniel 6 of the Hebrew count is one verse later than the Synodal', () {
    expect(
      between(r(daniel, 6, 1), VerseScheme.org, VerseScheme.rso),
      r(daniel, 5, 31),
    );
    for (var v = 2; v <= 29; v++) {
      expect(
        between(r(daniel, 6, v), VerseScheme.org, VerseScheme.rso),
        r(daniel, 6, v - 1),
      );
      expect(
        between(r(daniel, 6, v - 1), VerseScheme.rso, VerseScheme.org),
        r(daniel, 6, v),
      );
    }
  });

  for (final scheme in [VerseScheme.rso, VerseScheme.rsc, VerseScheme.vul]) {
    test('Numbers 26:1 of ${scheme.name} is 26:1 everywhere', () {
      final ref = r(numbers, 26, 1);
      for (final other in [
        VerseScheme.eng,
        VerseScheme.org,
        VerseScheme.lxx,
        VerseScheme.rso,
        VerseScheme.rsc,
        VerseScheme.vul,
      ]) {
        expect(between(ref, scheme, other), ref, reason: other.name);
        expect(between(ref, other, scheme), ref, reason: other.name);
      }
      // Еврейский стих 25:19 есть у части переводов: он — начало 26:1.
      expect(between(r(numbers, 25, 19), VerseScheme.org, scheme), ref);
      expect(
        between(r(numbers, 25, 18), scheme, VerseScheme.eng),
        r(numbers, 25, 18),
      );
    });
  }
}
