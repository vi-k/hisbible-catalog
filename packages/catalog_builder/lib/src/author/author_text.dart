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

// То же у подстрочника: ещё перевод слов перед ним.
final _interlinearMarkup = RegExp('${_markup.pattern}|<n>([^<>&]*)</n>');

final _spaces = RegExp(r'\s+');

// Знак, которого в тексте между разметкой быть не должно: остаток тега или
// сущности, управляющий знак, разделитель строк.
final _foreign = RegExp(r'[<>&\u0000-\u001f\u007f-\u009f\u2028\u2029]');

// Начало метки части, которую [_markup] не узнал: `(24 a)`, `(24ab)`.
final _strayLabel = RegExp(r'\(\s*[0-9]');

// Последнее слово текста и знаки препинания за ним без пробелов.
final _lastWord = RegExp(
  r'([\p{L}\p{M}0-9]+(?:-[\p{L}\p{M}0-9]+)*)([^\p{L}\p{M}0-9\s]*)$',
  unicode: true,
);

// Знак слова: буква, цифра любого письма (`፩`), тире на месте пропущенного
// «есть» или `..` на месте утраченного в рукописи.
final _wordSign = RegExp(r'[\p{L}\p{N}—]|\.\.', unicode: true);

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
/// У подстрочника ([interlinear]) слова от конца прошлого перевода
/// до `<n>…</n>` получают общий перевод — [GlossedText]; слова, за которыми
/// перевода нет, остаются текстом. Пробелы подряд становятся одним: у автора
/// они стоят по обе стороны перевода или сноски. Сноска сразу за переводом
/// остаётся у него, а не уходит за следующий. Приставка номеров Стронга —
/// [strongPrefix]; `null` — номера сверяются, но в узлы не идут.
///
/// Пробелы, табуляции и переводы строк по краям стиха, заголовка и перевода
/// слова отбрасываются: у автора в конце правленого стиха бывает `\r`. Посреди
/// текста перевод строки — незнакомый знак.
///
/// Всё незнакомое — [FormatException]: другой тег, сущность, номер без слова,
/// перевод без слова или пустой, заголовок не перед частью, чужая метка, кусок
/// без текста.
List<AuthorPiece> parseAuthorVerse(
  String text, {
  required int verse,
  required int Function(String caller) footnote,
  String? strongPrefix = 'G',
  bool interlinear = false,
}) {
  final pieces = <AuthorPiece>[];
  var builder = _PieceBuilder(interlinear: interlinear);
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
  final trimmed = text.trim();
  final markup = interlinear ? _interlinearMarkup : _markup;
  for (final match in markup.allMatches(trimmed)) {
    addText(trimmed.substring(end, match.start));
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
      builder = _PieceBuilder(interlinear: interlinear);
      part = letter;
      heading = waiting;
      waiting = null;
      continue;
    }
    if (waiting != null) {
      throw FormatException('heading "$waiting" is not before a part');
    }
    if (match[1] case final number?) {
      builder.strong(strongPrefix == null ? null : '$strongPrefix$number');
    } else if (match[2] case final caller?) {
      builder.note(FootnoteRef(footnote(caller), caller));
    } else if (match[3] case final title?) {
      waiting = title.trim();
      if (waiting.isEmpty) {
        throw const FormatException('an empty heading');
      }
    } else {
      final gloss = match[6]!.trim();
      if (_foreign.hasMatch(gloss)) {
        throw FormatException('unknown markup in "$gloss"');
      }
      builder.gloss(gloss);
    }
  }
  addText(trimmed.substring(end));
  if (waiting != null) {
    throw FormatException('heading "$waiting" is not before a part');
  }
  close();

  return pieces;
}

// Собирает узлы одного куска.
final class _PieceBuilder {
  _PieceBuilder({required this.interlinear});

  /// Пробелы подряд становятся одним.
  final bool interlinear;

  final _nodes = <MarkupNode>[];

  // Первый узел после последнего перевода: с него начинаются слова
  // следующего.
  int _group = 0;

  // Текст куска кончается пробелом: следующий, хоть и за сноской, своего
  // не добавляет.
  bool _space = false;

  // Соседние куски текста склеиваются: между ними мог стоять номер, который
  // в узлы не пошёл, или пробел перед переводом.
  void text(String chunk) {
    var text = chunk;
    if (interlinear) {
      text = text.replaceAll(_spaces, ' ');
      if (_space && text.startsWith(' ')) {
        text = text.substring(1);
      }
      if (text.isEmpty) {
        return;
      }
      _space = text.endsWith(' ');
    }
    if (_nodes.length > _group) {
      if (_nodes.last case TextRun(text: final last)) {
        _nodes.last = TextRun('$last$text');

        return;
      }
    }
    _nodes.add(TextRun(text));
  }

  // Знак сноски, перед которым после перевода ещё нет слова, стоит прямо
  // за этим переводом, хоть бы между ними были пробел или запятая.
  void note(FootnoteRef note) {
    if (_group > 0 && !_wordSign.hasMatch(plainText(_nodes.sublist(_group)))) {
      _nodes.insert(_group++, note);
    } else {
      _nodes.add(note);
    }
  }

  // Даёт перевод [gloss] словам после прошлого перевода. Пробелы по краям
  // и знаки сносок остаются снаружи.
  void gloss(String gloss) {
    final words = <MarkupNode>[];
    final notes = <FootnoteRef>[];
    for (final node in _nodes.skip(_group)) {
      if (node is FootnoteRef) {
        notes.add(node);
      } else {
        words.add(node);
      }
    }
    if (!_wordSign.hasMatch(plainText(words))) {
      throw FormatException('no word before the translation "$gloss"');
    }
    if (gloss.isEmpty) {
      throw const FormatException('an empty translation of a word');
    }
    var before = false;
    var after = false;
    if (words.first case TextRun(:final text) when text.startsWith(' ')) {
      before = true;
      words[0] = TextRun(text.substring(1));
    }
    if (words.last case TextRun(:final text) when text.endsWith(' ')) {
      after = true;
      words.last = TextRun(text.substring(0, text.length - 1));
    }
    words.removeWhere((node) => node == const TextRun(''));
    _nodes.replaceRange(_group, _nodes.length, [
      if (before) const TextRun(' '),
      GlossedText(List.unmodifiable(words), gloss: gloss),
      ...notes,
    ]);
    _group = _nodes.length;
    if (after) {
      _nodes.add(const TextRun(' '));
    }
  }

  // Даёт номер [number] слову перед концом текста; `null` — только сверяет,
  // что слово есть.
  void strong(String? number) {
    for (var i = _nodes.length - 1; i >= _group; i--) {
      switch (_nodes[i]) {
        case FootnoteRef():
          continue;
        case TaggedWord(:final children, :final strong):
          if (number != null) {
            _nodes[i] = TaggedWord(children, strong: [...strong, number]);
          }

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
  void _split(int index, int start, int end, String? number) {
    if (number == null) {
      return;
    }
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
