import 'package:hisbible_format/src/markup/markup_node.dart';

/// Текст для копирования: без сносок, переносы и разрывы абзацев — пробел.
///
/// Пробел ставится только между словами: в начале и в конце текста,
/// а также рядом с другим пробелом его нет. Слово с номерами Стронга
/// даёт свой текст, слово с переводом (`GlossedText`) — только оригинал;
/// его перевод отдаёт [glossText].
///
/// Номер части стиха по другой нумерации (`<va>`) пропускается, а с
/// [verseParts] попадает в текст.
String plainText(List<MarkupNode> nodes, {bool verseParts = false}) {
  final out = StringBuffer();
  var pendingBreak = false;
  var skipped = false;
  var last = '';

  void write(List<MarkupNode> list) {
    for (final node in list) {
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
            GlossedText(:final children) ||
            CrossrefLink(:final children):
          write(children);
        case LineBreak() || ParagraphBreak() || TableRow() || TableCell():
          pendingBreak = true;
        case FootnoteRef():
          break;
      }
    }
  }

  write(nodes);
  return out.toString();
}

/// Переводы слов подстрочника [nodes] по порядку через пробел; `null` — слов
/// с переводом нет.
///
/// Заголовок в тексте стиха (`<h>`) пропускается.
String? glossText(List<MarkupNode> nodes) {
  final glosses = <String>[];

  void collect(List<MarkupNode> list) {
    for (final node in list) {
      switch (node) {
        case GlossedText(:final gloss):
          glosses.add(gloss);
        case StyledSpan(style: MarkupStyle.heading):
          break;
        case StyledSpan(:final children) ||
            TaggedWord(:final children) ||
            CrossrefLink(:final children):
          collect(children);
        case TextRun() ||
            FootnoteRef() ||
            LineBreak() ||
            ParagraphBreak() ||
            TableRow() ||
            TableCell():
          break;
      }
    }
  }

  collect(nodes);
  return glosses.isEmpty ? null : glosses.join(' ');
}

bool _isSpace(String char) => char.trim().isEmpty;
