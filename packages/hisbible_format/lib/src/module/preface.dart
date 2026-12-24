import 'package:hisbible_format/src/module/bible_module.dart';
import 'package:hisbible_format/src/module/schema.dart';
import 'package:sqlite3/sqlite3.dart';

/// Строки таблицы `intros` файла [db] с кодом книги [code] по `position`;
/// незнакомый вид пропускается. Таблица в файле есть.
List<Intro> readIntros(Database db, String code) {
  return [
    for (final row in db.select(
      'SELECT position, kind, text FROM intros WHERE book = ? '
      'ORDER BY position',
      [code],
    ))
      if ((row.columnAt(0), introKindOfValue(row.columnAt(1)), row.columnAt(2))
          case (final int position, final IntroKind kind, final String text))
        Intro(position, kind, text),
  ];
}

/// Предисловие из частей [parts] по статьям — правило
/// [BibleModule.prefaceArticles].
List<PrefaceArticle> prefaceArticlesOf(List<Intro> parts) {
  final articles = <PrefaceArticle>[];
  String? title;
  String? author;
  var own = <Intro>[];
  var opened = false;
  void close() {
    if (opened || own.isNotEmpty || author != null) {
      articles.add(
        PrefaceArticle(title, List.unmodifiable(own), author: author),
      );
    }
  }

  for (final part in parts) {
    switch (part.kind) {
      case IntroKind.article:
        close();
        title = part.text;
        author = null;
        own = [];
        opened = true;
      case IntroKind.author:
        author = part.text;
      case IntroKind.title ||
          IntroKind.paragraph ||
          IntroKind.item ||
          IntroKind.bookTitle ||
          IntroKind.bookSubtitle:
        own.add(part);
    }
  }
  close();

  return articles;
}
