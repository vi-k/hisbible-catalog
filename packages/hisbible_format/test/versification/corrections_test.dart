import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;
final numbers = BookCatalog.numberOfCode('NUM')!;
final daniel = BookCatalog.numberOfCode('DAN')!;
final nehemiah = BookCatalog.numberOfCode('NEH')!;
final isaiah = BookCatalog.numberOfCode('ISA')!;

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

  const english = [
    VerseScheme.eng,
    VerseScheme.rso,
    VerseScheme.rsc,
    VerseScheme.vul,
  ];
  const hebrew = [VerseScheme.org, VerseScheme.lxx];

  test('Nehemiah 7 is the same in the schemes with 73 verses', () {
    for (var v = 60; v <= 73; v++) {
      final ref = r(nehemiah, 7, v);
      for (final from in english) {
        for (final to in english) {
          expect(between(ref, from, to), ref, reason: '$ref $from $to');
        }
      }
    }
  });

  // В схеме `lxx` Неемия — главы Ездры, её здесь нет.
  test('the English Acts 19:41 is the end of the 40th verse elsewhere', () {
    final acts = BookCatalog.numberOfCode('ACT')!;
    for (final scheme in VerseScheme.values) {
      if (scheme == VerseScheme.eng || !scheme.inFiles) {
        continue;
      }
      final verse = r(acts, 19, 40);
      expect(vs.toCanonical(verse, scheme), verse, reason: scheme.name);
      expect(vs.fromCanonical(verse, scheme), verse, reason: scheme.name);
      expect(vs.fromCanonical(r(acts, 19, 41), scheme), verse);
      expect(vs.versesIn(verse, scheme, VerseScheme.eng), [
        verse,
        r(acts, 19, 41),
      ]);
    }
  });

  test('Nehemiah 7:68 is the end of the Hebrew 7:67', () {
    const org = VerseScheme.org;
    final last = r(nehemiah, 7, 67);
    for (final scheme in english) {
      expect(between(r(nehemiah, 7, 68), scheme, org), last);
      expect(between(last, scheme, org), last);
      expect(between(last, org, scheme), last);
      for (var v = 68; v <= 72; v++) {
        final here = r(nehemiah, 7, v);
        final there = r(nehemiah, 7, v + 1);
        expect(between(here, org, scheme), there);
        expect(between(there, scheme, org), here);
      }
    }
  });

  test('Isaiah 63:19 and 64 are the same in the schemes with 64:12', () {
    for (final (chapter, verse) in [
      (63, 18),
      (63, 19),
      for (var v = 1; v <= 12; v++) (64, v),
      (65, 1),
    ]) {
      final ref = r(isaiah, chapter, verse);
      for (final from in english) {
        for (final to in english) {
          expect(between(ref, from, to), ref, reason: '$ref $from $to');
        }
      }
    }
  });

  test('Isaiah 64:1 is the end of the Hebrew 63:19', () {
    for (final scheme in english) {
      for (final other in hebrew) {
        final last = r(isaiah, 63, 19);
        expect(between(r(isaiah, 64, 1), scheme, other), last);
        expect(between(last, scheme, other), last);
        expect(between(last, other, scheme), last);
        for (var v = 1; v <= 11; v++) {
          final here = r(isaiah, 64, v);
          final there = r(isaiah, 64, v + 1);
          expect(between(here, other, scheme), there);
          expect(between(there, scheme, other), here);
        }
      }
    }
  });

  test('Isaiah 3 of rso is that of rsc', () {
    for (var v = 1; v <= 25; v++) {
      final ref = r(isaiah, 3, v);
      expect(between(ref, VerseScheme.rso, VerseScheme.rsc), ref);
      expect(between(ref, VerseScheme.rsc, VerseScheme.rso), ref);
    }
    for (var v = 20; v <= 25; v++) {
      expect(
        vs.toCanonical(r(isaiah, 3, v), VerseScheme.rso),
        r(isaiah, 3, v + 1),
      );
    }
    for (var v = 1; v <= 19; v++) {
      final ref = r(isaiah, 3, v);
      expect(vs.toCanonical(ref, VerseScheme.rso), ref);
      expect(vs.fromCanonical(ref, VerseScheme.rso), ref);
    }
  });
}
