import 'package:hisbible_format/src/markup/markup_node.dart';
import 'package:hisbible_format/src/markup/markup_writer.dart';
import 'package:hisbible_format/src/markup/plain_text.dart';
import 'package:hisbible_format/src/refs/ref_range.dart';

/// Разбирает разметку модуля в дерево узлов.
///
/// Читатель терпим: незнакомый тег выбрасывается, текст остаётся;
/// незакрытый тег закрывается в конце, лишний закрывающий пропускается;
/// `<f>` без числового `id` выбрасывается; `<x>` без годного `r` оставляет
/// только свой текст; `i` вне 0..4 прижимается к краю. `<g>` без `t` или без
/// слов оставляет только своё содержимое; внутри него остаются слова и текст,
/// а сноски, разрывы и заголовки встают сразу за ним.
/// Любой текст разбирается без ошибок.
List<MarkupNode> parseMarkup(String text) => _Parser(text).parse();

// Тег: имя, необязательные атрибуты, необязательная косая черта.
final _tag = RegExp(r'<(/?)([A-Za-z][A-Za-z0-9]*)(\s[^<>]*?)?(/?)>');

// Атрибут в двойных или одинарных кавычках.
final _attribute = RegExp(
  r'''([A-Za-z][A-Za-z0-9]*)\s*=\s*(?:"([^"]*)"|'([^']*)')''',
);

