import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

final vs = Versification.standard;

const eng = VerseScheme.eng;
const org = VerseScheme.org;
const rso = VerseScheme.rso;
const rsc = VerseScheme.rsc;
const lxx = VerseScheme.lxx;
const vul = VerseScheme.vul;
const greek = VerseScheme.greek;

const newTestament = {
  'MAT', 'MRK', 'LUK', 'JHN', 'ACT', 'ROM', '1CO', '2CO', 'GAL', //
  'EPH', 'PHP', 'COL', '1TH', '2TH', '1TI', '2TI', 'TIT', 'PHM', //
  'HEB', 'JAS', '1PE', '2PE', '1JN', '2JN', '3JN', 'JUD', 'REV',
};

/// Место `PSA 9:22`.
VerseRef at(String text) {
  final match = RegExp(r'^([A-Z0-9]{3}) (\d+):(\d+)$').firstMatch(text)!;

  return VerseRef(
    BookCatalog.numberOfCode(match[1]!)!,
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}

String show(VerseRef ref) =>
    '${BookCatalog.codeOf(ref.book)} ${ref.chapter}:${ref.verse}';

/// Стихи схемы [to], которые делят текст со стихом [ref] схемы [from].
List<String> linked(
  String ref,
  VerseScheme from,
  VerseScheme to, {
  ManassehHome manasseh = ManassehHome.book,
  ManassehHome toManasseh = ManassehHome.book,
}) => [
  for (final verse in vs.versesIn(
    at(ref),
    from,
    to,
    manasseh: manasseh,
    toManasseh: toManasseh,
  ))
    show(verse),
];

void main() {
  test('a verse that holds several gives them all', () {
    expect(linked('REV 13:1', rso, eng), ['REV 12:18', 'REV 13:1']);
    expect(linked('PSA 9:22', rso, eng), ['PSA 10:1']);
    expect(linked('PSA 113:9', rso, eng), ['PSA 115:1']);
    expect(linked('PSA 114:8', rso, eng), ['PSA 116:8', 'PSA 116:9']);
    expect(linked('PSA 13:6', org, eng), ['PSA 13:5', 'PSA 13:6']);
    expect(linked('1SA 20:42', eng, org), ['1SA 20:42', '1SA 21:1']);
    expect(linked('1KI 22:43', eng, org), ['1KI 22:43', '1KI 22:44']);
    expect(linked('1CH 12:4', eng, org), ['1CH 12:4', '1CH 12:5']);
    expect(linked('ISA 63:19', org, eng), ['ISA 63:19', 'ISA 64:1']);
    expect(linked('PSA 87:1', eng, rso), ['PSA 86:1', 'PSA 86:2']);
    expect(linked('EXO 38:27', greek, eng), [
      'EXO 40:30',
      'EXO 40:31',
      'EXO 40:32',
    ]);
  });

  test('the same number is not a link: another text stays out', () {
    for (final scheme in [rso, rsc, vul]) {
      expect(linked('ISA 64:2', scheme, eng), ['ISA 64:2']);
      expect(linked('ISA 64:1', scheme, eng), ['ISA 64:1']);
    }
    // Исх 36:9 Септуагинты — о ефоде, Исх 39:2 канона.
    expect(linked('EXO 36:9', lxx, eng), ['EXO 39:2']);
    expect(linked('JER 33:1', lxx, eng), ['JER 26:1']);
    expect(linked('DAN 4:1', vul, eng), ['DAN 4:4']);
    expect(linked('MAT 17:15', vul, eng), ['MAT 17:16']);
  });

  test('a verse of its own answers with itself', () {
    for (final to in [org, rso, rsc, lxx, vul]) {
      expect(linked('JHN 3:16', eng, to), ['JHN 3:16'], reason: to.name);
      expect(linked('JHN 3:16', to, eng), ['JHN 3:16'], reason: to.name);
    }
  });

  test('a text with two addresses answers with both', () {
    // Вар 6:2 — соседний стих: строка SIL стих в стих сюда не попадает.
    expect(linked('LJE 1:3', rso, eng), ['BAR 6:3', 'LJE 1:3']);
    expect(linked('LJE 1:61', rso, eng), ['BAR 6:62', 'LJE 1:62']);
    expect(linked('LJE 1:62', rso, eng), ['BAR 6:63', 'LJE 1:63']);
    expect(linked('DAN 3:52', rso, eng), containsAll(['S3Y 1:29', 'S3Y 1:30']));
  });

  test('the Letter of Jeremiah has both addresses in schemes of the canon', () {
    final letter = BookCatalog.numberOfCode('LJE')!;
    final baruch = BookCatalog.numberOfCode('BAR')!;
    List<VerseRef> links(int book, int verse, VerseScheme a, VerseScheme b) =>
        vs.versesIn(VerseRef(book, book == baruch ? 6 : 1, verse), a, b);
    // Послание у издания — глава Варуха или своя книга, а толкования
    // в английском счёте хранят его то так, то этак.
    for (final (scheme, books) in [
      (VerseScheme.greek, [letter, baruch]),
      (VerseScheme.greekalt, [letter, baruch]),
      (VerseScheme.engalt, [baruch]),
      (VerseScheme.engalt2, [letter, baruch]),
      (VerseScheme.vul, [baruch]),
    ]) {
      for (var verse = 1; verse <= 72; verse++) {
        for (final book in books) {
          final found = links(book, verse, scheme, VerseScheme.eng);
          final reason = '${scheme.name} $book $verse';
          expect(found, isNotEmpty, reason: reason);
          expect(
            {
              for (final ref in found)
                if (ref.book == letter) ref.verse,
            },
            {
              for (final ref in found)
                if (ref.book == baruch) ref.verse,
            },
            reason: reason,
          );
          // И обратно: стих толкования с любым адресом ведёт сюда.
          for (final ref in found) {
            expect(
              links(ref.book, ref.verse, VerseScheme.eng, scheme),
              contains(VerseRef(book, book == baruch ? 6 : 1, verse)),
              reason: '$reason ← ${ref.book}',
            );
          }
        }
      }
    }
  });

  test('an insertion shares its text only with the same insertion', () {
    // Сир 1:14 Синодального — по латинскому тексту, 1:13 его не вмещает.
    expect(linked('SIR 1:14', rso, org), isEmpty);
    expect(linked('SIR 1:14', rso, eng), isEmpty);
    expect(linked('SIR 1:13', org, rso), ['SIR 1:13']);
    // Эти две есть и в Синодальном, и в английском, в греческом их нет.
    expect(linked('SIR 23:37', rso, eng), ['SIR 23:28']);
    expect(linked('SIR 23:28', eng, rso), ['SIR 23:37']);
    expect(linked('LJE 1:1', rso, eng), ['BAR 6:1', 'LJE 1:1']);
    expect(linked('BAR 6:1', eng, rso), ['LJE 1:1']);
    for (final (ref, scheme) in [
      ('SIR 23:37', rso),
      ('SIR 23:28', eng),
      ('LJE 1:1', rso),
      ('BAR 6:1', eng),
    ]) {
      expect(linked(ref, scheme, org), isEmpty, reason: ref);
      expect(linked(ref, scheme, lxx), isEmpty, reason: ref);
    }
  });

  test('two sides that divide one text differently meet by their shares', () {
    // Английский Сир 23:16 вмещает греческие 16 и 17.
    expect(linked('SIR 23:20', rso, eng), ['SIR 23:16']);
    expect(linked('SIR 23:16', eng, rso), [
      'SIR 23:20',
      'SIR 23:21',
      'SIR 23:22',
    ]);
    // Греческий 17 — три стиха против двух, и поровну 23:22 («блудодействующий
    // в теле плоти своей») задел бы 23:17 («all bread is sweet»).
    expect(linked('SIR 23:22', rso, eng), ['SIR 23:16']);
    expect(linked('SIR 23:23', rso, eng), ['SIR 23:17']);
    expect(linked('SIR 23:17', eng, rso), ['SIR 23:23']);
    // Так же греческий 41:4: «для чего ты отвращаешься» — уже 41:4.
    expect(linked('SIR 41:5', rso, eng), ['SIR 41:3']);
    expect(linked('SIR 41:6', rso, eng), ['SIR 41:4']);
    expect(linked('SIR 41:7', rso, eng), ['SIR 41:4']);
    expect(linked('SIR 41:3', eng, rso), ['SIR 41:5']);
    expect(linked('SIR 41:4', eng, rso), ['SIR 41:6', 'SIR 41:7']);
    expect(linked('SIR 23:20', rso, org), ['SIR 23:16']);
    expect(linked('SIR 23:21', rso, org), ['SIR 23:17']);
    // Тов 7:8 общего счёта: три стиха греческого порядка, два Синодального.
    expect(linked('TOB 7:7', greek, rso), ['TOB 7:8']);
    expect(linked('TOB 7:8', greek, rso), ['TOB 7:8', 'TOB 7:9']);
    expect(linked('TOB 7:9', greek, rso), ['TOB 7:9']);
  });

  // Греческий 1:9 кончается словами о блудницах, и у русского, и у английского
  // они — начало следующего стиха.
  test('the Letter of Jeremiah 1:9-12 meets its own English verses', () {
    for (final verse in [9, 10, 11, 12]) {
      final russian = 'LJE 1:$verse';
      final there = ['BAR 6:${verse + 1}', 'LJE 1:${verse + 1}'];
      expect(linked(russian, rso, eng), there);
      for (final ref in there) {
        expect(linked(ref, eng, rso), [russian]);
      }
    }
    expect(linked('BAR 6:11', eng, org), ['LJE 1:9', 'LJE 1:10']);
  });

  // Даниил Вульгаты держит песнь в главе 3, а у английского она — отдельная
  // книга, где этот стих разделён.
  test('Daniel 3:52 of the Vulgate is the Song of the Three', () {
    expect(linked('DAN 3:52', vul, eng), ['S3Y 1:29', 'S3Y 1:30']);
  });

  test('the verse the Greek lacks does not meet another by its number', () {
    // Сир 23:28 Вульгаты — «oculi Domini multo plus lucidiores», а «gloria
    // magna est sequi Dominum» — 23:38.
    expect(linked('SIR 23:28', eng, vul), ['SIR 23:38']);
    // Схема `rsc` этой главы — счёт Уиклифа, где стихов столько же, сколько
    // у KJV.
    expect(linked('SIR 23:28', eng, rsc), ['SIR 23:28']);
    expect(linked('SIR 23:37', rso, rsc), ['SIR 23:28']);
    expect(linked('SIR 23:37', rso, vul), ['SIR 23:38']);
    expect(linked('SIR 23:28', vul, eng), isNot(contains('SIR 23:28')));
    expect(linked('SIR 23:37', rso, eng), ['SIR 23:28']);
    expect(linked('SIR 23:28', eng, rso), ['SIR 23:37']);
  });

  test('a verse the notes of SIL name but its lines do not', () {
    expect(linked('MAT 17:14', vul, eng), ['MAT 17:14', 'MAT 17:15']);
    expect(linked('MAT 17:15', eng, vul), ['MAT 17:14']);
    expect(linked('NUM 25:19', org, eng), ['NUM 26:1']);
    expect(linked('NUM 26:1', eng, org), ['NUM 25:19', 'NUM 26:1']);
  });

  test('what the Greek order does not have is not a link', () {
    // 37:24–28 — вес светильника и жертвенник курения.
    expect(linked('EXO 38:17', greek, eng), ['EXO 37:23']);
    expect(linked('EXO 37:25', eng, greek), isEmpty);
    // 39:12 — остаток золота, в каноне такого стиха нет.
    expect(linked('EXO 39:12', greek, eng), isEmpty);
    expect(linked('1KI 11:14', greek, eng), [
      '1KI 11:14',
      '1KI 11:23',
      '1KI 11:24',
    ]);
  });

  test('the prayer of Manasseh goes by its home, whatever the scheme', () {
    const in36 = ManassehHome.chronicles36;
    const in37 = ManassehHome.chronicles37;
    expect(linked('2CH 37:2', rso, eng, manasseh: in37), [
      'MAN 1:2',
      'MAN 1:3',
      'MAN 1:4',
      'MAN 1:5',
    ]);
    for (final scheme in [rso, rsc, eng, lxx, vul]) {
      for (var verse = 1; verse <= 12; verse++) {
        for (final (home, ref) in [
          (in37, '2CH 37:$verse'),
          (in36, '2CH 36:${23 + verse}'),
        ]) {
          expect(linked(ref, scheme, eng, manasseh: home, toManasseh: home), [
            ref,
          ], reason: '${scheme.name} ${home.name}');
          final there = linked(ref, scheme, eng, manasseh: home);
          expect(there, isNotEmpty, reason: '${scheme.name} $ref');
          for (final part in there) {
            expect(
              linked(part, eng, scheme, toManasseh: home),
              contains(ref),
              reason: '${scheme.name} $part',
            );
          }
        }
      }
    }
  });

  test('a book without a SIL code and a place out of the chapter', () {
    expect(
      vs.versesIn(const VerseRef(192, 1, 1), rso, eng),
      isEmpty,
      reason: 'о книге без кода таблицы не говорят',
    );
    expect(linked('GEN 1:32', rso, eng), isEmpty);
    expect(linked('PSA 3:0', eng, rso), isEmpty);
  });

  // Все стихи канонических и неканонических книг всех схем,
  // кроме книги MAN у `rso`: молитва у неё в 2 Пар 37.
  Iterable<VerseRef> versesOf(VerseScheme scheme) sync* {
    for (final book in BookCatalog.all) {
      if (scheme == rso && book.silCode == 'MAN') {
        continue;
      }
      for (final MapEntry(key: chapter, value: last)
          in vs.lastVerses(scheme, book.number).entries) {
        for (var verse = 1; verse <= last; verse++) {
          yield VerseRef(book.number, chapter, verse);
        }
      }
    }
  }

  // У `rso` молитва Манассии — 2 Пар 37, у прочих — своя книга.
  ManassehHome homeOf(VerseScheme scheme) =>
      scheme == rso ? ManassehHome.chronicles37 : ManassehHome.book;

  List<VerseRef> linksOfVerse(VerseRef ref, VerseScheme from, VerseScheme to) =>
      vs.versesIn(
        ref,
        from,
        to,
        manasseh: homeOf(from),
        toManasseh: homeOf(to),
      );

  // Связи всех стихов схемы [from] со стихами схемы [to].
  Map<VerseRef, List<VerseRef>> linksOf(VerseScheme from, VerseScheme to) => {
    for (final verse in versesOf(from)) verse: linksOfVerse(verse, from, to),
  };

  test('the New Testament of the two Synodal schemes is verse to verse', () {
    for (final verse in versesOf(rso)) {
      if (BookCatalog.byNumber(verse.book)?.silCode case final code?
          when newTestament.contains(code)) {
        expect(vs.versesIn(verse, rso, rsc), [verse], reason: show(verse));
        expect(vs.versesIn(verse, rsc, rso), [verse], reason: show(verse));
      }
    }
  });

  for (final from in VerseScheme.values) {
    test('${from.name}: a verse is linked to itself alone', () {
      linksOf(from, from).forEach((verse, there) {
        final own = there.where((other) => other.book == verse.book);
        if (own.any((other) => other != verse)) {
          fail('${show(verse)} → ${own.map(show)}');
        }
      });
    });

    test('${from.name}: links go both ways', () {
      for (final to in VerseScheme.values) {
        linksOf(from, to).forEach((verse, others) {
          for (final other in others) {
            if (!linksOfVerse(other, to, from).contains(verse)) {
              fail(
                '${to.name}: ${show(verse)} → ${show(other)}, а обратно нет',
              );
            }
          }
        });
      }
    });
  }
}
