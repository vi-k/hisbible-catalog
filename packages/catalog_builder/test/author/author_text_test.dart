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

  final refusals = {
    'an unknown tag': 'дом <i>мой</i>',
    'an unclosed tag': 'дом<S>12',
    'a number that is not digits': 'дом<S>12a</S>',
    'a note without a mark': 'дом<f>1</f>',
    'an entity': 'дом &amp; сад',
    'a line break': 'дом\nсад',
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
