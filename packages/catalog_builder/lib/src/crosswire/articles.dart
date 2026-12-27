import 'dart:convert';

import 'package:catalog_builder/src/crosswire/osis_html.dart';
import 'package:catalog_builder/src/crosswire/zcom.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';

/// Чем в записи стиха 1 отмечено начало толкования самого стиха — то, что
/// перед ним, введение к книге или главе.
enum ArticleMarker {
  /// Метка `<hi type="bold">Verse 1</hi>`, как у Clarke: толкование каждого
  /// стиха начинается своей меткой, так что запись без метки — вся введение.
  verseLabel,

  /// Абзац, который начинается ссылкой на стих 1 этой главы, как у KD:
  /// `<reference osisRef="Gen.1.1">` или текстом `Num 1:1`. Нет такого
  /// абзаца — введение целиком, если следующая запись начинается со стиха 2,
  /// а её первая ссылка — со стиха 1 (так osis2mod сдвигает толкование,
  /// когда стих 1 занят введением); иначе запись — толкование стиха.
  verseReference,
}

/// Прочитанное место одной записи: где в ней кончается введение к главе
/// и к каким стихам относится толкование.
///
/// Запись названа местом, где она начинается, и [digest] её текста:
/// у записи, которая с тех пор изменилась, граница не ставится наугад —
/// [splitArticles] бросает [FormatException].
final class ArticleBoundary {
  /// Запись делится: до абзаца, который начинается с [from], — статья,
  /// с него — толкование стихов [to].
  const ArticleBoundary.cut(
    this.verse,
    this.digest, {
    required String this.from,
    required (int, int) this.to,
  });

  /// Запись целиком — статья к главе (в главе 1 — к книге).
  const ArticleBoundary.article(this.verse, this.digest)
    : from = null,
      to = null;

  /// Запись целиком — толкование стихов [to].
  const ArticleBoundary.comment(
    this.verse,
    this.digest, {
    required (int, int) this.to,
  }) : from = null;

  /// Где начинается запись, `Gen.38.1`.
  final String verse;

  /// Начало SHA-256 текста записи ([recordDigest]).
  final String digest;

  /// Начало абзаца или заголовка, с которого идёт толкование, — текст без
  /// тегов; `null` — запись не делится.
  final String? from;

  /// Первый и последний стих толкования; `null` — толкования нет.
  final (int, int)? to;
}

/// Введение, которое издание поставило не к своей главе, — прочитано
/// по тексту.
///
/// Запись названа местом, где она начинается, и [digest] её текста, как
/// у [ArticleBoundary]: изменилась — [splitArticles] бросает
/// [FormatException].
final class ArticleMove {
  /// Конец толкования записи, с текста [from], — статья к главе [to]
  /// (к главе 1 — статья к книге).
  ///
  /// Начало [from] бывает и посреди абзаца: заголовок следующей главы издание
  /// часто приклеивает к последним словам прежней.
  const ArticleMove.tail(
    this.verse,
    this.digest, {
    required String this.from,
    required this.to,
    this.last = false,
  });

  /// Статья, отделённая от записи, — к главе [to].
  const ArticleMove.article(this.verse, this.digest, {required this.to})
    : from = null,
      last = false;

  /// Где начинается запись, `Gen.14.17`.
  final String verse;

  /// Начало SHA-256 текста записи ([recordDigest]).
  final String digest;

  /// Начало введения — текст без тегов, в записи один раз; `null` — вся
  /// статья записи.
  final String? from;

  /// Глава, к которой относится введение.
  final int to;

  /// Встаёт после готовой статьи главы, а не перед ней.
  final bool last;
}

/// Начало SHA-256 текста записи [osis] для [ArticleBoundary.digest]
/// и [ArticleMove.digest].
String recordDigest(String osis) =>
    crypto.sha256.convert(utf8.encode(osis)).toString().substring(0, 16);

/// Что за часть толкований.
enum CommentPartKind {
  /// Толкование места.
  comment,

  /// Статья к книге: `chapter` 0.
  bookArticle,

  /// Статья к главе: `verse` 0.
  chapterArticle,
}

