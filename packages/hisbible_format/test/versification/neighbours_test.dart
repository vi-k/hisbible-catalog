import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

const eng = VerseScheme.eng;
const org = VerseScheme.org;
const rso = VerseScheme.rso;
const rsc = VerseScheme.rsc;
const lxx = VerseScheme.lxx;
const vul = VerseScheme.vul;
const greek = VerseScheme.greek;
const greekalt = VerseScheme.greekalt;

final vs = Versification.standard;

int n(String code) => BookCatalog.numberOfCode(code)!;

/// Место `<код> <глава>:<стих>`.
VerseRef at(String text) {
  final [code, place] = text.split(' ');
  final [chapter, verse] = place.split(':').map(int.parse).toList();

  return VerseRef(n(code), chapter, verse);
}

String show(VerseRef ref) =>
    '${BookCatalog.codeOf(ref.book)} ${ref.chapter}:${ref.verse}';

/// Стихи `24-52 53` по порядку.
List<int> span(String text) => [
  for (final part in text.split(' '))
    if (part.split('-').map(int.parse).toList() case final ends)
      for (var v = ends.first; v <= ends.last; v++) v,
];

void main() {
  // Стихи издания и стихи песни у KJV, на которых они стоят: сверено
  // чтением изданий.
  group('the Song of the Three', () {
    for (final (name, scheme, home, own, song) in [
      (
        'Synodal Daniel',
        rso,
        'DAN 3',
        '24-90',
        '1-29 31 32 33 34 35 37 36 38-68',
      ),
      (
        'Daniel of the Vulgate',
        vul,
        'DAN 3',
        '24-90',
        '1-29 31 33 32 34 35 37 36 38-46 49 50 47 48 51-68',
      ),
      (
        'Brenton',
        greek,
        'DAN 3',
        '24-66 71-90',
        '1-29 31-44 47 48 51-54 56 55 57-68',
      ),
      ('WEB Catholic', greekalt, 'DAN 3', '24-90', '1-44 46-54 56 55 57-68'),
      (
        'WEB, a book of its own',
        org,
        'S3Y 1',
        '1-67',
        '1-44 46-54 56 55 57-68',
      ),
      ('the Septuagint, a book', greek, 'S3Y 1', '1-67', '2-54 56 55 57-68'),
      ('LXX2012, a book', greekalt, 'S3Y 1', '1-67', '2-68'),
      (
        'Dutch, a book with the numbers of Daniel',
        lxx,
        'S3Y 1',
        '24-90',
        '1-29 31 32 33 34 35 37 36 38-68',
      ),
      (
        'cut out of the Greek Daniel',
        vul,
        'S3Y 1',
        '1-67',
        '1-29 31 33 32 34 35 37 36 38-46 49 50 47 48 51-68',
      ),
    ]) {
      test(name, () {
        final book = at('$home:1').book;
        final chapter = at('$home:1').chapter;
        final verses = span(own);
        final places = span(song);
        expect(verses, hasLength(places.length));
        for (final (i, verse) in verses.indexed) {
          final ref = VerseRef(book, chapter, verse);
          final there = VerseRef(n('S3Y'), 1, places[i]);
          expect(vs.toCanonical(ref, scheme), there, reason: '$verse');
          // Вырезанная песнь Вульгаты возвращается в Даниила: книгу ведёт
          // сдвиг от него.
          if (scheme != vul || book != n('S3Y')) {
            expect(
              vs.fromCanonical(there, scheme, within: book),
              ref,
              reason: 'S3Y 1:${places[i]}',
            );
          }
        }
      });
    }

    test('the rest of Daniel 3 stays in its place', () {
      for (final scheme in [rso, vul, greek, greekalt]) {
        for (var verse = 1; verse <= 23; verse++) {
          final ref = VerseRef(n('DAN'), 3, verse);
          expect(vs.toCanonical(ref, scheme), ref);
        }
        for (var verse = 91; verse <= 97; verse++) {
          final ref = VerseRef(n('DAN'), 3, verse);
          final there = VerseRef(n('DAN'), 3, verse - 67);
          expect(vs.toCanonical(ref, scheme), there);
          expect(vs.fromCanonical(there, scheme), ref);
        }
      }
    });

    test('the place of a verse of the Song is in its own book', () {
      // Греческие схемы держат её и отдельной книгой, и в Данииле.
      for (final scheme in [greek, greekalt]) {
        expect(vs.fromCanonical(at('S3Y 1:2'), scheme), at('S3Y 1:1'));
        expect(
          vs.fromCanonical(at('S3Y 1:2'), scheme, within: n('DAN')),
          at('DAN 3:25'),
        );
      }
    });
  });

  test('chapters the Vulgate and the Synodal divide in their own way', () {
    for (final (scheme, own, common) in [
      (rso, '14:13', '14:13'),
      (rso, '14:14', '14:14'),
      (rso, '14:15', '14:16'),
      (rso, '14:18', '14:19'),
      (rso, '14:19', '14:20'),
      (rso, '14:20', '14:20'),
      (rso, '14:21', '14:21'),
      (rso, '14:45', '14:45'),
      (rso, '14:46', '14:45'),
      (rso, '14:47', '14:46'),
      (rso, '14:48', '14:47'),
      (rso, '16:18', '16:18'),
      (rso, '16:19', '16:18'),
      (rso, '16:20', '16:19'),
      (rso, '16:77', '16:76'),
      (rso, '16:78', '16:77'),
      (vul, '14:14', '14:14'),
      (vul, '14:18', '14:19'),
      (vul, '14:20', '14:20'),
      (vul, '14:45', '14:45'),
      (vul, '14:46', '14:46'),
      (vul, '14:47', '14:47'),
      (vul, '16:19', '16:18'),
      (vul, '16:78', '16:77'),
    ]) {
      expect(vs.toCanonical(at('2ES $own'), scheme), at('2ES $common'));
    }
  });

  test('the greeting and the blessing of 2 Corinthians 13', () {
    for (final scheme in [org, rso, rsc, lxx, vul]) {
      expect(vs.toCanonical(at('2CO 13:13'), scheme), at('2CO 13:14'));
      expect(vs.fromCanonical(at('2CO 13:14'), scheme), at('2CO 13:13'));
      expect(vs.fromCanonical(at('2CO 13:13'), scheme), at('2CO 13:12'));
      expect(vs.fromCanonical(at('2CO 13:12'), scheme), at('2CO 13:12'));
    }
  });

  test('Edna speaks in Tobit 10:12 of the KJV and the Synodal', () {
    // Греческий Ральфса держит её слова отдельным стихом 13.
    for (final (own, scheme, common) in [
      ('10:12', rso, '10:12'),
      ('10:13', rso, '11:1'),
      ('10:8', org, '10:8'),
      ('10:12', org, '10:12'),
      ('10:13', org, '10:12'),
      ('10:14', org, '11:1'),
      // Брентон: просьба Товии отпустить его — отдельный стих 8.
      ('10:7', greek, '10:7'),
      ('10:8', greek, '10:7'),
      ('10:9', greek, '10:8'),
      ('10:13', greek, '10:12'),
    ]) {
      expect(
        vs.toCanonical(at('TOB $own'), scheme),
        at('TOB $common'),
        reason: '$scheme $own',
      );
    }
  });

  group('between', () {
    test('keeps the verse an English one shares with another', () {
      // Английские Тов 5:8 и Сир 33:16 вмещают по два греческих стиха.
      for (final (from, own, to, there) in [
        (org, 'TOB 5:8', rso, 'TOB 5:8'),
        (org, 'TOB 5:9', rso, 'TOB 5:9'),
        (rso, 'TOB 5:9', org, 'TOB 5:9'),
        (org, 'SIR 33:16', rso, 'SIR 33:15'),
        (org, 'SIR 33:17', rso, 'SIR 33:16'),
        (rso, 'PSA 50:1', rsc, 'PSA 50:1'),
        (rso, 'PSA 50:2', rsc, 'PSA 50:2'),
      ]) {
        expect(vs.between(at(own), from, to), at(there), reason: '$from $own');
      }
    });

    // Общий стих вмещает по нескольку стихов с обеих сторон, а номер чужого
    // стиха совпадает.
    test('opens the verse the tables link in the Vulgate and Proverbs', () {
      for (final (from, own, to, there) in [
        (vul, 'SIR 23:12', rso, 'SIR 23:11'),
        (vul, 'SIR 23:13', rso, 'SIR 23:12'),
        (vul, 'SIR 23:14', rso, 'SIR 23:13'),
        (vul, 'SIR 26:26', rso, 'SIR 26:25'),
        (vul, 'SIR 26:27', rso, 'SIR 26:26'),
        (rso, 'SIR 31:13', vul, 'SIR 31:12'),
        (rso, 'SIR 31:14', vul, 'SIR 31:13'),
        (rso, 'SIR 38:34', vul, 'SIR 38:33'),
        (rso, 'SIR 38:35', vul, 'SIR 38:34'),
        (rso, 'SIR 47:20', vul, 'SIR 47:19'),
        (rso, 'SIR 47:21', vul, 'SIR 47:20'),
        (vul, 'TOB 14:10', rso, 'TOB 14:9'),
        (vul, 'JDT 16:10', rso, 'JDT 16:8'),
        for (final from in [org, rsc, vul]) ...[
          (from, 'PRO 13:14', rso, 'PRO 13:15'),
          (from, 'PRO 18:8', rso, 'PRO 18:9'),
        ],
        (lxx, 'PRO 13:14', rso, 'PRO 13:15'),
        // «Ленивого низлагает страх» — у Септуагинты и Синодального.
        (lxx, 'PRO 18:8', rso, 'PRO 18:8'),
        (rso, 'PRO 18:8', lxx, 'PRO 18:8'),
        // Прем 6:1 Вульгаты — «melior est sapientia quam vires», вставка.
        (org, 'WIS 6:1', vul, 'WIS 6:2'),
      ]) {
        expect(vs.between(at(own), from, to), at(there), reason: '$from $own');
        expect(Versification.former.between(at(own), from, to), isNull);
      }
      // Прочие пути уже ведут верно.
      expect(vs.between(at('SIR 23:1'), vul, rso), isNull);
      expect(vs.between(at('PRO 13:13'), rsc, rso), isNull);
    });

    // Канон делит свой стих между соседями, и номера верить нельзя.
    test('no verse of the Vulgate opens beside its own in Sirach', () {
      final books = [n('TOB'), n('JDT'), n('WIS'), n('SIR')];
      for (final (from, to) in [(vul, rso), (rso, vul), (vul, org)]) {
        for (final book in books) {
          for (final MapEntry(key: chapter, value: last)
              in vs.lastVerses(from, book).entries) {
            for (var verse = 1; verse <= last; verse++) {
              final ref = VerseRef(book, chapter, verse);
              final links = vs.versesIn(ref, from, to);
              if (links.isEmpty) {
                continue;
              }
              final canonical = vs.toCanonical(ref, from);
              final kept =
                  verse <= (vs.lastVerses(to, book)[chapter] ?? 0) &&
                  vs.toCanonical(ref, to) == canonical;
              final there =
                  vs.between(ref, from, to) ??
                  (kept ? ref : vs.fromCanonical(canonical, to));
              expect(links, contains(there), reason: '$from $ref in $to');
            }
          }
        }
      }
    });

    test('leaves every other verse to the common numbering', () {
      expect(vs.between(at('TOB 5:10'), org, rso), isNull);
      expect(vs.between(at('GEN 1:1'), org, rso), isNull);
      expect(vs.between(at('TOB 5:9'), org, eng), isNull);
      expect(vs.between(at('TOB 5:8'), eng, rso), isNull);
      expect(vs.between(at('TOB 5:0'), org, rso), isNull);
      expect(vs.between(at('2CH 36:25'), rsc, org), isNull);
    });

    // Каждый ответ делит текст с вопросом, и в обратную сторону — тоже. Стих,
    // которого у другой стороны нет, открывается рядом: такие названы.
    test('answers with a verse of the same text', () {
      const schemes = [org, rso, rsc, lxx, vul];
      final alone = <String>{};
      for (final from in schemes) {
        for (final to in schemes.where((to) => to != from)) {
          for (final info in BookCatalog.all) {
            for (final MapEntry(key: chapter, value: last)
                in vs.lastVerses(from, info.number).entries) {
              for (var verse = 1; verse <= last; verse++) {
                final ref = VerseRef(info.number, chapter, verse);
                final there = vs.between(ref, from, to);
                if (there == null || there.verse == 0) {
                  continue;
                }
                final links = vs.versesIn(ref, from, to);
                if (links.isEmpty) {
                  alone.add('${from.name} ${info.silCode} $chapter:$verse');
                  continue;
                }
                expect(links, contains(there), reason: '$from $ref in $to');
              }
            }
          }
        }
      }
      expect(alone, {
        'org TOB 14:10',
        'rso TOB 5:8',
        'rso TOB 14:11',
        'rso SIR 3:26',
        // Послания отдельной книгой у Вульгаты нет, это Варух 6.
        'vul LJE 1:15',
        'vul LJE 1:16',
        'vul LJE 1:43',
        'vul TOB 13:20',
        'vul WIS 6:1',
        'vul SIR 2:10',
        'vul SIR 3:28',
        'vul SIR 15:15',
        'vul SIR 20:19',
        'vul SIR 29:21',
        'vul SIR 31:34',
      });
    });

    test('a verse the common numbering loses is named by its own', () {
      expect(vs.lostVerse(at('TOB 5:8'), org), isNull);
      expect(vs.lostVerse(at('TOB 5:9'), org), at('TOB 5:9'));
      expect(vs.lostVerse(at('TOB 5:9'), rso), at('TOB 5:9'));
      expect(vs.lostVerse(at('GEN 1:1'), org), isNull);
      expect(vs.lostVerse(at('TOB 5:9'), eng), isNull);
    });

    test('and so is a verse of the second Tobit', () {
      final second = VerseRef(n('TBS'), 5, 9);
      expect(vs.lostMainVerse(second), at('TOB 5:9'));
      expect(vs.lostMainVerse(VerseRef(n('TBS'), 5, 8)), isNull);
      expect(vs.secondBetween(at('TOB 5:9'), rso, n('TBS')), second);
      expect(vs.secondBetween(at('TOB 5:10'), rso, n('TBS')), isNull);
      expect(vs.secondBetween(at('GEN 1:1'), rso, n('TBS')), isNull);
    });
  });

  test('the former tables show what a place saved before them did', () {
    final was = Versification.former;
    for (final (from, own, to, there) in [
      (eng, '2CO 13:13', rso, '2CO 13:13'),
      (rso, '2CO 13:13', eng, '2CO 13:13'),
      (eng, 'PSA 116:11', rso, 'PSA 115:1'),
      (rso, 'DAN 3:54', eng, 'S3Y 1:33'),
      (eng, 'TOB 10:8', rso, 'TOB 10:7'),
      (eng, '2ES 14:20', rso, '2ES 14:20'),
      (org, 'S3Y 1:54', eng, 'S3Y 1:54'),
      (eng, 'GEN 1:1', rso, 'GEN 1:1'),
    ]) {
      expect(
        was.fromCanonical(was.toCanonical(at(own), from), to),
        at(there),
        reason: '$from $own in $to',
      );
    }
  });

  test('chapters numbered anew are known', () {
    for (final chapter in [
      'PSA 115:1',
      'PSA 116:1',
      '2CO 13:1',
      '2ES 14:1',
      '2ES 16:1',
      'TOB 10:1',
      'TOB 11:1',
      'DAN 3:1',
      'S3Y 1:1',
      'ISA 8:23',
    ]) {
      expect(Versification.isRenumbered(at(chapter)), isTrue, reason: chapter);
    }
    expect(Versification.isRenumbered(at('2CO 12:1')), isFalse);
  });

  test('every verse that another count now shows elsewhere is in a chapter '
      'numbered anew', () {
    final was = Versification.former;
    final files = VerseScheme.values.where((scheme) => scheme.inFiles);
    final missed = <String>{};
    void check(VerseRef verse, String way, Object? now, Object? before) {
      if (now != before && !Versification.isRenumbered(verse)) {
        missed.add('${verse.book} ${verse.chapter} $way');
      }
    }

    for (final BookInfo(number: book) in BookCatalog.all) {
      for (final from in files) {
        for (final MapEntry(key: chapter, value: last)
            in vs.lastVerses(from, book).entries) {
          for (var number = 1; number <= last; number++) {
            final verse = VerseRef(book, chapter, number);
            for (final to in files) {
              // Стих под тем же номером на том же месте канона остаётся.
              VerseRef there(Versification tables) {
                final canonical = tables.toCanonical(verse, from);
                final kept =
                    number <= (vs.lastVerses(to, book)[chapter] ?? 0) &&
                    tables.toCanonical(verse, to) == canonical;

                return tables.between(verse, from, to) ??
                    (kept ? verse : tables.fromCanonical(canonical, to));
              }

              check(verse, '$from $to', there(vs), there(was));
            }
          }
        }
      }
      if (BookSchemes.secondBooks.contains(book)) {
        for (final MapEntry(key: chapter, value: last)
            in vs.lastVerses(eng, book).entries) {
          for (var number = 1; number <= last; number++) {
            final verse = VerseRef(book, chapter, number);
            (VerseRef?, VerseRef?) pair(Versification tables) =>
                (tables.mainPlaceOf(verse), tables.lostMainVerse(verse));
            check(verse, 'pair', pair(vs), pair(was));
          }
        }
      }
    }

    expect(missed, isEmpty);
  });

  test('the former tables lead through the canon only', () {
    final was = Versification.former;
    expect(vs.between(at('SIR 33:16'), org, rso), isNotNull);
    expect(was.between(at('SIR 33:16'), org, rso), isNull);
    expect(was.secondBetween(at('TOB 5:9'), rso, n('TBS')), isNull);
    expect(was.lostMainVerse(VerseRef(n('TBS'), 5, 9)), isNull);
    expect(was.mainPlaceOf(const VerseRef(341, 3, 69)), at('S3Y 1:47'));
    expect(vs.mainPlaceOf(const VerseRef(341, 3, 69)), at('S3Y 1:49'));
  });

  test('a range of the Song keeps its order in a Bible that holds it in '
      'Daniel', () {
    // У Вульгаты престол и бездны стоят в другом порядке: 3:55 и 3:54.
    final schemes = BookSchemes(schemes: {n('DAN'): vul});
    expect(vs.isReordered(at('S3Y 1:32'), schemes), isTrue);
    expect(
      vs.segmentsIn(
        at('S3Y 1:32'),
        at('S3Y 1:33'),
        schemes,
        placeOf: (ref) => vs.fromCanonical(ref, vul, within: n('DAN')),
        sourceOf: (place) => vs.toCanonical(place, vul),
      ),
      [(first: at('DAN 3:54'), last: at('DAN 3:55'))],
    );
    // 45–47: росы (68) и «мороз» (71) порознь.
    expect(
      vs.segmentsIn(
        at('S3Y 1:46'),
        at('S3Y 1:47'),
        schemes,
        placeOf: (ref) => vs.fromCanonical(ref, vul, within: n('DAN')),
        sourceOf: (place) => vs.toCanonical(place, vul),
      ),
      [
        (first: at('DAN 3:68'), last: at('DAN 3:68')),
        (first: at('DAN 3:71'), last: at('DAN 3:71')),
      ],
    );
  });

  test('a range of another numbering goes by its own verses', () {
    // Синодальный Дан 3:59 — KJV 36: в диапазон 57–58 он не входит, хотя
    // стоит между 35 и 37. А 58 и 59 — подряд, только наоборот.
    const kjv = BookSchemes();
    List<({VerseRef first, VerseRef last})> pieces(String from, String to) =>
        vs.segmentsIn(at(from), at(to), kjv, numbering: rso);
    expect(pieces('DAN 3:57', 'DAN 3:58'), [
      (first: at('S3Y 1:35'), last: at('S3Y 1:35')),
      (first: at('S3Y 1:37'), last: at('S3Y 1:37')),
    ]);
    expect(pieces('DAN 3:58', 'DAN 3:59'), [
      (first: at('S3Y 1:36'), last: at('S3Y 1:37')),
    ]);
  });

  test('a range keeps a chapter whose length its numbering does not know', () {
    // Длины у `rsc` есть только у нескольких глав Сираха и Товита, а Сир 34
    // и Тов 12 — общие: из диапазона они не выпадают.
    for (final (from, to, first, last) in [
      ('SIR 33:16', 'SIR 35:3', 'SIR 33:16', 'SIR 35:3'),
      ('TOB 11:18', 'TOB 13:3', 'TOB 12:1', 'TOB 13:3'),
    ]) {
      final pieces = vs.segmentsIn(
        at(from),
        at(to),
        BookSchemes(schemes: {at(from).book: eng}),
        numbering: rsc,
      );
      expect(
        pieces.any(
          (piece) =>
              (piece.first == at(first) ||
                  piece.first.chapter < at(first).chapter) &&
              piece.last == at(last),
        ),
        isTrue,
        reason: '$from–$to: $pieces',
      );
    }
  });

  test('a range keeps its order in a book whose verses stand otherwise', () {
    List<String> pieces(String from, String to, VerseScheme scheme) => [
      for (final (:first, :last) in vs.segmentsIn(
        at(from),
        at(to),
        BookSchemes(schemes: {at(from).book: scheme}),
      ))
        '${first.chapter}:${first.verse}-${last.chapter}:${last.verse}',
    ];
    // Конец Послания к Римлянам Синодальный ставит в главу 14.
    expect(pieces('ROM 16:24', 'ROM 16:27', rso), [
      '16:24-16:24',
      '14:24-14:26',
    ]);
    expect(pieces('SIR 12:6', 'SIR 12:7', vul), ['12:7-12:7', '12:5-12:5']);
    // Книга, где порядок тот же, — два конца.
    expect(pieces('ROM 16:20', 'ROM 16:27', eng), ['16:20-16:27']);
    expect(pieces('GEN 1:1', 'GEN 50:26', rso), ['1:1-50:26']);
  });

  test('a range named by an edition keeps all its verses and no others', () {
    List<String> pieces(
      String from,
      String to,
      VerseScheme numbering, [
      BookSchemes schemes = const BookSchemes(),
    ]) => [
      for (final (:first, :last) in vs.segmentsIn(
        at(from),
        at(to),
        schemes,
        numbering: numbering,
      ))
        '${show(first)}-${show(last)}',
    ];
    // Синодальные 7:16–19 — это 16, 17, 16 и 17 английские.
    expect(pieces('SIR 7:16', 'SIR 7:18', rso), ['SIR 7:16-SIR 7:17']);
    expect(pieces('SIR 7:17', 'SIR 7:18', rso), ['SIR 7:16-SIR 7:17']);
    // Песнь трёх отроков у KJV — своя книга.
    for (final scheme in [rso, vul]) {
      expect(pieces('DAN 3:23', 'DAN 3:91', scheme), [
        'DAN 3:23-DAN 3:24',
        'S3Y 1:1-S3Y 1:68',
      ]);
    }
    // Сусанна и Вил — тоже.
    expect(pieces('DAN 13:64', 'DAN 14:2', rso), [
      'SUS 1:64-SUS 1:64',
      'BEL 1:1-BEL 1:2',
    ]);
    // Псалмы 115 и 147 Вульгаты кончаются стихами 10 и 9.
    for (final scheme in [eng, lxx, rso]) {
      final schemes = BookSchemes(schemes: {n('PSA'): scheme});
      final own = scheme != eng;
      expect(pieces('PSA 115:10', 'PSA 116:1', vul, schemes), [
        if (own) 'PSA 115:10-PSA 116:1' else 'PSA 116:19-PSA 117:1',
      ]);
      expect(pieces('PSA 147:9', 'PSA 148:1', vul, schemes), [
        if (own) 'PSA 147:9-PSA 148:1' else 'PSA 147:20-PSA 148:1',
      ]);
    }
    // Стих дальше последнего в своей таблице начинает диапазон, а не выпадает.
    expect(pieces('SIR 19:29', 'SIR 20:1', rso), [
      'SIR 19:29-SIR 19:29',
      'SIR 20:2-SIR 20:2',
    ]);
    // Номеров 32:1–12, 32:14 и 46:4–13 у Септуагинты нет; слова общих
    // 39:4–13 она пропускает, и диапазон вокруг них цел.
    expect(pieces('JER 46:1', 'JER 46:16', lxx), ['JER 39:1-JER 39:16']);
    expect(pieces('JER 31:44', 'JER 32:16', lxx), [
      'JER 48:44-JER 48:44',
      'JER 25:13-JER 25:13',
      'JER 25:15-JER 25:16',
    ]);
  });

  test('no range named by an edition runs backwards', () {
    for (final numbering in [org, rso, rsc, lxx, vul]) {
      for (final book in [for (final info in BookCatalog.all) info.number]) {
        VerseRef? previous;
        for (final MapEntry(key: chapter, value: last)
            in vs.lastVerses(numbering, book).entries) {
          for (var verse = 1; verse <= last; verse++) {
            final ref = VerseRef(book, chapter, verse);
            for (final (:first, :last) in vs.segmentsIn(
              previous ?? ref,
              ref,
              const BookSchemes(),
              numbering: numbering,
            )) {
              expect(
                first.book == last.book &&
                    (first.chapter < last.chapter ||
                        first.chapter == last.chapter &&
                            first.verse <= last.verse),
                isTrue,
                reason: '$numbering $previous–$ref: $first–$last',
              );
            }
            previous = ref;
          }
        }
      }
    }
  });

  test('no range of a chapter runs backwards', () {
    for (final scheme in VerseScheme.values.where((s) => s.inFiles)) {
      for (final book in [for (final info in BookCatalog.all) info.number]) {
        final schemes = BookSchemes(schemes: {book: scheme});
        for (final MapEntry(key: chapter, value: last)
            in vs.lastVerses(eng, book).entries) {
          for (var verse = 1; verse < last; verse++) {
            for (final piece in vs.segmentsIn(
              VerseRef(book, chapter, verse),
              VerseRef(book, chapter, verse + 1),
              schemes,
            )) {
              expect(
                piece.first.book == piece.last.book &&
                    (piece.first.chapter, piece.first.verse) !=
                        (piece.last.chapter, piece.last.verse) &&
                    (piece.last.chapter < piece.first.chapter ||
                        piece.last.chapter == piece.first.chapter &&
                            piece.last.verse < piece.first.verse),
                isFalse,
                reason: '$scheme $book $chapter:$verse $piece',
              );
            }
          }
        }
      }
    }
  });

  test('a chapter scheme does not lead past the end of the text', () {
    // Дан 3 Винокурова кончается стихом 97, а общий 4:1 у Вульгаты — 3:98.
    final daniel = at('DAN 4:1').book;
    BookSchemes with3(int last) => BookSchemes(
      schemes: {daniel: rso},
      chapters: {
        daniel: const {3: vul, 4: lxx},
      },
      lastVerses: {
        daniel: {3: last, 4: 37},
      },
    );
    expect(vs.fromCanonicalIn(at('DAN 4:1'), with3(97)), at('DAN 4:1'));
    expect(vs.fromCanonicalIn(at('DAN 4:1'), with3(100)), at('DAN 3:98'));
    expect(vs.fromCanonicalIn(at('DAN 3:30'), with3(97)), at('DAN 3:97'));
  });

  // «Ленивого низлагает страх» греческого текста и «слова наушника»
  // еврейского стоят под одним номером: место общее, текст — нет (#89).
  test('Proverbs 18:8 of the Septuagint shares no text with 18:8', () {
    final verse = at('PRO 18:8');
    for (final other in [VerseScheme.eng, VerseScheme.org, VerseScheme.rsc]) {
      for (final (from, to) in [
        (VerseScheme.lxx, other),
        (other, VerseScheme.lxx),
      ]) {
        final reason = '${from.name} → ${to.name}';
        expect(vs.versesIn(verse, from, to), isEmpty, reason: reason);
        expect(
          vs.fromCanonical(vs.toCanonical(verse, from), to),
          verse,
          reason: reason,
        );
      }
    }
    expect(vs.versesIn(verse, VerseScheme.lxx, VerseScheme.rso), [verse]);
  });

  // «Но не всегда будет мрак там, где теперь он сгустел» — его 8:23.
  test('Isaiah 8:23 of Vinokurov goes by its own words', () {
    final isaiah = n('ISA');
    final own = BookSchemes(
      schemes: {isaiah: rsc},
      chapters: {
        isaiah: const {8: greekalt},
      },
      lastVerses: {
        isaiah: const {8: 23, 9: 21},
      },
    );
    expect(vs.toCanonicalIn(at('ISA 8:23'), own), at('ISA 8:22'));
    // Остальной текст английского 9:1 — у него тоже 9:1, и стих остаётся там.
    for (final (common, there) in [
      ('ISA 8:21', 'ISA 8:21'),
      ('ISA 8:22', 'ISA 8:22'),
      ('ISA 9:1', 'ISA 9:1'),
      ('ISA 9:2', 'ISA 9:2'),
    ]) {
      expect(vs.fromCanonicalIn(at(common), own), at(there), reason: common);
      expect(
        vs.placeIn(
          own,
          isaiah,
          (scheme) =>
              vs.between(at(common), eng, scheme) ??
              vs.fromCanonical(at(common), scheme),
          canonical: at(common),
        ),
        at(there),
        reason: common,
      );
    }
    for (final scheme in [rsc, rso, lxx]) {
      expect(vs.versesIn(at('ISA 8:22'), scheme, greekalt), [
        at('ISA 8:22'),
        at('ISA 8:23'),
      ], reason: scheme.name);
      expect(vs.versesIn(at('ISA 8:23'), greekalt, scheme), [
        at('ISA 8:22'),
      ], reason: scheme.name);
    }
  });

  test('Tobit 10 of Vinokurov goes by its own words', () {
    const own = VerseScheme.greekalt;
    for (final (verse, common) in [
      ('TOB 10:8', 'TOB 10:7'),
      ('TOB 10:9', 'TOB 10:8'),
      ('TOB 10:12', 'TOB 10:12'),
      ('TOB 10:13', 'TOB 10:12'),
      ('TOB 10:14', 'TOB 11:1'),
      ('TOB 11:1', 'TOB 11:1'),
    ]) {
      expect(vs.toCanonical(at(verse), own), at(common), reason: verse);
    }
    expect(vs.fromCanonical(at('TOB 10:9'), own), at('TOB 10:9'));
    // «Товия отправился» — 10:14, а в 11:1 путники уже под Ниневией.
    expect(vs.fromCanonical(at('TOB 11:1'), own), at('TOB 10:14'));
  });
}
