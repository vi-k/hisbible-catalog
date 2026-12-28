import 'dart:convert';
import 'dart:io';

import 'package:catalog_builder/src/build/module_build.dart';
import 'package:catalog_builder/src/text_helpers.dart';
import 'package:catalog_builder/src/zip_files.dart';
import 'package:hisbible_format/hisbible_format.dart';

/// Имя файла со сведениями о модуле в архиве толкования.
const commentaryAboutFile = 'commentary.json';

/// Формат архива толкования, который читает эта сборка.
const commentaryArchiveFormat = 1;

/// Теги, которые бывают в статьях: их показывает приложение.
const commentaryTags = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'i',
  'b',
  'small',
  'sup',
  'table',
  'tr',
  'td',
  'a',
};

/// Класс абзаца, в котором статья приводит слова своего стиха: приложение
/// сворачивает его в плашку с подписью из `title`.
const commentaryVerseClass = 'hisbible-verse';

/// Сколько причин отказа называет сборка: остальные — числом.
const _namedProblems = 20;

/// Итог сборки модуля из архива толкования.
final class CommentaryOutcome {
  /// Создаёт итог.
  const CommentaryOutcome({
    required this.id,
    required this.meta,
    required this.books,
    required this.comments,
    required this.bookArticles,
    required this.chapterArticles,
    required this.links,
    required this.archiveVersion,
    required this.languageName,
    required this.languageNameEnglish,
    required this.private,
    required this.withdrawn,
  });

  /// Id модуля в каталоге.
  final String id;

  /// Версия архива; у модуля она может быть её правкой.
  final String archiveVersion;

  /// Название языка на нём самом.
  final String languageName;

  /// Название языка по-английски.
  final String languageNameEnglish;

  /// Архив для себя: собрать модуль можно, выложить — нет.
  final bool private;

  /// Коды книг, которые архив называет изъятыми.
  final List<String> withdrawn;

  /// `meta` записанного модуля.
  final ModuleMeta meta;

  /// Книги Ветхого и Нового Заветов и второканонические.
  final ({int ot, int nt, int dc}) books;

  /// Статьи к стихам и промежуткам.
  final int comments;

  /// Статьи к книгам.
  final int bookArticles;

  /// Статьи к главам.
  final int chapterArticles;

  /// Ссылки `ref:`.
  final int links;

  /// Итог одной строкой.
  String summary() =>
      '${meta.name}, version ${meta.version}: books OT ${books.ot}, '
      'NT ${books.nt}, DC ${books.dc}; comments $comments, book articles '
      '$bookArticles, chapter articles $chapterArticles, links $links';
}