/// Часть толкований: место и текст OSIS.
final class CommentPart {
  /// Создаёт часть.
  const CommentPart({
    required this.kind,
    required this.book,
    required this.chapter,
    required this.verse,
    this.chapterEnd,
    this.verseEnd,
    required this.osis,
  });

  /// Толкование или статья.
  final CommentPartKind kind;

  /// Номер книги справочника.
  final int book;

  /// Глава начала; 0 — статья к книге.
  final int chapter;

  /// Стих начала; 0 — статья к главе или книге.
  final int verse;

  /// Глава конца; `null` — та же глава.
  final int? chapterEnd;

  /// Последний стих; `null` — одно место.
  final int? verseEnd;

  /// Текст: разметка OSIS.
  final String osis;
}

/// Части толкований, сколько записей стиха 1 поделено и сколько введений
/// перенесено.
typedef SplitArticles = ({
  List<CommentPart> parts,
  int split,
  int whole,
  int shifted,
  int widened,
  int placed,
  int moved,
});

/// Делит записи [records] на толкования и статьи к книге и главе.
///
/// Запись книги — статья к книге, запись главы — статья к главе. Запись
/// стиха 1, которая начинается заголовком (`title`), делится по началу
/// толкования стиха ([marker]): что перед ним — статья к книге в главе 1
/// и статья к главе в других главах. Сколько записей поделено (`split`),
/// сколько целиком стали статьями (`whole`) и у скольких следующих записей
/// начало сдвинуто на стих 1 (`shifted`), — в итоге.
///
/// У [ArticleMarker.verseReference] место толкования ещё и сверяется с его
/// ведущей ссылкой — ссылкой, которая одна стоит в первом абзаце: если она
/// в той же книге и главе и её промежуток содержит место записи, место
/// толкования — промежуток ссылки (`widened`). Толкование, которое так
/// стало начинаться со стиха 1, делает запись стиха 1 этой главы без
/// ведущей ссылки, начатую заголовком, статьёй (она считается в `whole`).
///
/// Записи из [boundaries] делятся не по началу толкования и ведущей ссылке,
/// а так, как сказано там (`placed`). Записи с таким местом нет, её текст
/// изменился или абзаца в ней не найти — [FormatException].
///
/// Введения из [moves] уходят к своим главам последними (`moved`), так что
/// места толкований от них не меняются. В главе введение встаёт перед её
/// готовой статьёй, в главе 1 — после статей к книге. Записи с таким местом
/// нет, её текст изменился или введения в ней не найти — [FormatException].
///
/// Ни одно слово при этом не пропадает и не повторяется: иначе
/// [StateError].
SplitArticles splitArticles(
  List<ZComRecord> records,
  ArticleMarker marker, {
  List<ArticleBoundary> boundaries = const [],
  List<ArticleMove> moves = const [],
}) {
  final placed = _boundariesByRecord(records, boundaries);
  final parts = <CommentPart>[];
  // Из какой записи часть с тем же номером в [parts].
  final sources = <int>[];
  var split = 0;
  var whole = 0;
  var shifted = 0;
  // Толкования из [boundaries]: их места окончательные.
  final fixed = Set<CommentPart>.identity();
  // Запись, чьё начало сдвигается на стих 1: её индекс.
  int? widen;
  for (final (i, record) in records.indexed) {
    CommentPart comment({String? osis, int? verse}) => CommentPart(
      kind: CommentPartKind.comment,
      book: record.book,
      chapter: record.chapter,
      verse: verse ?? record.verse,
      chapterEnd: record.chapterEnd,
      verseEnd: record.verseEnd,
      osis: osis ?? record.text,
    );
    CommentPart article(String osis) => record.chapter == 1
        ? CommentPart(
            kind: CommentPartKind.bookArticle,
            book: record.book,
            chapter: 0,
            verse: 0,
            osis: osis,
          )
        : CommentPart(
            kind: CommentPartKind.chapterArticle,
            book: record.book,
            chapter: record.chapter,
            verse: 0,
            osis: osis,
          );

    if (placed[i] case final boundary?) {
      final at = switch (boundary.from) {
        final from? => _paragraphOf(record.text, from, boundary.verse),
        null => boundary.to == null ? record.text.length : 0,
      };
      if (at > 0) {
        parts.add(article(record.text.substring(0, at)));
      }
      if (boundary.to case (final start, final end)) {
        final part = CommentPart(
          kind: CommentPartKind.comment,
          book: record.book,
          chapter: record.chapter,
          verse: start,
          verseEnd: end == start ? null : end,
          osis: record.text.substring(at),
        );
        fixed.add(part);
        parts.add(part);
      }
      if (boundary.from != null) {
        _checkCut(record, at);
      }
    } else if (record.chapter == 0) {
      parts.add(
        CommentPart(
          kind: CommentPartKind.bookArticle,
          book: record.book,
          chapter: 0,
          verse: 0,
          osis: record.text,
        ),
      );
    } else if (record.verse == 0) {
      parts.add(
        CommentPart(
          kind: CommentPartKind.chapterArticle,
          book: record.book,
          chapter: record.chapter,
          verse: 0,
          osis: record.text,
        ),
      );
    } else if (widen == i) {
      parts.add(comment(verse: 1));
      shifted++;
    } else if (record.verse == 1 && _startsWithTitle(record.text)) {
      final at = switch (marker) {
        ArticleMarker.verseLabel => _verseLabel(record.text),
        ArticleMarker.verseReference => _verseReference(record),
      };
      final next = i + 1 < records.length ? records[i + 1] : null;
      if (at != null) {
        // Перед началом толкования одни вехи — делить нечего.
        if (osisToHtml(record.text.substring(0, at)).html.isEmpty) {
          parts.add(comment());
        } else {
          parts
            ..add(article(record.text.substring(0, at)))
            ..add(comment(osis: record.text.substring(at)));
          _checkCut(record, at);
          split++;
        }
      } else if (marker == ArticleMarker.verseLabel ||
          (next != null &&
              next.book == record.book &&
              next.chapter == record.chapter &&
              next.verse == 2 &&
              record.verseEnd == null &&
              _startsWithVerseOne(next.text, 0, next))) {
        parts.add(article(record.text));
        whole++;
        if (marker == ArticleMarker.verseReference) {
          widen = i + 1;
        }
      } else {
        parts.add(comment());
      }
    } else {
      parts.add(comment());
    }
    while (sources.length < parts.length) {
      sources.add(i);
    }
  }
  _checkWhole(records, parts);

  final (:widened, :articles) = marker == ArticleMarker.verseReference
      ? _widenToLeadingReference(parts, fixed)
      : (widened: 0, articles: 0);

  return (
    parts: _moveIntroductions(records, parts, sources, moves),
    split: split,
    whole: whole + articles,
    shifted: shifted,
    widened: widened,
    placed: placed.length,
    moved: moves.length,
  );
}

