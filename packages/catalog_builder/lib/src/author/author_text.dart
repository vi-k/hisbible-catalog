import 'package:hisbible_format/hisbible_format.dart';

/// Кусок стиха автора: сам стих или его часть `(24a)`.
final class AuthorPiece {
  /// Создаёт кусок [part] с разметкой [nodes].
  const AuthorPiece({required this.part, required this.nodes, this.heading});

  /// Буква части; пустая — стих до первой части.
  final String part;

  /// Текст куска: слова с номерами Стронга и знаки сносок.
  final List<MarkupNode> nodes;

  /// Заголовок над частью (`<h>` перед её меткой); `null` — нет.
  final String? heading;
}

// Всё, что бывает в тексте стиха кроме самого текста.
final _markup = RegExp(
  '<S>([0-9]{1,5})</S>'
  r'|<f>\[([0-9]{1,3})\]</f>'
  '|<h>([^<>&]+)</h>'
  r'|\(([0-9]{1,3})([a-zа-я])\)',
);

// Знак, которого в тексте между разметкой быть не должно: остаток тега или
// сущности, управляющий знак.
final _foreign = RegExp(r'[<>&\u0000-\u001f\u007f]');

// Начало метки части, которую [_markup] не узнал: `(24 a)`, `(24ab)`.
final _strayLabel = RegExp(r'\(\s*[0-9]');

// Последнее слово текста и знаки препинания за ним без пробелов.
final _lastWord = RegExp(
  r'([\p{L}\p{M}0-9]+(?:-[\p{L}\p{M}0-9]+)*)([^\p{L}\p{M}0-9\s]*)$',
  unicode: true,
);

// Одни знаки препинания: ни букв, ни пробелов.
final _punctuation = RegExp(r'^[^\p{L}\p{M}0-9\s]+$', unicode: true);

/// Разбирает текст [text] стиха [verse] модуля автора на куски.
///
/// Разметка автора: `<S>1722</S>` — номер греческого слова, `<f>[1]</f>` —
/// знак сноски, `<h>…</h>` — заголовок над частью, `(24a)` — начало части
/// `a` стиха 24.
///
/// - Номер Стронга получает слово перед ним, с приставкой `G`; номера подряд
///   складываются. Между словом и номером могут стоять знаки препинания
///   и знак сноски. Тире перед самым номером — на месте пропущенного «есть» —
///   несёт номер само.
/// - Сноска получает id от [footnote] — по знаку, в порядке текста; знак
///   пишется без скобок.
/// - Метка части из текста уходит, номер в ней — номер стиха, буквы идут
///   по возрастанию. Заголовок стоит прямо перед меткой.
///
/// Всё незнакомое — [FormatException]: другой тег, сущность, номер без слова,
/// заголовок не перед частью, чужая метка, кусок без текста.
List<AuthorPiece> parseAuthorVerse(
  String text, {
  required int verse,
  required int Function(String caller) footnote,
}) {
  final pieces = <AuthorPiece>[];
  var builder = _PieceBuilder();
  var part = '';
  String? heading;
  // Заголовок, за которым ещё не встретилась метка части.
  String? waiting;

  void close() {
    final nodes = builder.finish();
    if (plainText(nodes).trim().isEmpty) {
      throw FormatException('no text in the piece "$part"');
    }
    pieces.add(AuthorPiece(part: part, nodes: nodes, heading: heading));
  }

  void addText(String chunk) {
    if (chunk.isEmpty) {
      return;
    }
    if (_foreign.firstMatch(chunk) != null) {
      throw FormatException('unknown markup in "$chunk"');
    }
    if (_strayLabel.hasMatch(chunk)) {
      throw FormatException('unknown label of a part in "$chunk"');
    }
    if (waiting != null) {
      if (chunk.trim().isNotEmpty) {
        throw FormatException('heading "$waiting" is not before a part');
      }

      return;
    }
    builder.text(chunk);
  }

  var end = 0;
  for (final match in _markup.allMatches(text)) {
    addText(text.substring(end, match.start));
    end = match.end;
    if (match[4] case final number?) {
      final letter = match[5]!;
      if (int.parse(number) != verse) {
        throw FormatException('part ($number$letter) in verse $verse');
      }
      if (part.compareTo(letter) >= 0) {
        throw FormatException('part $letter after part $part');
      }
      close();
      builder = _PieceBuilder();
      part = letter;
      heading = waiting;
      waiting = null;
      continue;
    }
    if (waiting != null) {
      throw FormatException('heading "$waiting" is not before a part');
    }
    if (match[1] case final number?) {
      builder.strong('G$number');
    } else if (match[2] case final caller?) {
      builder.note(FootnoteRef(footnote(caller), caller));
    } else {
      waiting = match[3]!.trim();
      if (waiting.isEmpty) {
        throw const FormatException('an empty heading');
      }
    }
  }
  addText(text.substring(end));
  if (waiting != null) {
    throw FormatException('heading "$waiting" is not before a part');
  }
  close();

  return pieces;
}

// Собирает узлы одного куска.
final class _PieceBuilder {
  final _nodes = <MarkupNode>[];

  void text(String text) => _nodes.add(TextRun(text));

  void note(FootnoteRef note) => _nodes.add(note);

  // Даёт номер [number] слову перед концом текста.
  void strong(String number) {
    for (var i = _nodes.length - 1; i >= 0; i--) {
      switch (_nodes[i]) {
        case FootnoteRef():
          continue;
        case TaggedWord(:final children, :final strong):
          _nodes[i] = TaggedWord(children, strong: [...strong, number]);

          return;
        case TextRun(:final text):
          if (text.endsWith('—')) {
            _split(i, text.length - 1, text.length, number);

            return;
          }
          if (_lastWord.firstMatch(text) case final match?) {
            _split(i, match.start, match.start + match[1]!.length, number);

            return;
          }
          if (!_punctuation.hasMatch(text)) {
            throw FormatException('no word before the number $number');
          }
        case _:
          throw StateError('unexpected node ${_nodes[i]}');
      }
    }
    throw FormatException('no word before the number $number');
  }

  // Делает словом с номером [number] знаки [start]..[end] текста [index].
  void _split(int index, int start, int end, String number) {
    final text = (_nodes[index] as TextRun).text;
    _nodes.replaceRange(index, index + 1, [
      if (start > 0) TextRun(text.substring(0, start)),
      TaggedWord([TextRun(text.substring(start, end))], strong: [number]),
      if (end < text.length) TextRun(text.substring(end)),
    ]);
  }

  // Узлы куска без пробелов по краям.
  List<MarkupNode> finish() {
    if (_nodes.firstOrNull case TextRun(:final text)) {
      _replace(0, text.trimLeft());
    }
    if (_nodes.lastOrNull case TextRun(:final text)) {
      _replace(_nodes.length - 1, text.trimRight());
    }

    return List.unmodifiable(_nodes);
  }

  void _replace(int index, String text) => _nodes.replaceRange(
    index,
    index + 1,
    [if (text.isNotEmpty) TextRun(text)],
  );
}