const _entities = {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"'};

final _entity = RegExp('&(amp|lt|gt|quot);');

final _styleByTag = {
  for (final MapEntry(:key, :value) in markupStyleTags.entries) value: key,
};

/// Открытый тег со своими детьми.
class _Frame {
  _Frame(
    this.tag, {
    this.style,
    this.strong = const [],
    this.morph,
    this.target,
    this.gloss,
  });

  final String tag;

  /// Значение `r` у `<x>`.
  final String? target;
  final MarkupStyle? style;

  /// Значение `t` у `<g>`.
  final String? gloss;
  final List<String> strong;
  final String? morph;
  final List<MarkupNode> children = [];
}

/// Однопроходный разбор со стеком открытых тегов.
class _Parser {
  _Parser(this._source);

  final String _source;
  final List<_Frame> _stack = [_Frame('')];
  final StringBuffer _text = StringBuffer();

  List<MarkupNode> parse() {
    var i = 0;
    while (i < _source.length) {
      final char = _source[i];
      if (char == '<') {
        final match = _tag.matchAsPrefix(_source, i);
        if (match != null) {
          _flushText();
          _handleTag(
            closing: match[1]!.isNotEmpty,
            name: match[2]!.toLowerCase(),
            attributes: _attributes(match[3] ?? ''),
            selfClosing: match[4]!.isNotEmpty,
          );
          i = match.end;
          continue;
        }
      } else if (char == '&') {
        final match = _entity.matchAsPrefix(_source, i);
        if (match != null) {
          _text.write(_entities[match[1]]);
          i = match.end;
          continue;
        }
      }
      _text.write(char);
      i++;
    }
    _flushText();
    while (_stack.length > 1) {
      _closeTop();
    }
    return _stack.single.children;
  }

  Map<String, String> _attributes(String source) => {
    for (final match in _attribute.allMatches(source))
      match[1]!.toLowerCase(): _unescape(match[2] ?? match[3] ?? ''),
  };

  String _unescape(String value) =>
      value.replaceAllMapped(_entity, (match) => _entities[match[1]]!);

  void _handleTag({
    required bool closing,
    required String name,
    required Map<String, String> attributes,
    required bool selfClosing,
  }) {
    if (closing) {
      _close(name);
      return;
    }
    switch (name) {
      case 'p':
        _add(
          ParagraphBreak(
            continues: attributes['m'] == '1',
            gap: attributes['b'] == '1',
            indent: _indentOf(attributes),
            align: _alignOf(attributes),
          ),
        );
      case 'tr':
        _add(const TableRow());
      case 'td':
        _add(
          TableCell(
            header: attributes['h'] == '1',
            align: _alignOf(attributes),
          ),
        );
      case 'l':
        _add(
          LineBreak(indent: _indentOf(attributes), align: _alignOf(attributes)),
        );
      case 'f':
        final id = int.tryParse(attributes['id'] ?? '');
        if (id != null) {
          _add(FootnoteRef(id, attributes['c'] ?? ''));
        }
      case 'w':
        _open(
          _Frame(
            name,
            strong: (attributes['s'] ?? '')
                .split(RegExp(r'\s+'))
                .where((number) => number.isNotEmpty)
                .toList(),
            morph: (attributes['m'] ?? '').isEmpty ? null : attributes['m'],
          ),
          selfClosing,
        );
      case 'g':
        _open(_Frame(name, gloss: attributes['t']), selfClosing);
      case 'x':
        _open(_Frame(name, target: attributes['r']), selfClosing);
      case final tag when _styleByTag.containsKey(tag):
        _open(_Frame(tag, style: _styleByTag[tag]), selfClosing);
      // Неизвестный тег: сам тег пропадает, текст остаётся.
    }
  }

  void _open(_Frame frame, bool selfClosing) {
    _stack.add(frame);
    if (selfClosing) {
      _closeTop();
    }
  }

  /// Закрывает ближайший открытый тег [name] и всё, что открыто внутри него.
  void _close(String name) {
    final index = _stack.lastIndexWhere((frame) => frame.tag == name);
    if (index < 1) {
      return;
    }
    while (_stack.length > index) {
      _closeTop();
    }
  }

  void _closeTop() {
    final frame = _stack.removeLast();
    // Пустой участок ничего не показывает.
    if (frame.children.isEmpty) {
      return;
    }
    final style = frame.style;
    if (frame.tag == 'x') {
      // Без годного `r` тег пропадает, дети встают на его место.
      final range = RefRange.parse(frame.target ?? '');
      if (range == null) {
        frame.children.forEach(_add);
      } else {
        _add(CrossrefLink(range, frame.children));
      }
    } else if (frame.tag == 'g') {
      final gloss = (frame.gloss ?? '').trim();
      final words = <MarkupNode>[];
      final after = <MarkupNode>[];
      _splitGlossed(frame.children, words, after);
      if (gloss.isEmpty || plainText(words).trim().isEmpty) {
        frame.children.forEach(_add);
      } else {
        _add(GlossedText(words, gloss: gloss));
        after.forEach(_add);
      }
    } else if (style != null) {
      _add(StyledSpan(style, frame.children));
    } else {
      _add(
        TaggedWord(frame.children, strong: frame.strong, morph: frame.morph),
      );
    }
  }

  /// Делит содержимое `<g>` на слова [words] и то, что внутри него стоять
  /// не может, — [after].
  void _splitGlossed(
    List<MarkupNode> nodes,
    List<MarkupNode> words,
    List<MarkupNode> after,
  ) {
    // Свой стек: вложенность битой разметки не ограничена.
    final open = [
      (nodes: nodes.iterator, words: words, word: null as TaggedWord?),
    ];
    while (open.isNotEmpty) {
      final level = open.last;
      if (!level.nodes.moveNext()) {
        open.removeLast();
        if (level.word case final word? when level.words.isNotEmpty) {
          open.last.words.add(
            TaggedWord(level.words, strong: word.strong, morph: word.morph),
          );
        }
        continue;
      }
      final node = level.nodes.current;
      switch (node) {
        case TextRun():
          _append(level.words, node);
        case TaggedWord(:final children):
          open.add((nodes: children.iterator, words: [], word: node));
        case StyledSpan(style: MarkupStyle.heading):
          after.add(node);
        case StyledSpan(:final children) ||
            CrossrefLink(:final children) ||
            GlossedText(:final children):
          open.add((nodes: children.iterator, words: level.words, word: null));
        case FootnoteRef() ||
            LineBreak() ||
            ParagraphBreak() ||
            TableRow() ||
            TableCell():
          after.add(node);
      }
    }
  }

  void _flushText() {
    if (_text.isEmpty) {
      return;
    }
    _add(TextRun(_text.toString()));
    _text.clear();
  }

  /// Добавляет узел в открытый тег.
  void _add(MarkupNode node) => _append(_stack.last.children, node);

  /// Добавляет узел в [nodes]; соседние куски текста сливаются.
  void _append(List<MarkupNode> nodes, MarkupNode node) {
    if (node is TextRun && nodes.isNotEmpty && nodes.last is TextRun) {
      nodes[nodes.length - 1] = TextRun(
        (nodes.last as TextRun).text + node.text,
      );
    } else {
      nodes.add(node);
    }
  }
}

// Отступ `i` тега `<p>` или `<l>`, 0..4.
int _indentOf(Map<String, String> attributes) =>
    (int.tryParse(attributes['i'] ?? '') ?? 0).clamp(0, 4);

// Выравнивание `a` тега `<p>` или `<l>`: `c` — по середине, `e` — по концу;
// иное — по началу.
ParagraphAlign _alignOf(Map<String, String> attributes) =>
    switch (attributes['a']) {
      'c' => ParagraphAlign.center,
      'e' => ParagraphAlign.end,
      _ => ParagraphAlign.start,
    };