// Границы [boundaries] по номеру записи.
Map<int, ArticleBoundary> _boundariesByRecord(
  List<ZComRecord> records,
  List<ArticleBoundary> boundaries,
) {
  final find = _recordFinder(records);
  final result = <int, ArticleBoundary>{};
  for (final boundary in boundaries) {
    final i = find(boundary.verse, boundary.digest);
    if (result.containsKey(i)) {
      throw FormatException('two boundaries at ${boundary.verse}');
    }
    result[i] = boundary;
  }

  return result;
}

// Находит номер записи по месту, где она начинается, и сверяет её текст
// с прочитанным. Место, с которого начинаются две записи, — вторая.
int Function(String verse, String digest) _recordFinder(
  List<ZComRecord> records,
) {
  final at = {
    for (final (i, r) in records.indexed) (r.book, r.chapter, r.verse): i,
  };

  return (verse, read) {
    final start = parseOsisRef(verse)!.start;
    final i = at[(start.book, start.chapter, start.verse)];
    if (i == null) {
      throw FormatException('no record at $verse');
    }
    final digest = recordDigest(records[i].text);
    if (digest != read) {
      throw FormatException(
        'the record at $verse changed: digest $digest, read $read; '
        'read it again and correct its entry',
      );
    }

    return i;
  };
}

