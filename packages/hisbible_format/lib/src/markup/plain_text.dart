import 'package:hisbible_format/src/markup/markup_node.dart';

/// Текст для копирования: без сносок, переносы и разрывы абзацев — пробел.
///
/// Пробел ставится только между словами: в начале и в конце текста,
/// а также рядом с другим пробелом его нет. Слово с номерами Стронга
/// даёт свой текст.
///
/// Номер части стиха по другой нумерации (`<va>`) пропускается, а с
/// [verseParts] попадает в текст.
String plainText(List<MarkupNode> nodes, {bool verseParts = false}) {
  final out = StringBuffer();
  var pendingBreak = false;
  var skipped = false;
  var last = '';

  // Свой стек, как у разбора: вложенность битой разметки не ограничена.
  final open = [nodes.iterator];
  while (open.isNotEmpty) {
    if (!open.last.moveNext()) {
      open.removeLast();
      continue;
    }
    final node = open.last.current;
    switch (node) {
      case TextRun(text: final raw):
        var text = raw;
        if (text.isEmpty) {
          break;
        }
        if (skipped) {
          // Пропущенный номер не оставляет двойного пробела.
          skipped = false;
          if (last.isEmpty || _isSpace(last)) {
            text = text.trimLeft();
            if (text.isEmpty) {
              break;
            }
          }
        }
        if (pendingBreak && last.isNotEmpty && !_isSpace(last)) {
          if (!_isSpace(text[0])) {
            out.write(' ');
          }
        }
        pendingBreak = false;
        out.write(text);
        last = text[text.length - 1];
      case StyledSpan(style: MarkupStyle.alternateVerse) when !verseParts:
        skipped = true;
      case StyledSpan(:final children) ||
          TaggedWord(:final children) ||
          CrossrefLink(:final children):
        open.add(children.iterator);
      case LineBreak() || ParagraphBreak() || TableRow() || TableCell():
        pendingBreak = true;
      case FootnoteRef():
        break;
    }
  }

  return out.toString();
}

bool _isSpace(String char) => char.trim().isEmpty;
