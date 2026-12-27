// Разметка OSIS и HTML режется на строки по тегам, без пробелов на стыках.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

ZComRecord rec(int chapter, int verse, String text, {int? verseEnd}) =>
    ZComRecord(
      book: 10,
      chapter: chapter,
      verse: verse,
      verseEnd: verseEnd,
      text: text,
    );

typedef Row = (CommentPartKind, int, int, int?, String);

List<Row> rows(SplitArticles split) => [
  for (final p in split.parts)
    (p.kind, p.chapter, p.verse, p.verseEnd, osisToHtml(p.osis).html),
];

const comment = CommentPartKind.comment;
const bookArticle = CommentPartKind.bookArticle;
const chapterArticle = CommentPartKind.chapterArticle;

void main() {
  group('Clarke: verse label', () {
    test('chapter 1: the book article, then verse 1', () {
      final split = splitArticles([
        rec(
          1,
          1,
          '<div eID="a" type="x-p"/> <title type="x-s">Preface</title> '
          '<div sID="b" type="x-p"/> Every believer. <div eID="b" type="x-p"/>'
          ' <div sID="c" type="x-p"/> <hi type="bold">Verse 1</hi> '
          '<div eID="c" type="x-p"/> <div sID="d" type="x-p"/> God in the '
          'beginning.',
        ),
        rec(1, 2, '<hi type="bold">Verse 2</hi> The earth.'),
      ], ArticleMarker.verseLabel);

      expect(rows(split), [
        (bookArticle, 0, 0, null, '<h4>Preface</h4><p>Every believer.</p>'),
        (
          comment,
          1,
          1,
          null,
          '<p><b>Verse 1</b></p><p>God in the beginning.</p>',
        ),
        (comment, 1, 2, null, '<p><b>Verse 2</b> The earth.</p>'),
      ]);
      expect((split.split, split.whole, split.shifted), (1, 0, 0));
    });

    test('other chapters: the chapter article; Verse 10 is not Verse 1', () {
      final split = splitArticles([
        rec(
          2,
          1,
          '<title type="x-s">Introduction</title> The seventh day. '
          '<hi type="bold">Verse 1</hi> Thus the heavens.',
        ),
        rec(3, 1, '<title type="x-s">Introduction</title> Satan. '),
        rec(4, 10, '<hi type="bold">Verse 10</hi> Ten.'),
      ], ArticleMarker.verseLabel);

      expect(rows(split), [
        (
          chapterArticle,
          2,
          0,
          null,
          '<h4>Introduction</h4><p>The seventh day.</p>',
        ),
        (comment, 2, 1, null, '<p><b>Verse 1</b> Thus the heavens.</p>'),
        // Нет метки — вся запись введение.
        (chapterArticle, 3, 0, null, '<h4>Introduction</h4><p>Satan.</p>'),
        (comment, 4, 10, null, '<p><b>Verse 10</b> Ten.</p>'),
      ]);
      expect((split.split, split.whole), (1, 1));
    });

    test('verse 1 without a title stays a comment', () {
      final split = splitArticles([
        rec(5, 1, 'Text <hi type="bold">Verse 1</hi> more'),
      ], ArticleMarker.verseLabel);

      expect(rows(split).single.$1, comment);
      expect(split.split, 0);
    });
  });

  group('KD: reference to verse 1', () {
    test('a paragraph opened by a reference tag', () {
      final split = splitArticles([
        rec(
          1,
          1,
          '<title type="x-ms">GENERAL INTRODUCTION</title> Intro, see '
          '<reference osisRef="Gen.1.1">Gen 1:1</reference>. '
          '<div eID="a" type="x-p"/> <div sID="b" type="x-p"/> '
          '<reference osisRef="Gen.1.1">Gen 1:1</reference> '
          '<div eID="b" type="x-p"/> <div sID="c" type="x-p"/> In the '
          'beginning.',
        ),
        rec(
          1,
          2,
          '<reference osisRef="Gen.1.2-Gen.1.5">Gen 1:2-5</reference> Day.',
          verseEnd: 5,
        ),
      ], ArticleMarker.verseReference);

      expect(rows(split), [
        (
          bookArticle,
          0,
          0,
          null,
          '<h3>GENERAL INTRODUCTION</h3><p>Intro, see '
              '<a href="ref:GEN.1.1">Gen 1:1</a>.</p>',
        ),
        (
          comment,
          1,
          1,
          null,
          '<p><a href="ref:GEN.1.1">Gen 1:1</a></p><p>In the beginning.</p>',
        ),
        (
          comment,
          1,
          2,
          5,
          '<p><a href="ref:GEN.1.2-GEN.1.5">Gen 1:2-5</a> Day.</p>',
        ),
      ]);
      expect(split.split, 1);
    });

    test('a paragraph opened by a reference in plain text', () {
      final split = splitArticles([
        rec(
          3,
          1,
          '<title type="x-s">Introduction</title> <div sID="a" type="x-p"/>'
          'Text. <div eID="a" type="x-p"/> <div sID="b" type="x-p"/> '
          'Gen 3:1-3 <div eID="b" type="x-p"/> Comment.',
          verseEnd: 3,
        ),
      ], ArticleMarker.verseReference);

      expect(rows(split), [
        (chapterArticle, 3, 0, null, '<h4>Introduction</h4><p>Text.</p>'),
        (comment, 3, 1, 3, '<p>Gen 3:1-3</p><p>Comment.</p>'),
      ]);
    });

    test(
      'a reference inside the text or to another chapter does not split',
      () {
        final split = splitArticles([
          rec(
            3,
            1,
            '<title type="x-s">The Fall</title> <div sID="a" type="x-p"/>The '
            'serpent (<reference osisRef="Gen.3.1">Gen 3:1</reference>). '
            '<div eID="a" type="x-p"/> <div sID="b" type="x-p"/> '
            '<reference osisRef="Gen.2.1">Gen 2:1</reference> more',
          ),
        ], ArticleMarker.verseReference);

        expect(rows(split).single.$1, comment);
        expect(split.split, 0);
      },
    );

    test('introduction alone at verse 1: the comment moves to verse 1', () {
      final split = splitArticles([
        rec(2, 1, '<title type="x-s2">Psalm 2</title> About the psalm.'),
        rec(
          2,
          2,
          '<reference osisRef="Gen.2.1-Gen.2.3">Gen 2:1-3</reference> Why.',
          verseEnd: 3,
        ),
        rec(2, 4, '<reference osisRef="Gen.2.4">Gen 2:4</reference> He.'),
      ], ArticleMarker.verseReference);

      expect(rows(split).map((r) => (r.$1, r.$2, r.$3, r.$4)), [
        (chapterArticle, 2, 0, null),
        (comment, 2, 1, 3),
        (comment, 2, 4, null),
      ]);
      expect((split.split, split.whole, split.shifted), (0, 1, 1));
    });

    test('no marker and no shifted comment: verse 1 stays a comment', () {
      final split = splitArticles([
        rec(
          21,
          1,
          '<title type="x-s">BIRTH OF ISAAC</title> Vers. 1-7. Birth.',
          verseEnd: 7,
        ),
        rec(21, 8, 'Vers. 8-21. Expulsion.', verseEnd: 21),
        rec(22, 1, '<title type="x-s">Trial</title> Intro.'),
        rec(22, 2, '<reference osisRef="Gen.22.2">Gen 22:2</reference> x'),
      ], ArticleMarker.verseReference);

      expect(rows(split).map((r) => (r.$1, r.$2, r.$3, r.$4)), [
        (comment, 21, 1, 7),
        (comment, 21, 8, 21),
        (comment, 22, 1, null),
        (comment, 22, 2, null),
      ]);
    });
  });

  group('KD: the leading reference', () {
    final psa = parseOsisRef('Ps.1.1')!.start.book;
    ZComRecord psRec(int chapter, int verse, String text, {int? verseEnd}) =>
        ZComRecord(
          book: psa,
          chapter: chapter,
          verse: verse,
          verseEnd: verseEnd,
          text: text,
        );
    List<(CommentPartKind, int, int, int?)> places(SplitArticles split) => [
      for (final p in split.parts) (p.kind, p.chapter, p.verse, p.verseEnd),
    ];

    test('the comment takes the range of its leading reference', () {
      final split = splitArticles([
        psRec(
          5,
          3,
          '<reference osisRef="Ps.5.2-Ps.5.4">Psa 5:2-4</reference>'
          '<div type="x-p" sID="a"/> Comment.',
        ),
      ], ArticleMarker.verseReference);

      expect(places(split), [(comment, 5, 2, 4)]);
      expect(split.widened, 1);
    });

    test('Psalm 23: verse 1 with a title becomes the chapter article', () {
      final split = splitArticles([
        psRec(23, 1, '<title type="x-s2">The Good Shepherd</title> Intro.'),
        psRec(
          23,
          3,
          '<reference osisRef="Ps.23.1-Ps.23.3">Psa 23:1-3</reference>'
          '<div type="x-p" sID="a"/> The poet.',
        ),
        psRec(
          23,
          4,
          '<reference osisRef="Ps.23.4-Ps.23.5">Psa 23:4-5</reference>'
          '<div type="x-p" sID="b"/> Rod and staff.',
          verseEnd: 5,
        ),
      ], ArticleMarker.verseReference);

      expect(places(split), [
        (chapterArticle, 23, 0, null),
        (comment, 23, 1, 3),
        (comment, 23, 4, 5),
      ]);
      expect((split.widened, split.whole), (1, 1));
    });

    test('in chapter 1 verse 1 with a title becomes the book article', () {
      final split = splitArticles([
        psRec(1, 1, '<title type="x-s2">The Psalter</title> Intro.'),
        psRec(
          1,
          2,
          '<reference osisRef="Ps.1.1-Ps.1.3">Psa 1:1-3</reference>',
          verseEnd: 3,
        ),
      ], ArticleMarker.verseReference);

      expect(places(split), [(bookArticle, 0, 0, null), (comment, 1, 1, 3)]);
    });

    test('verse 1 without a title stays a comment', () {
      final split = splitArticles([
        psRec(7, 1, 'No title here.'),
        psRec(7, 2, '<reference osisRef="Ps.7.1-Ps.7.2">Psa 7:1-2</reference>'),
      ], ArticleMarker.verseReference);

      expect(places(split), [(comment, 7, 1, null), (comment, 7, 1, 2)]);
      expect((split.widened, split.whole), (1, 0));
    });

    test('a reference elsewhere or not covering the place is left alone', () {
      final split = splitArticles([
        // В другую главу.
        psRec(
          4,
          1,
          '<reference osisRef="Ps.1.1-Ps.1.9">Psa 1:1-9</reference> Moses.',
        ),
        // Уже места записи.
        psRec(
          35,
          21,
          '<reference osisRef="Ps.35.21-Ps.35.22">Psa 35:21-22</reference>',
          verseEnd: 29,
        ),
        // Не одна в первом абзаце.
        psRec(
          36,
          3,
          '<reference osisRef="Ps.36.2-Ps.36.4">Psa 36:2-4</reference> and '
          '<reference osisRef="Ps.36.5">Psa 36:5</reference>.',
        ),
        // Через главы.
        psRec(
          37,
          3,
          '<reference osisRef="Ps.37.1-Ps.38.2">Psa 37:1-38:2</reference>',
        ),
      ], ArticleMarker.verseReference);

      expect(places(split), [
        (comment, 4, 1, null),
        (comment, 35, 21, 29),
        (comment, 36, 3, null),
        (comment, 37, 3, null),
      ]);
      expect(split.widened, 0);
    });

    test('Clarke keeps the places of its records', () {
      final split = splitArticles([
        psRec(5, 3, '<reference osisRef="Ps.5.2-Ps.5.4">Psa 5:2-4</reference>'),
      ], ArticleMarker.verseLabel);

      expect(places(split), [(comment, 5, 3, null)]);
      expect(split.widened, 0);
    });
  });

  test('book and chapter records are articles', () {
    final split = splitArticles([
      rec(0, 0, '<div type="book"/> About the book'),
      rec(17, 0, 'v 1 Want of Water'),
      rec(17, 1, 'Comment'),
    ], ArticleMarker.verseReference);

    expect(rows(split).map((r) => (r.$1, r.$2, r.$3)), [
      (bookArticle, 0, 0),
      (chapterArticle, 17, 0),
      (comment, 17, 1),
    ]);
  });

  test('a split before nothing but milestones does not split', () {
    final split = splitArticles([
      rec(
        2,
        1,
        '<title type="x-s"> </title><div sID="a" type="x-p"/> '
        '<hi type="bold">Verse 1</hi> Text',
      ),
    ], ArticleMarker.verseLabel);

    // Перед меткой пусто: не статья. Метка есть — запись остаётся
    // толкованием, а не статьёй целиком.
    expect(rows(split).single.$1, comment);
    expect(split.split, 0);
  });

  group('boundaries read by hand', () {
    const intro =
        '<title type="x-s">Judah</title> <div sID="a" type="x-p"/>A sketch'
        '<note>Not of <hi type="italic">Joseph</hi>.</note>. '
        '<div eID="a" type="x-p"/> ';
    const verse =
        '<div sID="b" type="x-p"/><hi type="bold">About</hi> this time'
        '<note>After the sale.</note>, Judah went. <div eID="b" type="x-p"/>';
    final whole = rec(38, 1, '$intro$verse');
    final digest = recordDigest(whole.text);

    test('cut: the notes go with their text, the place is as given', () {
      final split = splitArticles(
        [whole, rec(38, 3, 'Next.')],
        ArticleMarker.verseReference,
        boundaries: [
          ArticleBoundary.cut(
            'Gen.38.1',
            digest,
            from: 'About this time',
            to: (1, 2),
          ),
        ],
      );

      expect(rows(split), [
        (
          chapterArticle,
          38,
          0,
          null,
          '<h4>Judah</h4><p>A sketch<sup>1</sup>.</p>'
              '<p><sup>1</sup> Not of <i>Joseph</i>.</p>',
        ),
        (
          comment,
          38,
          1,
          2,
          '<p><b>About</b> this time<sup>1</sup>, Judah went.</p>'
              '<p><sup>1</sup> After the sale.</p>',
        ),
        (comment, 38, 3, null, '<p>Next.</p>'),
      ]);
      expect((split.placed, split.split, split.whole), (1, 0, 0));
    });

    test('a whole article and a comment moved to verse 1', () {
      final next = rec(
        38,
        2,
        '<reference osisRef="Gen.38.1-Gen.38.9">Gen 38:1-9</reference>'
        '<div type="x-p" sID="a"/> Comment.',
      );
      final split = splitArticles(
        [whole, next],
        ArticleMarker.verseReference,
        boundaries: [
          ArticleBoundary.article('Gen.38.1', digest),
          ArticleBoundary.comment(
            'Gen.38.2',
            recordDigest(next.text),
            to: (1, 2),
          ),
        ],
      );

      // Место из границы, а не из ведущей ссылки.
      expect(rows(split).map((r) => (r.$1, r.$2, r.$3, r.$4)), [
        (chapterArticle, 38, 0, null),
        (comment, 38, 1, 2),
      ]);
      expect((split.placed, split.widened), (2, 0));
    });

    test('in chapter 1 the introduction is a book article', () {
      final first = rec(1, 1, whole.text);
      final split = splitArticles(
        [first],
        ArticleMarker.verseReference,
        boundaries: [
          ArticleBoundary.cut('Gen.1.1', digest, from: 'About', to: (1, 1)),
        ],
      );

      expect(rows(split).map((r) => (r.$1, r.$2, r.$3, r.$4)), [
        (bookArticle, 0, 0, null),
        (comment, 1, 1, null),
      ]);
    });

    void refused(List<ZComRecord> records, ArticleBoundary at, String why) {
      expect(
        () => splitArticles(
          records,
          ArticleMarker.verseReference,
          boundaries: [at],
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains(why),
          ),
        ),
      );
    }

    test('a changed, missing or unclear record stops the build', () {
      final cut = ArticleBoundary.cut(
        'Gen.38.1',
        digest,
        from: 'About',
        to: (1, 1),
      );
      refused(
        [rec(38, 1, whole.text.replaceFirst('went', 'goes'))],
        cut,
        'the record at Gen.38.1 changed',
      );
      refused([rec(38, 2, whole.text)], cut, 'no record at Gen.38.1');
      refused(
        [whole],
        ArticleBoundary.cut('Gen.38.1', digest, from: 'After', to: (1, 1)),
        '0 paragraphs',
      );
      // Два абзаца с тем же началом.
      final twice = '${whole.text} $verse';
      refused(
        [rec(38, 1, twice)],
        ArticleBoundary.cut(
          'Gen.38.1',
          recordDigest(twice),
          from: 'About',
          to: (1, 1),
        ),
        '2 paragraphs',
      );
    });

    test('a cut that changes the words is refused', () {
      // Граница внутри сноски: её хвост стал бы текстом.
      const text =
          '<title>T</title> <div sID="a" type="x-p"/>One<note>two '
          '<div sID="b" type="x-p"/>three <hi type="bold">Verse';
      expect(
        () => splitArticles(
          [rec(38, 1, '$text</hi></note>.')],
          ArticleMarker.verseReference,
          boundaries: [
            ArticleBoundary.cut(
              'Gen.38.1',
              recordDigest('$text</hi></note>.'),
              from: 'three',
              to: (1, 1),
            ),
          ],
        ),
        throwsStateError,
      );
    });

    test('the boundaries of KD: one per record, verses in order', () {
      expect(
        kdBoundaries.map((b) => b.verse).toSet(),
        hasLength(kdBoundaries.length),
      );
      for (final b in kdBoundaries) {
        final start = parseOsisRef(b.verse)!.start;
        final last = Versification.standard.lastVerses(
          VerseScheme.eng,
          start.book,
        )[start.chapter]!;
        expect(b.digest, matches(r'^[0-9a-f]{16}$'), reason: b.verse);
        if (b.to case (final from, final to)) {
          expect(from, 1, reason: b.verse);
          expect(to, inInclusiveRange(1, last), reason: b.verse);
        }
      }
    });

    test('after an introduction of KD the comment on verse 1 is read too', () {
      for (final (i, b) in kdBoundaries.indexed) {
        if (b.to == null) {
          final start = parseOsisRef(b.verse)!.start;
          final next = kdBoundaries[i + 1];
          final after = parseOsisRef(next.verse)!.start;
          expect(
            (after.book, after.chapter, after.verse, next.to?.$1),
            (start.book, start.chapter, 2, 1),
            reason: b.verse,
          );
        }
      }
    });
  });

  group('introductions moved by hand', () {
    SplitArticles moved(List<ZComRecord> records, List<ArticleMove> moves) =>
        splitArticles(records, ArticleMarker.verseReference, moves: moves);
    ArticleMove tail(
      ZComRecord record,
      String from,
      int to, {
      bool last = false,
    }) => ArticleMove.tail(
      'Gen.${record.chapter}.${record.verse}',
      recordDigest(record.text),
      from: from,
      to: to,
      last: last,
    );

    // Заголовок следующей главы приклеен к последнему абзацу толкования.
    final glued = rec(
      14,
      17,
      '<div sID="a" type="x-p"/> The priest<note>Of <hi type="italic">Salem'
      '</hi>.</note> blessed him. The Covenant - Genesis 15 '
      '<div eID="a" type="x-p"/> <div sID="b" type="x-p"/> A new word<note>In '
      'a vision.</note> came. <chapter eID="Gen.14"/> '
      '<div eID="b" type="x-p"/> ',
      verseEnd: 24,
    );
    const kept =
        '<p>The priest<sup>1</sup> blessed him.</p>'
        '<p><sup>1</sup> Of <i>Salem</i>.</p>';
    const taken =
        '<p>The Covenant - Genesis 15</p><p>A new word<sup>1</sup> '
        'came.</p><p><sup>1</sup> In a vision.</p>';

    test('a glued heading and its paragraphs go to the next chapter', () {
      final split = moved(
        [glued, rec(15, 1, 'After.')],
        [tail(glued, 'The Covenant', 15)],
      );

      expect(rows(split), [
        (comment, 14, 17, 24, kept),
        (chapterArticle, 15, 0, null, taken),
        (comment, 15, 1, null, '<p>After.</p>'),
      ]);
      expect(split.moved, 1);
    });

    test('before the article the chapter has, or after it', () {
      final records = [glued, rec(15, 0, 'Its own.'), rec(15, 1, 'After.')];

      expect(
        rows(moved(records, [tail(glued, 'The Covenant', 15)]))
            .map((r) => r.$5),
        [kept, taken, '<p>Its own.</p>', '<p>After.</p>'],
      );
      expect(
        rows(moved(records, [tail(glued, 'The Covenant', 15, last: true)]))
            .map((r) => r.$5),
        [kept, '<p>Its own.</p>', taken, '<p>After.</p>'],
      );
    });

    test('to a distant chapter, and to chapter 1 after the book article', () {
      final records = [
        rec(0, 0, 'The book.'),
        rec(1, 1, 'One.'),
        rec(2, 1, 'Two.'),
        glued,
      ];

      expect(
        rows(moved(records, [tail(glued, 'The Covenant', 1)]))
            .map((r) => (r.$1, r.$2, r.$5)),
        [
          (bookArticle, 0, '<p>The book.</p>'),
          (bookArticle, 0, taken),
          (comment, 1, '<p>One.</p>'),
          (comment, 2, '<p>Two.</p>'),
          (comment, 14, kept),
        ],
      );
      expect(
        rows(moved(records, [tail(glued, 'The Covenant', 2)]))
            .map((r) => (r.$1, r.$2)),
        [
          (bookArticle, 0),
          (comment, 1),
          (chapterArticle, 2),
          (comment, 2),
          (comment, 14),
        ],
      );
      // Без статьи о книге — перед главой 1.
      expect(
        rows(moved(records.sublist(1), [tail(glued, 'The Covenant', 1)]))
            .map((r) => (r.$1, r.$2))
            .take(2),
        [(bookArticle, 0), (comment, 1)],
      );
    });

    test('an article changes places with an introduction', () {
      final wrong = rec(
        15,
        1,
        '<title>Lament</title> <div sID="a" type="x-p"/>On 13. '
        '<div eID="a" type="x-p"/> <div sID="b" type="x-p"/>'
        '<reference osisRef="Gen.15.1">Gen 15:1</reference> After.',
      );
      final split = moved(
        [rec(13, 1, 'Text.'), glued, wrong],
        [
          tail(glued, 'The Covenant', 15),
          ArticleMove.article('Gen.15.1', recordDigest(wrong.text), to: 13),
        ],
      );

      expect(rows(split).map((r) => (r.$1, r.$2, r.$3)), [
        (chapterArticle, 13, 0),
        (comment, 13, 1),
        (comment, 14, 17),
        (chapterArticle, 15, 0),
        (comment, 15, 1),
      ]);
      expect(rows(split).first.$5, '<h4>Lament</h4><p>On 13.</p>');
      expect(rows(split)[3].$5, taken);
    });

    test('a cut inside emphasis and inside a heading', () {
      final emphasis = rec(
        5,
        17,
        'He says: <hi type="italic">a bonis viris. The decision.</hi> - Then.',
      );
      // Издание взяло последний абзац толкования в заголовок.
      final heading = rec(
        12,
        3,
        'Song. <title type="x-s2">Thus <hi type="italic">it</hi> closes. '
        'Oracles - 13</title> <div sID="a" type="x-p"/> Now.',
      );
      final split = moved(
        [emphasis, rec(6, 1, 'Six.'), heading, rec(13, 1, 'Next.')],
        [tail(emphasis, 'The decision', 6), tail(heading, 'Oracles', 13)],
      );

      expect(rows(split).map((r) => r.$5), [
        '<p>He says: <i>a bonis viris.</i></p>',
        '<p><i>The decision.</i> - Then.</p>',
        '<p>Six.</p>',
        '<p>Song.</p><p>Thus <i>it</i> closes.</p>',
        '<h5>Oracles - 13</h5><p>Now.</p>',
        '<p>Next.</p>',
      ]);
    });

    test('the place of the comment comes from its whole text', () {
      final range = rec(
        14,
        24,
        '<reference osisRef="Gen.14.17-Gen.14.24">Gen 14:17-24</reference>'
        '<div eID="a" type="x-p"/> The priest. The Covenant',
      );
      final split = moved(
        [range, rec(15, 1, 'After.')],
        [tail(range, 'The Covenant', 15)],
      );

      expect(rows(split).map((r) => (r.$1, r.$2, r.$3, r.$4)), [
        (comment, 14, 17, 24),
        (chapterArticle, 15, 0, null),
        (comment, 15, 1, null),
      ]);
    });

    test('a changed record or an unclear introduction stops the build', () {
      void refused(List<ZComRecord> records, ArticleMove move, String why) {
        expect(
          () => moved(records, [move]),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains(why),
            ),
          ),
          reason: why,
        );
      }

      final move = tail(glued, 'The Covenant', 15);
      final next = rec(15, 1, 'After.');
      refused(
        [rec(14, 17, glued.text.replaceFirst('new', 'old')), next],
        move,
        'the record at Gen.14.17 changed',
      );
      refused([next], move, 'no record at Gen.14.17');
      refused([glued], move, 'no chapter 15');
      refused([glued, next], tail(glued, 'A covenant', 15), '0 places');
      refused([glued, next], tail(glued, '. ', 15), '4 places');
      refused([glued, next], tail(glued, 'a vision', 15), 'is inside <note>');
      refused([glued, next], tail(glued, 'The priest', 15), 'nothing is left');
      refused(
        [glued, next],
        ArticleMove.article('Gen.14.17', recordDigest(glued.text), to: 15),
        'no article at Gen.14.17',
      );
    });

    test('the moves of KD start with the heading of the introduction', () {
      // Места, пропущенные при первом чтении (ревью #97): псалом 82 и Иов 28
      // стояли без введения, у Плача 2 заголовок и перевод остались в главе 1.
      expect(
        {
          for (final move in kdMoves)
            if (const {
              'Ps.81.11',
              'Job.27.19',
              'Lam.1.20',
            }.contains(move.verse))
              move.verse: (move.to, move.from),
        },
        {
          'Job.27.19': (28, 'Before we now pass on to the detailed exposition'),
          'Ps.81.11': (82, 'God’s Judgment upon the Gods of the Earth'),
          'Lam.1.20': (2, 'Lamentation over the Judgment of Destruction'),
        },
      );
    });

    test('the moves of KD: each names its record and another chapter', () {
      final froms = <(String, bool)>{};
      final targets = <(int, int)>{};
      for (final move in kdMoves) {
        final start = parseOsisRef(move.verse)!.start;
        final last = Versification.standard.lastVerses(
          VerseScheme.eng,
          start.book,
        );
        expect(move.digest, matches(r'^[0-9a-f]{16}$'), reason: move.verse);
        expect(move.to, isNot(start.chapter), reason: move.verse);
        expect(last, contains(move.to), reason: move.verse);
        expect(
          froms.add((move.verse, move.from == null)),
          isTrue,
          reason: move.verse,
        );
        expect(targets.add((start.book, move.to)), isTrue, reason: move.verse);
      }
    });
  });
}