// Части [parts] с введениями [moves] у своих глав. [sources] — номер записи
// каждой части.
List<CommentPart> _moveIntroductions(
  List<ZComRecord> records,
  List<CommentPart> parts,
  List<int> sources,
  List<ArticleMove> moves,
) {
  if (moves.isEmpty) {
    return parts;
  }
  final find = _recordFinder(records);
  // У перенесённой части записи нет: второй раз её не найти.
  final pieces = <({int? source, CommentPart part})>[
    for (final (i, part) in parts.indexed) (source: sources[i], part: part),
  ];
  for (final move in moves) {
    final source = find(move.verse, move.digest);
    final String osis;
    if (move.from case final from?) {
      final i = pieces.lastIndexWhere((p) => p.source == source);
      if (i < 0 || pieces[i].part.kind != CommentPartKind.comment) {
        throw FormatException('no comment to cut at ${move.verse}');
      }
      final part = pieces[i].part;
      final (:before, :after) = _cutAt(part.osis, from, move.verse);
      _checkWords(part.osis, [before, after], move.verse);
      if (osisToHtml(before).html.isEmpty) {
        throw FormatException('nothing is left of the comment ${move.verse}');
      }
      osis = after;
      pieces[i] = (
        source: source,
        part: CommentPart(
          kind: part.kind,
          book: part.book,
          chapter: part.chapter,
          verse: part.verse,
          chapterEnd: part.chapterEnd,
          verseEnd: part.verseEnd,
          osis: before,
        ),
      );
    } else {
      final i = pieces.indexWhere((p) => p.source == source);
      if (i < 0 || pieces[i].part.kind == CommentPartKind.comment) {
        throw FormatException('no article at ${move.verse}');
      }
      osis = pieces.removeAt(i).part.osis;
    }
    final book = records[source].book;
    final first = move.to == 1;
    bool isArticle(CommentPart p) =>
        p.book == book && p.verse == 0 && p.chapter == (first ? 0 : move.to);
    final after = first || move.last
        ? pieces.lastIndexWhere((p) => isArticle(p.part))
        : -1;
    final at = after >= 0
        ? after + 1
        : pieces.indexWhere(
            (p) => p.part.book == book && p.part.chapter == move.to,
          );
    if (at < 0) {
      throw FormatException('no chapter ${move.to} for ${move.verse}');
    }
    pieces.insert(at, (
      source: null,
      part: CommentPart(
        kind: first
            ? CommentPartKind.bookArticle
            : CommentPartKind.chapterArticle,
        book: book,
        chapter: first ? 0 : move.to,
        verse: 0,
        osis: osis,
      ),
    ));
  }

  return [for (final piece in pieces) piece.part];
}

// Текст [osis] до единственного места [from] и с него — вместе с тегами
// и вехами, которые открываются прямо перед ним.
//
// Выделение `hi`, которое тянется через разрез, закрывается в первой части
// и открывается во второй. Заголовок `title` остаётся у второй: перед ним
// издание взяло в тот же тег последний абзац толкования, и в первой части он
// снова абзац.
({String before, String after}) _cutAt(String osis, String from, String verse) {
  // Текст без тегов, пробелы схлопнуты, и место каждого его знака в [osis].
  final text = StringBuffer();
  final offsets = <int>[];
  var blankBefore = true;
  for (final match in _textRun.allMatches(osis)) {
    final run = match[0]!;
    if (run.startsWith('<')) {
      continue;
    }
    for (var i = 0; i < run.length; i++) {
      final blank = run[i].trim().isEmpty;
      if (!blank || !blankBefore) {
        text.write(blank ? ' ' : run[i]);
        offsets.add(match.start + i);
      }
      blankBefore = blank;
    }
  }
  final found = from.allMatches('$text').toList();
  if (found.length != 1) {
    throw FormatException(
      '${found.length} places at $verse read "$from", not one',
    );
  }
  final start = offsets[found.single.start];
  final opened = _openedBefore.firstMatch(osis.substring(0, start));
  final at = start - (opened?[0]!.trimLeft().length ?? 0);
  final open = <Match>[];
  for (final tag in _anyTag.allMatches(osis.substring(0, at))) {
    if (tag[0]!.startsWith('</')) {
      open.removeLast();
    } else if (!tag[0]!.endsWith('/>')) {
      open.add(tag);
    }
  }
  var before = osis.substring(0, at);
  for (final tag in open.reversed) {
    if (tag[0]!.startsWith('<hi ')) {
      before += '</hi>';
    } else if (_title.matchAsPrefix(tag[0]!) != null) {
      before = before.replaceRange(tag.start, tag.end, '<p/>');
    } else {
      throw FormatException('"$from" at $verse is inside ${tag[0]}');
    }
  }

  return (
    before: before,
    after: open.map((tag) => tag[0]).join() + osis.substring(at),
  );
}