/// Собирает модуль толкования из архива [zip] в [outPath].
///
/// Архив — `commentary.json` со сведениями о модуле и `<КОД>.jsonl` на книгу:
/// в строке статья `{"c": глава, "v": стих, "ec": глава конца, "e": конец,
/// "n": номер, "h": HTML}`; глава 0 — статья к книге, стих 0 — к главе, `e`
/// есть только у промежутка, `ec` — только у промежутка, который кончается
/// в другой главе, `n` — только у второй и следующих статей одного места.
///
/// Архив принимается целиком или никак. Место каждой статьи и каждая ссылка
/// `ref:` обязаны существовать в нумерации архива, тег — быть
/// из [commentaryTags] и закрываться на своём месте, статьи одного места —
/// идти по номерам `n`, за абзацем [commentaryVerseClass] — стоять обычный
/// абзац, число статей книги — то, что названо в `commentary.json`,
/// и не ноль, файл с одним именем — один.
/// Иначе [FormatException] с причинами, а файл [outPath] не трогается.
///
/// Изъятые книги названы в `withdrawn` файла `commentary.json`; книга
/// и оттуда, и из `books` — отказ. [version] — версия модуля, по умолчанию
/// версия архива.
CommentaryOutcome buildCommentary(
  List<int> zip,
  String outPath, {
  required DateTime now,
  String? version,
}) {
  final files = readZipFiles(zip);
  final aboutBytes = files.remove(commentaryAboutFile);
  final about = _About.parse(aboutBytes);
  final withdrawn = readWithdrawnBooks(aboutBytes);
  final problems = <String>[
    for (final code in withdrawn)
      if (about.books.containsKey(code)) '$code: a withdrawn book',
  ];
  final check = _Checker(about.numbering, problems);
  for (final place in about.prefaceLinks) {
    check.prefaceLink(place);
  }
  final articles = <_Article>[];
  for (final MapEntry(key: code, value: count) in about.books.entries) {
    final bytes = files.remove('$code.jsonl');
    final book = BookCatalog.bySilCode(code);
    if (bytes == null || book == null) {
      problems.add('$code: ${book == null ? 'unknown book' : 'no file'}');
      continue;
    }
    final own = _readBook(book.number, code, utf8.decode(bytes), problems);
    if (count == 0) {
      problems.add('$code: no articles declared');
    }
    if (own.length != count) {
      problems.add('$code: ${own.length} articles, $count declared');
    }
    final counts = <(int, int, int, int), int>{};
    for (final article in own) {
      final expected = counts.update(
        (
          article.chapter,
          article.verse,
          article.endChapter ?? article.chapter,
          article.end ?? 0,
        ),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      if (article.number != (expected == 1 ? null : expected)) {
        problems.add(switch ((expected, article.number)) {
          (_, null) => '${article.place}: a second article',
          (1, final number) =>
            '${article.place}: article number $number on the first article',
          (_, final number) =>
            '${article.place}: article number $number, not $expected',
        });
      }
      check.article(article);
    }
    articles.addAll(own);
  }
  for (final name in files.keys) {
    problems.add('$name: not declared in $commentaryAboutFile');
  }
  if (articles.isEmpty && problems.isEmpty) {
    problems.add('no articles');
  }
  if (problems.isNotEmpty) {
    final rest = problems.length - _namedProblems;
    throw FormatException(
      [
        ...problems.take(_namedProblems),
        if (rest > 0) 'and $rest more',
      ].join('; '),
    );
  }

  final meta = about.meta(now, version);
  final part = File('$outPath.part')..parent.createSync(recursive: true);
  final writer = ModuleWriter.create(part.path, meta);
  try {
    for (final (kind, text) in about.preface) {
      writer.addPreface(kind, text);
    }
    for (final article in articles) {
      writer.addComment(
        article.book,
        article.chapter,
        article.verse,
        article.html,
        chapterEnd: article.end == null
            ? null
            : article.endChapter ?? article.chapter,
        verseEnd: article.end,
      );
    }
    writer.finish();
    part.renameSync(outPath);
  } on Object {
    writer.abort();
    if (part.existsSync()) {
      part.deleteSync();
    }
    rethrow;
  }

  return CommentaryOutcome(
    id: about.id,
    meta: meta,
    books: _bookCounts(about.books.keys),
    comments: articles.where((a) => a.verse > 0).length,
    bookArticles: articles.where((a) => a.chapter == 0).length,
    chapterArticles: articles
        .where((a) => a.chapter > 0 && a.verse == 0)
        .length,
    links: check.links,
    archiveVersion: about.text['version']!,
    languageName: about.text['languageName']!,
    languageNameEnglish: about.text['languageNameEnglish']!,
    private: about.private,
    withdrawn: withdrawn,
  );
}

/// Коды книг, изъятых из толкования, — `withdrawn` файла `commentary.json`
/// [about]; поля нет — пусто. Не список кодов известных книг —
/// [FormatException].
List<String> readWithdrawnBooks(List<int>? about) {
  final root = about == null ? null : jsonDecode(utf8.decode(about));
  final codes = root is Map<String, Object?> ? root['withdrawn'] : null;
  if (codes == null) {
    return const [];
  }
  if (codes is! List<Object?> ||
      !codes.every((c) => c is String && BookCatalog.bySilCode(c) != null)) {
    throw const FormatException(
      '$commentaryAboutFile: withdrawn is not a list of book codes',
    );
  }

  return codes.cast<String>();
}

// Сведения `commentary.json`.
final class _About {
  _About({
    required this.id,
    required this.numbering,
    required this.direction,
    required this.books,
    required this.text,
    required this.private,
    required this.preface,
  });

  factory _About.parse(List<int>? bytes) {
    if (bytes == null) {
      throw const FormatException('no $commentaryAboutFile in the archive');
    }
    final root = jsonDecode(utf8.decode(bytes));
    if (root is! Map<String, Object?>) {
      throw const FormatException('$commentaryAboutFile is not an object');
    }
    if (root['format'] != commentaryArchiveFormat) {
      throw FormatException(
        '$commentaryAboutFile: format ${root['format']}, '
        'not $commentaryArchiveFormat',
      );
    }
    final text = <String, String>{};
    for (final key in const [
      'id',
      'abbreviation',
      'name',
      'description',
      'language',
      'languageName',
      'languageNameEnglish',
      'script',
      'license',
      'copyright',
      'numbering',
      'version',
    ]) {
      final value = root[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('$commentaryAboutFile: no $key');
      }
      text[key] = value;
    }
    final version = text['version']!;
    if (moduleVersionDate(version) == null) {
      throw FormatException(
        '$commentaryAboutFile: version "$version" is not a date',
      );
    }
    final numbering = VerseScheme.values.asNameMap()[text['numbering']];
    if (numbering != VerseScheme.eng && numbering != VerseScheme.rso) {
      throw FormatException(
        '$commentaryAboutFile: numbering "${text['numbering']}" is not '
        'eng or rso',
      );
    }
    final direction = WritingDirection.values
        .asNameMap()[root['direction'] ?? 'ltr'];
    if (direction == null) {
      throw const FormatException(
        '$commentaryAboutFile: direction is not ltr or rtl',
      );
    }
    final books = root['books'];
    if (books is! Map<String, Object?> || books.values.any((v) => v is! int)) {
      throw const FormatException('$commentaryAboutFile: no books');
    }
    final private = root['private'] ?? false;
    if (private is! bool) {
      throw const FormatException(
        '$commentaryAboutFile: private is not true or false',
      );
    }

    return _About(
      id: text['id']!,
      numbering: numbering!,
      direction: direction,
      books: books.cast<String, int>(),
      text: text,
      private: private,
      preface: _prefaceOf(root['preface']),
    );
  }

  // Предисловие `preface`: статьи с названием и частями. Текст части —
  // строка или список кусков: строка, жирный `{"text", "bold": true}`, ссылка
  // `{"text", "ref": "MAT.5.3"}`. Поля нет — пусто.
  static List<(IntroKind, String)> _prefaceOf(Object? value) {
    const kinds = {
      'title': IntroKind.title,
      'paragraph': IntroKind.paragraph,
      'item': IntroKind.item,
    };
    Never wrong() => throw const FormatException(
      '$commentaryAboutFile: preface is not a list of articles, each with '
      'a title and parts',
    );
    String text(Object? value) => value is String && value.trim().isNotEmpty
        ? writeMarkup([TextRun(value.trim())])
        : wrong();
    MarkupNode piece(Object? value) => switch (value) {
      final String text when text.isNotEmpty => TextRun(text),
      {'text': final String text, 'bold': true}
          when value.length == 2 && text.trim().isNotEmpty =>
        StyledSpan(MarkupStyle.bold, [TextRun(text)]),
      {'text': final String text, 'ref': final String ref}
          when value.length == 2 && text.trim().isNotEmpty =>
        CrossrefLink(
          RefRange.parse(ref) ??
              (throw FormatException(
                '$commentaryAboutFile: preface: link $ref is not a place',
              )),
          [TextRun(text)],
        ),
      _ => wrong(),
    };
    String body(Object? value) {
      if (value is! List<Object?>) {
        return text(value);
      }
      final pieces = [for (final one in value) piece(one)];

      return plainText(pieces).trim().isEmpty ? wrong() : writeMarkup(pieces);
    }

    if (value == null) {
      return const [];
    }
    if (value is! List<Object?>) {
      wrong();
    }
    final parts = <(IntroKind, String)>[];
    for (final article in value) {
      if (article case {'title': final Object? title, 'parts': [_, ...]}) {
        parts.add((IntroKind.article, text(title)));
        for (final part in article['parts']! as List<Object?>) {
          if (part case {'kind': final String kind, 'text': final Object? own}
              when kinds.containsKey(kind)) {
            parts.add((kinds[kind]!, body(own)));
          } else {
            wrong();
          }
        }
      } else {
        wrong();
      }
    }

    return parts;
  }

  final String id;
  final VerseScheme numbering;
  final WritingDirection direction;

  // Код книги → число её статей.
  final Map<String, int> books;
  final Map<String, String> text;
  final bool private;
  final List<(IntroKind, String)> preface;

  // Места, на которые ссылается предисловие.
  Iterable<RefRange> get prefaceLinks => [
    for (final (_, text) in preface)
      for (final node in parseMarkup(text))
        if (node case CrossrefLink(:final target?)) target,
  ];

  ModuleMeta meta(DateTime now, String? version) => ModuleMeta(
    type: ModuleType.commentaries,
    abbreviation: text['abbreviation']!,
    name: text['name']!,
    language: text['language']!,
    direction: direction,
    script: text['script'],
    license: text['license']!,
    copyright: text['copyright'],
    description: text['description'],
    source: 'commentary:$id',
    version: version ?? text['version'],
    created: isoDate(now),
    // Своему файлу метка каталога не положена: приложение ждало бы его
    // оттуда.
    catalog: private ? null : 'hisbible',
    catalogId: private ? null : id,
    numbering: numbering.name,
    generator: currentGenerator,
  );
}

// Статья архива.
final class _Article {
  const _Article(
    this.book,
    this.code,
    this.chapter,
    this.verse,
    this.endChapter,
    this.end,
    this.number,
    this.html,
  );

  final int book;
  final String code;
  final int chapter;
  final int verse;
  // Глава конца, если она другая.
  final int? endChapter;
  final int? end;
  // Какая она по счёту у своего места; у первой номера нет.
  final int? number;
  final String html;

  String get place {
    final to = [?endChapter, ?end].join(':');

    return '$code $chapter:$verse${to.isEmpty ? '' : '-$to'}';
  }
}

List<_Article> _readBook(
  int book,
  String code,
  String text,
  List<String> problems,
) {
  final articles = <_Article>[];
  for (final (i, line) in const LineSplitter().convert(text).indexed) {
    Object? row;
    try {
      row = jsonDecode(line);
    } on FormatException {
      row = null;
    }
    if (row
        case {
          'c': final int chapter,
          'v': final int verse,
          'h': final String html,
        }
        when row['ec'] is int? && row['e'] is int? && row['n'] is int?) {
      articles.add(
        _Article(
          book,
          code,
          chapter,
          verse,
          row['ec'] as int?,
          row['e'] as int?,
          row['n'] as int?,
          html,
        ),
      );
    } else {
      problems.add('$code.jsonl:${i + 1}: not an article');
    }
  }

  return articles;
}

final _tag = RegExp('<(/?)([A-Za-z][A-Za-z0-9]*)([^<>]*)>');

final _verseAttributes = RegExp(
  '^ class="$commentaryVerseClass" title="([^"]*)"\$',
);

// Слова стиха до конца своего абзаца и начало обычного абзаца сразу за ним.
final _verseWords = RegExp(r'((?:(?!</?p\b).)*)</p>(<p>)?', dotAll: true);

// Пробел, записанный сущностью.
final _spaceEntity = RegExp(
  '&(?:nbsp|#0*(?:32|160)|#x0*(?:20|a0));',
  caseSensitive: false,
);

final _href = RegExp(r'^ href="ref:([^"]+)"$');

// Проверка статей: место, теги, ссылки.
final class _Checker {
  _Checker(this._numbering, this._problems);

  final VerseScheme _numbering;
  final List<String> _problems;
  final Map<int, Map<int, int>> _lasts = {};
  int links = 0;

  int _last(int book, int chapter) =>
      (_lasts[book] ??= Versification.standard.lastVerses(
        _numbering,
        book,
      ))[chapter] ??
      0;

  void article(_Article article) {
    final _Article(:book, :chapter, :verse, :endChapter, :end, :place, :html) =
        article;
    final last = _last(book, chapter);
    final single = endChapter == null && end == null;
    final placed = switch ((chapter, verse)) {
      (0, 0) => single,
      (> 0, 0) => single && last > 0,
      (> 0, > 0) =>
        verse <= last &&
            switch ((endChapter, end)) {
              (null, null) => true,
              (null, final end?) => end > verse && end <= last,
              (final endChapter?, final end?) =>
                endChapter > chapter &&
                    end >= 1 &&
                    end <= _last(book, endChapter),
              (_, null) => false,
            },
      _ => false,
    };
    if (!placed) {
      _problems.add('$place: no such place');
    }
    if (html.trim().isEmpty) {
      _problems.add('$place: empty');
    }
    _markup(place, html);
  }

  void _markup(String place, String html) {
    final open = <String>[];
    for (final match in _tag.allMatches(html)) {
      final tag = match[2]!;
      final attributes = match[3]!;
      if (!commentaryTags.contains(tag)) {
        _problems.add('$place: tag <$tag>');
      } else if (match[1]!.isNotEmpty) {
        if (open.isEmpty || open.removeLast() != tag) {
          _problems.add('$place: </$tag> out of place');

          return;
        }
      } else {
        open.add(tag);
        if (tag == 'a') {
          _link(place, attributes);
        } else if (tag == 'p' && _verseAttributes.hasMatch(attributes)) {
          _verse(place, html, match, nested: open.length > 1);
        } else if (attributes.isNotEmpty) {
          _problems.add('$place: attributes of <$tag>');
        }
      }
    }
    if (open.isNotEmpty) {
      _problems.add('$place: <${open.last}> is not closed');
    }
    if (html.replaceAll(_tag, '').contains(RegExp('[<>]'))) {
      _problems.add('$place: a bare < or >');
    }
  }

  // Абзац слов стиха: свёрнутый, он виден только плашкой в начале абзаца
  // за ним.
  void _verse(String place, String html, Match tag, {required bool nested}) {
    if (_blank(_verseAttributes.firstMatch(tag[3]!)![1]!)) {
      _problems.add('$place: a verse paragraph without a title');
    }
    final words = _verseWords.matchAsPrefix(html, tag.end);
    if (nested || words?[2] == null) {
      _problems.add('$place: no paragraph after the verse');
    }
    if (words != null && _blank(words[1]!)) {
      _problems.add('$place: an empty verse paragraph');
    }
  }

  bool _blank(String html) =>
      html.replaceAll(_tag, '').replaceAll(_spaceEntity, ' ').trim().isEmpty;

  /// Ссылка предисловия.
  void prefaceLink(RefRange range) {
    if (!_exists(range)) {
      _problems.add('preface: link ${range.encode()} leads nowhere');
    }
  }

  bool _exists(RefRange range) => [
    range.start,
    ?range.end,
  ].every((v) => v.verse >= 1 && v.verse <= _last(v.book, v.chapter));

  void _link(String place, String attributes) {
    final ref = _href.firstMatch(attributes)?[1];
    final range = ref == null ? null : RefRange.parse(ref);
    if (range == null || !_exists(range)) {
      _problems.add('$place: link$attributes leads nowhere');

      return;
    }
    links++;
  }
}

({int ot, int nt, int dc}) _bookCounts(Iterable<String> codes) {
  var ot = 0;
  var nt = 0;
  var dc = 0;
  for (final code in codes) {
    final info = BookCatalog.bySilCode(code)!;
    if (info.deuterocanonical) {
      dc++;
    } else if (info.testament == Testament.old) {
      ot++;
    } else {
      nt++;
    }
  }

  return (ot: ot, nt: nt, dc: dc);
}
