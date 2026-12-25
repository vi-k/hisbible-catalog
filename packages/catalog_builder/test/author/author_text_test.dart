import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

void main() {
  List<AuthorPiece> parse(String text, {int verse = 24}) {
    var id = 0;

    return parseAuthorVerse(text, verse: verse, footnote: (_) => ++id);
  }

  String markup(String text) => writeMarkup(parse(text).single.nodes);

  final cases = {
    'a number goes to the word before it': (
      'И в доме<S>3624</S> свет',
      'И в <w s="G3624">доме</w> свет',
    ),
    'numbers in a row add up': (
      'это<S>3778</S><S>1510</S>',
      '<w s="G3778 G1510">это</w>',
    ),
    'a stress mark and a hyphen are parts of the word': (
      'кто\u0301-то<S>5100</S>',
      '<w s="G5100">кто\u0301-то</w>',
    ),
    'a number after punctuation goes to the word before it': (
      'придёт?»<S>2064</S> И',
      '<w s="G2064">придёт</w>?» И',
    ),
    'a number after punctuation joins the numbers of the word': (
      'конец<S>5056</S>,<S>5055</S> и',
      '<w s="G5056 G5055">конец</w>, и',
    ),
    'a dash for a left out verb takes the number itself': (
      'это<S>3778</S> —<S>1510</S> дом',
      '<w s="G3778">это</w> <w s="G1510">—</w> дом',
    ),
    'a note keeps its place and the number passes over it': (
      'свет<f>[2]</f><S>5457</S>.',
      '<w s="G5457">свет</w><f id="1" c="2"/>.',
    ),
    'a word in brackets takes the number': (
      '⟦слово⟧<S>3056</S> [быть]<S>1510</S>',
      '⟦<w s="G3056">слово</w>⟧ [<w s="G1510">быть</w>]',
    ),
    'plain parentheses stay text': ('дом (мой) цел', 'дом (мой) цел'),
  };
  for (final MapEntry(key: name, value: (source, expected)) in cases.entries) {
    test(name, () => expect(markup(source), expected));
  }

  test('line breaks around a verse go away', () {
    expect(markup('\r\nдом<S>3624</S> цел.\r'), '<w s="G3624">дом</w> цел.');
    expect(markup('дом<S>3624</S>\r\n'), '<w s="G3624">дом</w>');
  });

  test('parts become pieces and a heading goes to its part', () {
    final pieces = parse(
      'Дом<S>3624</S>. <h>О саде </h>(24a) Сад<f>[1]</f>. (24c) Река.',
    );

    expect([for (final piece in pieces) piece.part], ['', 'a', 'c']);
    expect([for (final piece in pieces) piece.heading], [null, 'О саде', null]);
    expect(
      [for (final piece in pieces) writeMarkup(piece.nodes)],
      ['<w s="G3624">Дом</w>.', 'Сад<f id="1" c="1"/>.', 'Река.'],
    );
  });

  test('a number does not reach into the previous part', () {
    expect(() => parse('Дом (24a) <S>1</S>сад'), throwsFormatException);
  });

  group('interlinear', () {
    List<AuthorPiece> parse(String text, {String? prefix = 'G'}) {
      var id = 0;

      return parseAuthorVerse(
        text,
        verse: 24,
        footnote: (_) => ++id,
        strongPrefix: prefix,
        interlinear: true,
      );
    }

    String markup(String text, {String? prefix = 'G'}) =>
        writeMarkup(parse(text, prefix: prefix).single.nodes);

    test('words before a translation share it', () {
      expect(
        markup('ὁ<S>1</S> οἶκος<S>2</S> <n>дом</n> καὶ<S>3</S>, <n>и</n> '),
        '<g t="дом"><w s="G1">ὁ</w> <w s="G2">οἶκος</w></g> '
        '<g t="и"><w s="G3">καὶ</w>,</g>',
      );
    });

    test('line breaks around a verse and a translation go away', () {
      expect(markup('\nοἶκος <n>дом\r</n>\r'), '<g t="дом">οἶκος</g>');
    });

    test('words without a translation stay text', () {
      expect(
        markup('οἶκος <n>дом</n> ὧδε<S>5</S>'),
        '<g t="дом">οἶκος</g> <w s="G5">ὧδε</w>',
      );
    });

    test('groups without a space between them stay together', () {
      expect(
        markup(
          'כָּל־<S>1</S><n>весь</n>בַּיִת׃<S>2</S><n>дом</n>',
          prefix: 'H',
        ),
        // Пробела между группами нет и в модуле.
        // ignore: missing_whitespace_between_adjacent_strings
        '<g t="весь"><w s="H1">כָּל</w>־</g>'
        '<g t="дом"><w s="H2">בַּיִת</w>׃</g>',
      );
    });

    test('dropped numbers leave the words whole', () {
      expect(
        markup('ὁ<S>1</S> οἶκος<S>2</S>, <n>дом</n>', prefix: null),
        '<g t="дом">ὁ οἶκος,</g>',
      );
      expect(
        () => markup('ὁ <S>1</S> <n>дом</n>', prefix: null),
        throwsFormatException,
      );
    });

    test('a note goes behind the column', () {
      expect(
        markup('οἶκος<f>[1]</f><S>2</S>, <n>дом</n> ὧδε <n>тут</n>'),
        '<g t="дом"><w s="G2">οἶκος</w>,</g><f id="1" c="1"/> '
        '<g t="тут">ὧδε</g>',
      );
    });

    test('three words before a translation share it', () {
      expect(
        markup('ὁ<S>1</S> μέγας<S>2</S> οἶκος<S>3</S> <n>большой дом</n>'),
        '<g t="большой дом"><w s="G1">ὁ</w> <w s="G2">μέγας</w> '
        '<w s="G3">οἶκος</w></g>',
      );
    });

    test('a dash, a number or a gap in place of a word has a translation', () {
      expect(
        markup('λόγος<n>слово</n> —<S>1510</S> <n>есть</n>'),
        '<g t="слово">λόγος</g> <g t="есть"><w s="G1510">—</w></g>',
      );
      expect(
        markup('፩ <n>один</n> .. <n>..</n>'),
        '<g t="один">፩</g> <g t="..">..</g>',
      );
    });

    test('a note right after a translation stays with it', () {
      expect(
        markup('ὁ οἶκος<n>дом</n><f>[1]</f> μέγας,<n>велик</n>'),
        '<g t="дом">ὁ οἶκος</g><f id="1" c="1"/> <g t="велик">μέγας,</g>',
      );
      expect(
        markup('οἶκος <n>дом</n> <f>[1]</f> μέγας <n>велик</n>'),
        '<g t="дом">οἶκος</g><f id="1" c="1"/> <g t="велик">μέγας</g>',
      );
      expect(
        markup('οἶκος<n>дом</n>,<f>[1]</f> μέγας<n>велик</n>'),
        '<g t="дом">οἶκος</g><f id="1" c="1"/><g t="велик">, μέγας</g>',
      );
      expect(
        markup('οἶκος <n>дом</n> <f>[1]</f> μέγας'),
        '<g t="дом">οἶκος</g><f id="1" c="1"/> μέγας',
      );
    });

    test('spaces on both sides of a note are one space', () {
      expect(
        markup('ὁ <f>[1]</f> οἶκος<n>дом</n> μέγας <f>[2]</f> ὧδε'),
        '<g t="дом">ὁ οἶκος</g><f id="1" c="1"/> '
        'μέγας <f id="2" c="2"/>ὧδε',
      );
    });

    test('a heading and a label stand between groups', () {
      final pieces = parse(
        'οἶκος <n>дом</n> <h>О саде</h>(24a) κῆπος <n>сад</n>',
      );

      expect([for (final piece in pieces) piece.part], ['', 'a']);
      expect([for (final piece in pieces) piece.heading], [null, 'О саде']);
      expect(
        [for (final piece in pieces) writeMarkup(piece.nodes)],
        ['<g t="дом">οἶκος</g>', '<g t="сад">κῆπος</g>'],
      );
    });

    final refusals = {
      'an empty translation': 'οἶκος <n> </n>',
      'a translation at the start': '<n>дом</n> οἶκος',
      'two translations in a row': 'οἶκος <n>дом</n> <n>сад</n>',
      'a translation of a comma': 'οἶκος <n>дом</n>, <n>велик</n> μέγας',
      'a number after a translation': 'οἶκος <n>дом</n><S>1</S>',
      'a tag inside a translation': 'οἶκος <n>до<i>м</i></n>',
      'an unclosed translation': 'οἶκος <n>дом',
      'a line break inside a translation': 'οἶκος <n>до\rм</n>',
      'a line separator inside a translation': 'οἶκος <n>до\u2028м</n>',
      'a paragraph separator inside a translation': 'οἶκος <n>до\u2029м</n>',
      'an unknown tag': '<i>οἶκος</i> <n>дом</n>',
    };
    for (final MapEntry(key: name, value: text) in refusals.entries) {
      test('refuses $name', () {
        expect(() => parse(text), throwsFormatException);
      });
    }
  });

  test('a translation of words is unknown markup elsewhere', () {
    expect(() => parse('οἶκος <n>дом</n>'), throwsFormatException);
  });

  final refusals = {
    'an unknown tag': 'дом <i>мой</i>',
    'an unclosed tag': 'дом<S>12',
    'a number that is not digits': 'дом<S>12a</S>',
    'a note without a mark': 'дом<f>1</f>',
    'an entity': 'дом &amp; сад',
    'a line break': 'дом\nсад',
    'a line separator': 'дом\u2028сад',
    'a next line': 'дом\u0085сад',
    'a line break before a part': 'дом\r (24a) сад',
    'a number without a word': '<S>12</S> дом',
    'a number after a space': 'дом <S>12</S>',
    'a heading not before a part': 'дом <h>О саде</h> сад (24a) река',
    'a heading before a number': 'дом <h>О саде</h><S>12</S>(24a) река',
    'a heading at the end': 'дом <h>О саде</h>',
    'an empty heading': 'дом <h> </h>(24a) сад',
    'a part of another verse': 'дом (23a) сад',
    'parts out of order': 'дом (24b) сад (24a) река',
    'a part twice': 'дом (24a) сад (24a) река',
    'a broken label': 'дом (24 a) сад',
    'a part without text': 'дом (24a) (24b) сад',
    'a verse that starts with a part': '(24a) сад',
  };
  for (final MapEntry(key: name, value: text) in refusals.entries) {
    test('refuses $name', () {
      expect(() => parse(text), throwsFormatException);
    });
  }
}