// Где в [osis] начинается единственный абзац или заголовок, чей текст
// начинается с [from].
int _paragraphOf(String osis, String from, String verse) {
  final starts = [
    for (final match in _blockStart.allMatches(osis)) match.start,
  ];
  final found = [
    for (final (i, start) in starts.indexed)
      if (osis
          .substring(start, i + 1 < starts.length ? starts[i + 1] : null)
          .replaceAll(_anyTag, '')
          .replaceAll(_blanks, ' ')
          .trim()
          .startsWith(from))
        start,
  ];
  if (found.length != 1) {
    throw FormatException(
      '${found.length} paragraphs at $verse begin with "$from", not one',
    );
  }

  return found.single;
}

// Части [parts] подряд — это записи [records] подряд, знак в знак.
void _checkWhole(List<ZComRecord> records, List<CommentPart> parts) {
  final source = StringBuffer()..writeAll(records.map((r) => r.text));
  final result = StringBuffer()..writeAll(parts.map((p) => p.osis));
  if (source.toString() != result.toString()) {
    throw StateError('the parts are not the text of the records');
  }
}

// У записи [record], разрезанной на месте [at], слова те же.
void _checkCut(ZComRecord record, int at) => _checkWords(record.text, [
  record.text.substring(0, at),
  record.text.substring(at),
], '${record.book} ${record.chapter}:${record.verse}');

// В HTML частей [cut] те же слова, что в HTML целого текста [text]. Порядок
// не сверяется: сноски каждая часть ставит в свой конец, и номера у них свои.
void _checkWords(String text, List<String> cut, String place) {
  final whole = _wordsOf(text)..sort();
  final parts = [for (final part in cut) ..._wordsOf(part)]..sort();
  if (whole.join(' ') != parts.join(' ')) {
    throw StateError(
      'the words of the record at $place changed when it was split',
    );
  }
}

List<String> _wordsOf(String osis) =>
    osisToHtml(osis).html
        .replaceAll(_noteNumber, '')
        .replaceAll(_anyTag, ' ')
        .split(_blanks)
        .where((word) => word.isNotEmpty)
        .toList();

// Расширяет места толкований [parts] до их ведущих ссылок и делает
// статьями записи стиха 1, чьё место заняло расширенное толкование.
// Толкования [fixed] остаются как есть.
({int widened, int articles}) _widenToLeadingReference(
  List<CommentPart> parts,
  Set<CommentPart> fixed,
) {
  var widened = 0;
  // Главы, где толкование после расширения начинается со стиха 1.
  final fromVerseOne = <(int, int)>{};
  for (final (i, part) in parts.indexed) {
    if (part.kind != CommentPartKind.comment ||
        part.chapterEnd != null ||
        fixed.contains(part)) {
      continue;
    }
    final range = _leadingRange(part.osis);
    final end = range?.end ?? range?.start;
    if (range == null ||
        end == null ||
        range.start.book != part.book ||
        range.start.chapter != part.chapter ||
        end.chapter != part.chapter ||
        range.start.verse > part.verse ||
        end.verse < (part.verseEnd ?? part.verse)) {
      continue;
    }
    final verseEnd = end.verse == range.start.verse ? null : end.verse;
    if (range.start.verse == part.verse && verseEnd == part.verseEnd) {
      continue;
    }
    parts[i] = CommentPart(
      kind: CommentPartKind.comment,
      book: part.book,
      chapter: part.chapter,
      verse: range.start.verse,
      verseEnd: verseEnd,
      osis: part.osis,
    );
    widened++;
    if (range.start.verse == 1 && part.verse != 1) {
      fromVerseOne.add((part.book, part.chapter));
    }
  }
  var articles = 0;
  for (final (i, part) in parts.indexed) {
    if (part.kind == CommentPartKind.comment &&
        !fixed.contains(part) &&
        part.verse == 1 &&
        part.verseEnd == null &&
        fromVerseOne.contains((part.book, part.chapter)) &&
        _startsWithTitle(part.osis) &&
        _leadingRange(part.osis) == null) {
      parts[i] = CommentPart(
        kind: part.chapter == 1
            ? CommentPartKind.bookArticle
            : CommentPartKind.chapterArticle,
        book: part.book,
        chapter: part.chapter == 1 ? 0 : part.chapter,
        verse: 0,
        osis: part.osis,
      );
      articles++;
    }
  }

  return (widened: widened, articles: articles);
}

