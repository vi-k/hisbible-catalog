import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

void main() {
  test('glosses of broken markup nested deep', () {
    const depth = 30000;
    final styles = '<b>' * depth;
    final words = '<w s="G1">' * depth;

    expect(glossText(parseMarkup('$styles<g t="x">a</g>')), 'x');
    expect(glossText(parseMarkup('<g t="x">$styles b</g>')), 'x');
    expect(glossText(parseMarkup('<g t="x">$words c</g>')), 'x');
  });

  test('plain text of broken markup nested deep', () {
    expect(plainText(parseMarkup('${'<b>' * 30000}word')), 'word');
  });

  test('writes exact markup', () {
    expect(
      writeMarkup([
        const ParagraphBreak(),
        const StyledSpan(MarkupStyle.wordsOfChrist, [TextRun('a < b & c')]),
        const LineBreak(indent: 2),
        const TaggedWord(
          [TextRun('God')],
          strong: ['H430', 'H853'],
          morph: 'N"x',
        ),
        const FootnoteRef(3, 'a'),
      ]),
      // ignore: missing_whitespace_between_adjacent_strings
      '<p/><wj>a &lt; b &amp; c</wj><l i="2"/>'
      '<w s="H430 H853" m="N&quot;x">God</w><f id="3" c="a"/>',
    );
  });

  test('a paragraph going on is written with m and read by older readers', () {
    expect(
      writeMarkup([
        const TextRun('a'),
        const ParagraphBreak(continues: true),
        const TextRun('b'),
      ]),
      'a<p m="1"/>b',
    );
    // Читатель, который атрибута не знает, видит обычный разрыв абзаца.
    expect(parseMarkup('<p m="0"/><p x="1"/>'), [
      const ParagraphBreak(),
      const ParagraphBreak(),
    ]);
    expect(
      const ParagraphBreak(continues: true),
      isNot(const ParagraphBreak()),
    );
  });

  test('a paragraph after a blank line keeps its mark', () {
    expect(
      writeMarkup([
        const TextRun('a'),
        const ParagraphBreak(gap: true),
        const TextRun('b'),
        const ParagraphBreak(continues: true, gap: true),
        const TextRun('c'),
      ]),
      'a<p b="1"/>b<p m="1" b="1"/>c',
    );
    expect(parseMarkup('<p b="1"/><p m="1" b="1"/><p b="0"/>'), [
      const ParagraphBreak(gap: true),
      const ParagraphBreak(continues: true, gap: true),
      const ParagraphBreak(),
    ]);
    expect(const ParagraphBreak(gap: true), isNot(const ParagraphBreak()));
    expect(
      const ParagraphBreak(continues: true, gap: true).toString(),
      'ParagraphBreak(continues, gap)',
    );
  });

  test('a paragraph and a line keep their indent and alignment', () {
    final nodes = [
      const ParagraphBreak(indent: 2),
      const TextRun('a'),
      const ParagraphBreak(continues: true, align: ParagraphAlign.center),
      const TextRun('b'),
      const ParagraphBreak(gap: true, indent: 1, align: ParagraphAlign.end),
      const TextRun('c'),
      const LineBreak(align: ParagraphAlign.end),
      const TextRun('d'),
      const LineBreak(indent: 1, align: ParagraphAlign.center),
    ];
    final text = [
      '<p i="2"/>a<p m="1" a="c"/>b<p b="1" i="1" a="e"/>c',
      '<l a="e"/>d<l i="1" a="c"/>',
    ].join();
    expect(writeMarkup(nodes), text);
    expect(parseMarkup(text), nodes);
    // Незнакомое выравнивание и отступ за пределами — по началу и 0..4.
    expect(parseMarkup('<p a="x" i="9"/><l a="r" i="-1"/>'), [
      const ParagraphBreak(indent: 4),
      const LineBreak(),
    ]);
    expect(
      const ParagraphBreak(indent: 1, align: ParagraphAlign.end).toString(),
      'ParagraphBreak(indent 1, end)',
    );
    expect(
      const LineBreak(align: ParagraphAlign.center).toString(),
      'LineBreak(0, center)',
    );
    expect(
      const ParagraphBreak(align: ParagraphAlign.center),
      isNot(const ParagraphBreak()),
    );
  });

  test('writes plain line break and bare tagged word', () {
    expect(
      writeMarkup([
        const LineBreak(),
        const TaggedWord([TextRun('x')]),
      ]),
      '<l/><w>x</w>',
    );
  });

  test('a table row and its cells are read and written back', () {
    const text =
        '<tr/><td h="1"/>Tribu<td h="1" a="e"/>Jefe<tr/><td/>Rubén<td a="c"/>x';
    final nodes = [
      const TableRow(),
      const TableCell(header: true),
      const TextRun('Tribu'),
      const TableCell(header: true, align: ParagraphAlign.end),
      const TextRun('Jefe'),
      const TableRow(),
      const TableCell(),
      const TextRun('Rubén'),
      const TableCell(align: ParagraphAlign.center),
      const TextRun('x'),
    ];
    expect(parseMarkup(text), nodes);
    expect(writeMarkup(nodes), text);
    expect(const TableRow().toString(), 'TableRow()');
    expect(const TableCell().toString(), 'TableCell()');
    expect(const TableCell(header: true).toString(), 'TableCell(header)');
    expect(
      const TableCell(align: ParagraphAlign.end).toString(),
      'TableCell(end)',
    );
    expect(
      const TableCell(header: true, align: ParagraphAlign.center).toString(),
      'TableCell(header, center)',
    );
    expect(const TableCell(header: true), isNot(const TableCell()));
  });

  test('an unknown cell alignment is the start', () {
    expect(parseMarkup('<td a="z"/>'), [const TableCell()]);
  });

  test('plain text puts a space between table cells', () {
    expect(
      plainText(
        parseMarkup(
          '<tr/><td/>Zidzukulu za Parosi<td a="e"/>2,172<tr/><td/>B<td/>3',
        ),
      ),
      'Zidzukulu za Parosi 2,172 B 3',
    );
  });

  test('round trips every node', () {
    final nodes = <MarkupNode>[
      const ParagraphBreak(),
      const ParagraphBreak(continues: true),
      const ParagraphBreak(gap: true),
      const ParagraphBreak(continues: true, gap: true),
      const TableRow(),
      for (final style in MarkupStyle.values)
        StyledSpan(style, [TextRun('t "$style" <&>')]),
      const StyledSpan(MarkupStyle.quote, [
        TextRun('a'),
        StyledSpan(MarkupStyle.added, [TextRun('b')]),
        TaggedWord([TextRun('c')], strong: ['G1']),
      ]),
      for (var i = 0; i <= 4; i++) LineBreak(indent: i),
      for (final align in ParagraphAlign.values) ...[
        LineBreak(indent: 1, align: align),
        ParagraphBreak(indent: 2, align: align),
        TableCell(header: true, align: align),
        TableCell(align: align),
      ],
      const TaggedWord(
        [
          TextRun('God'),
          StyledSpan(MarkupStyle.divineName, [TextRun('x')]),
        ],
        strong: ['H430', 'H853'],
        morph: 'HNcfsa "q"',
      ),
      const TaggedWord([TextRun('only')]),
      const TextRun(' spaced  text '),
      const FootnoteRef(12, 'a'),
      const FootnoteRef(0, '"<&>'),
    ];
    expect(parseMarkup(writeMarkup(nodes)), nodes);
  });

  test('survives broken markup', () {
    expect(parseMarkup('<wj>abc'), [
      const StyledSpan(MarkupStyle.wordsOfChrist, [TextRun('abc')]),
    ]);
    expect(parseMarkup('</add>x'), [const TextRun('x')]);
    expect(parseMarkup('<zz>t</zz>'), [const TextRun('t')]);
    expect(parseMarkup('<f c="a"/>'), isEmpty);
    expect(parseMarkup('<f id="x" c="a"/>'), isEmpty);
    expect(parseMarkup('<l i="9"/>'), [const LineBreak(indent: 4)]);
    expect(parseMarkup('<l i="-3"/>'), [const LineBreak()]);
    expect(parseMarkup('a < b'), [const TextRun('a < b')]);
    expect(parseMarkup('&unknown; &amp;'), [const TextRun('&unknown; &')]);
    expect(parseMarkup(''), isEmpty);
  });

  test('nodes are equal by content', () {
    expect(const TextRun('a'), const TextRun('a'));
    expect(const LineBreak(indent: 1), isNot(const LineBreak()));
    expect(
      const TaggedWord([TextRun('a')], strong: ['H1']),
      const TaggedWord([TextRun('a')], strong: ['H1']),
    );
    expect(
      const TaggedWord([TextRun('a')], strong: ['H1']),
      isNot(const TaggedWord([TextRun('a')], strong: ['H2'])),
    );
    expect(
      const TaggedWord([TextRun('a')], morph: 'x').hashCode,
      const TaggedWord([TextRun('a')], morph: 'x').hashCode,
    );
    expect(const FootnoteRef(1, 'a'), isNot(const FootnoteRef(2, 'a')));
  });

  test('plain text skips notes and tags', () {
    expect(
      plainText(
        parseMarkup(
          '<wj>Ye <add>are</add></wj><f id="1" c="a"/><p/><w s="G1">salt</w>',
        ),
      ),
      'Ye are salt',
    );
  });

  test('plain text does not double or dangle break spaces', () {
    expect(plainText(parseMarkup('<p/>a <l/>b<l i="2"/>')), 'a b');
    expect(plainText(parseMarkup('a<l/><l/>b')), 'a b');
    expect(plainText(const []), '');
  });

  test('x tag reads and writes back', () {
    const text = 'См. <x r="MAT.1.1">Мф 1:1</x>.';
    final nodes = parseMarkup(text);
    expect(
      nodes[1],
      const CrossrefLink(RefRange(VerseRef(470, 1, 1)), [TextRun('Мф 1:1')]),
    );
    expect(writeMarkup(nodes), text);
    expect(plainText(nodes), 'См. Мф 1:1.');
  });

  test('x without a good r keeps only its text', () {
    expect(parseMarkup('<x r="bad">Мф</x>'), [const TextRun('Мф')]);
    expect(parseMarkup('<x>Мф</x>'), [const TextRun('Мф')]);
    expect(
      writeMarkup([
        const CrossrefLink(null, [TextRun('Мф')]),
      ]),
      'Мф',
    );
  });

  test('a quote source holds places as links and reads as plain text', () {
    const markup = '<rq><x r="LUK.1.27">Luk 1:27</x></rq>';
    const nodes = [
      StyledSpan(MarkupStyle.quoteSource, [
        CrossrefLink(RefRange(VerseRef(490, 1, 27)), [TextRun('Luk 1:27')]),
      ]),
    ];

    expect(parseMarkup(markup), nodes);
    expect(writeMarkup(nodes), markup);
    expect(
      plainText(parseMarkup('rau.” <rq>Aisaia 7:14</rq>')),
      'rau.” Aisaia 7:14',
    );
  });

  test('selah, superscript and verse part round-trip', () {
    for (final (tag, style, text) in [
      ('qs', MarkupStyle.selah, 'Selah.'),
      ('sup', MarkupStyle.superscript, 'th'),
      ('va', MarkupStyle.alternateVerse, '35·3'),
    ]) {
      final markup = 'a <$tag>$text</$tag> b';
      final nodes = parseMarkup(markup);
      expect(nodes[1], StyledSpan(style, [TextRun(text)]));
      expect(writeMarkup(nodes), markup);
    }
  });

  test('plainText leaves out a verse part unless asked', () {
    expect(plainText(parseMarkup('a. <va>35·3</va> b')), 'a. b');
    expect(
      plainText(parseMarkup('a. <va>35·3</va> b'), verseParts: true),
      'a. 35·3 b',
    );
    expect(plainText(parseMarkup('<va>2</va> καὶ')), 'καὶ');
    expect(
      plainText(parseMarkup('my head. <qs>Selah.</qs>')),
      'my head. Selah.',
    );
    expect(plainText(parseMarkup('1000<sup>th</sup>')), '1000th');
  });

  test('a word with a gloss round-trips', () {
    const markup =
        // ignore: missing_whitespace_between_adjacent_strings
        '<g t="the &quot;God&quot; &amp; &lt;co&gt;">'
        '<w s="G3588">ὁ</w> <w s="G2316">θεὸς</w></g>, a';
    final nodes = parseMarkup(markup);
    expect(nodes, [
      const GlossedText([
        TaggedWord([TextRun('ὁ')], strong: ['G3588']),
        TextRun(' '),
        TaggedWord([TextRun('θεὸς')], strong: ['G2316']),
      ], gloss: 'the "God" & <co>'),
      const TextRun(', a'),
    ]);
    expect(writeMarkup(nodes), markup);
    expect(plainText(nodes), 'ὁ θεὸς, a');
  });

  test('a gloss without words or without text leaves its content', () {
    expect(parseMarkup('a<g t="">b</g><g>c</g><g t=" ">d</g>'), [
      const TextRun('abcd'),
    ]);
    expect(parseMarkup('a<g t="x"> </g>b<g t="x"/>'), [const TextRun('a b')]);
    expect(parseMarkup('<g t="x"><f id="1" c="a"/></g>'), [
      const FootnoteRef(1, 'a'),
    ]);
  });

  test('inside a gloss only words stay, the rest follows it', () {
    expect(
      parseMarkup(
        '<g t="x"><w s="G1">a<f id="1" c="a"/></w> '
        '<g t="y"><b>b</b></g><h>H</h><p/><x r="MAT.1.1">c</x></g>d',
      ),
      [
        const GlossedText([
          TaggedWord([TextRun('a')], strong: ['G1']),
          TextRun(' bc'),
        ], gloss: 'x'),
        const FootnoteRef(1, 'a'),
        const StyledSpan(MarkupStyle.heading, [TextRun('H')]),
        const ParagraphBreak(),
        const TextRun('d'),
      ],
    );
  });

  test('a gloss that would not read back is not written', () {
    for (final node in const [
      GlossedText([TextRun('a')], gloss: ' '),
      GlossedText([TextRun('a'), FootnoteRef(1, 'a')], gloss: 'x'),
      GlossedText([
        GlossedText([TextRun('a')], gloss: 'y'),
      ], gloss: 'x'),
      GlossedText([
        TaggedWord([
          StyledSpan(MarkupStyle.bold, [TextRun('a')]),
        ]),
      ], gloss: 'x'),
    ]) {
      expect(() => writeMarkup([node]), throwsArgumentError);
    }
  });

  test('glossText gives the glosses in order', () {
    expect(glossText(parseMarkup('plain <w s="G1">word</w>')), isNull);
    expect(
      glossText(
        parseMarkup(
          // ignore: missing_whitespace_between_adjacent_strings
          '<h>Title <g t="of">a</g></h><g t="In">Ἐν</g> <g t="the beginning,">ἀρχῇ,</g> δὲ'
          '<f id="1" c="a"/> <add><g t="[was]">ἦν</g></add>',
        ),
      ),
      'In the beginning, [was]',
    );
  });
}