// Ведущая ссылка записи: после вех тег `reference`, а за ним сразу граница
// абзаца или конец записи; `null` — такой ссылки нет или её не прочесть.
RefRange? _leadingRange(String osis) {
  final start = _skip.matchAsPrefix(osis)!.end;
  final match = _leadingReference.matchAsPrefix(osis, start);
  if (match == null) {
    return null;
  }
  final after = _skip.matchAsPrefix(osis, match.end)!;
  final rest = osis.substring(match.end, after.end);
  if (after.end < osis.length && !rest.contains(_paragraphMilestone)) {
    return null;
  }

  return parseOsisRef(match[1]!);
}

// Пробелы и вехи: `div`, `chapter`, `milestone` без содержимого.
final _skip = RegExp(r'(?:\s|<(?:div|chapter|milestone)\b[^>]*/>)*');
final _title = RegExp('<title[ >]');
// Начало блока: веха начала абзаца или заголовок.
final _blockStart = RegExp(
  r'<div\b(?=[^>]*\btype="x-p")(?=[^>]*\bsID=)[^>]*/>|<title\b',
);
final _anyTag = RegExp('<[^>]*>');
final _textRun = RegExp('<[^>]*>|[^<]+');
// Пробелы, открывающие теги и вехи начала в самом конце текста.
final _openedBefore = RegExp(r'(?:\s|<(?!/)(?![^>]*\beID=)[^<>]*>)+$');
final _blanks = RegExp(r'\s+');
final _noteNumber = RegExp(r'<sup>\d+</sup>');
final _label = RegExp(r'<hi type="bold">\s*Verse\s+1\s*</hi>');
// Начало абзаца: после вехи абзаца или после заголовка.
final _paragraphStart = RegExp(r'<div\b[^>]*\btype="x-p"[^>]*/>|</title>');
final _referenceTag = RegExp(r'<reference osisRef="([^".]+)\.(\d+)\.(\d+)[-"]');
final _leadingReference = RegExp(
  '<reference osisRef="([^"]+)">[^<]*</reference>',
);
final _paragraphMilestone = RegExp(r'<div\b[^>]*\btype="x-p"[^>]*/>');
final _referenceText = RegExp(
  r'(?:[1-3] ?)?[A-Z][a-z]{1,5}\.? ?(\d+):(\d+)(?!\d)',
);

bool _startsWithTitle(String osis) {
  final at = _skip.matchAsPrefix(osis)!.end;

  return _title.matchAsPrefix(osis, at) != null;
}

int? _verseLabel(String osis) => _label.firstMatch(osis)?.start;

// Начало первого абзаца, который открывается ссылкой на стих 1 главы
// записи; `null` — такого нет.
int? _verseReference(ZComRecord record) {
  for (final match in _paragraphStart.allMatches(record.text)) {
    if (_startsWithVerseOne(record.text, match.end, record)) {
      return match.end;
    }
  }

  return null;
}

// С места [at] текста [osis] после пробелов и вех стоит ссылка на стих 1
// главы записи [record]: тегом `reference` той же книги или текстом.
bool _startsWithVerseOne(String osis, int at, ZComRecord record) {
  final start = _skip.matchAsPrefix(osis, at)!.end;
  final tag = _referenceTag.matchAsPrefix(osis, start);
  if (tag != null) {
    return crosswireBook(tag[1]!) == record.book &&
        int.parse(tag[2]!) == record.chapter &&
        int.parse(tag[3]!) == 1;
  }
  final text = _referenceText.matchAsPrefix(osis, start);

  return text != null &&
      int.parse(text[1]!) == record.chapter &&
      int.parse(text[2]!) == 1;
}
