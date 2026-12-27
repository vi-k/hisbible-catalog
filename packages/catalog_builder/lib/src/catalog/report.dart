import 'package:catalog_builder/src/build/module_build.dart';

/// Отчёт прогона сборки каталога, `out/report.md`.
final class BuildReport {
  /// Создаёт отчёт прогона [date].
  const BuildReport({
    required this.date,
    this.built = const [],
    this.unchanged = const [],
    this.withdrawn = const [],
    this.failed = const {},
    this.warnings = const {},
    this.waiting = const [],
    this.skipped = const {},
    this.deletions = const [],
    this.deleted = const [],
    this.deletionProblems = const [],
    this.stopped,
    this.withdrawalRefused,
    this.rebuildMissed = const [],
    this.rebuildBefore,
    this.agedRebuilt = 0,
    this.agedLeft = 0,
    this.staleRebuilt = 0,
    this.staleLeft = 0,
    this.xtLinked = 0,
    this.xtByHref = 0,
    this.xtUnresolved = 0,
    this.commentaries = const {},
    this.editions = const {},
    this.editionsFailed = const [],
    this.authors = const {},
    this.authorsFailed = const [],
    this.numberingHeld = const {},
  });

  /// Дата прогона, `YYYY-MM-DD`.
  final String date;

  /// Id собранных и выложенных модулей.
  final List<String> built;

  /// Id переводов без изменений.
  final List<String> unchanged;

  /// Id отозванных модулей.
  final List<String> withdrawn;

  /// Не собранные или не прошедшие проверку: id → причины.
  final Map<String, List<String>> failed;

  /// Предупреждения сборки по собранным модулям: id → предупреждения.
  final Map<String, List<String>> warnings;

  /// Id новых и обновлённых переводов, отложенных пределом `limit`.
  final List<String> waiting;

  /// Пропущенные строки таблицы переводов: `translationId` → что не так.
  final Map<String, String> skipped;

  /// Файлы выпусков к удалению следующим прогоном: `<выпуск>/<файл>`.
  final List<String> deletions;

  /// Файлы прошлого прогона, удалённые в начале этого: `<выпуск>/<файл>`.
  final List<String> deleted;

  /// Почему не удалились файлы прошлого прогона; они ждут следующего.
  final List<String> deletionProblems;

  /// Почему прогон остановился раньше, или `null`, если дошёл до конца.
  final String? stopped;

  /// Почему прогон никого не отозвал, или `null`.
  final String? withdrawalRefused;

  /// Id из `--rebuild`, которые прогон не собрал: не взял, сборка
  /// не прошла или ждёт следующего прогона.
  final List<String> rebuildMissed;

  /// Дата ключа `--rebuild-before` или `null`, если ключа не было.
  final String? rebuildBefore;

  /// Сколько модулей прогон пересобрал по `--rebuild-before`.
  final int agedRebuilt;

  /// Сколько модулей по `--rebuild-before` осталось: не дошли или не
  /// собрались. Прогон с тем же ключом продолжит с них.
  final int agedLeft;

  /// Сколько модулей прогон пересобрал, потому что их собрала другая версия
  /// сборщика (`generator`).
  final int staleRebuilt;

  /// Сколько таких модулей осталось: не дошли или не собрались. Они ждут
  /// следующего прогона с прежней записью, это не ошибка.
  final int staleLeft;

  /// Сколько `\xt` (элементов, не ссылок) собранных за прогон модулей стали
  /// ссылками, в том числе по `link-href`; частично разобранный `\xt`
  /// считается разобранным.
  final int xtLinked;

  /// Сколько из них — по `link-href`.
  final int xtByHref;

  /// Сколько `\xt` остались текстом.
  final int xtUnresolved;

  /// Собранные модули толкований: id → числа толкований, статей и ссылок.
  final Map<String, String> commentaries;

  /// Собранные издания: id → строка итога и предупреждения сборки.
  final Map<String, ({String summary, List<String> warnings})> editions;

  /// Id изданий и толкований из своих архивов, которые прогон не собрал или
  /// не прочёл: их прежняя запись
  /// осталась, а прогон должен покраснеть.
  final List<String> editionsFailed;

  /// Что сказать о [editionsFailed], или `null`, если не собраны все.
  String? get editionProblem => editionsFailed.isEmpty
      ? null
      : 'Edition not built: ${editionsFailed.join(', ')}. The previous '
            'entry stays; the reasons are under Editions';

  /// Собранные модули авторов: id → строка итога; несобранный — с причинами.
  final Map<String, ({String summary, List<String> warnings})> authors;

  /// Id модулей авторов, которые прогон не собрал: их прежняя запись
  /// осталась, а прогон должен покраснеть.
  final List<String> authorsFailed;

  /// Что сказать о [authorsFailed], или `null`, если не собраны все.
  String? get authorProblem => authorsFailed.isEmpty
      ? null
      : 'Author module not built: ${authorsFailed.join(', ')}. The previous '
            'entry stays; the reasons are under Authors';

  /// Версии, которые не вышли, потому что считают стихи не так, как
  /// выпущенные: id → перемены и чем их подтвердить. Прежняя версия осталась,
  /// а прогон должен покраснеть.
  final Map<String, List<String>> numberingHeld;

  /// Что сказать о [numberingHeld], или `null`, если вышли все.
  String? get numberingProblem => numberingHeld.isEmpty
      ? null
      : 'Numbering changed: ${(numberingHeld.keys.toList()..sort()).join(', ')}'
            '. The previous version stays; the chapters are under Numbering '
            'changed';

  /// Что сказать о [rebuildMissed], или `null`, если пересобраны все.
  String? get rebuildProblem => rebuildMissed.isEmpty
      ? null
      : 'Rebuild not done: ${rebuildMissed.join(', ')}. Ids given to '
            '--rebuild are not remembered: request them again (in the '
            'workflow, the rebuild input)';

  /// Отчёт в Markdown.
  ///
  /// Переводы без изменений и отложенные даны только числом: их бывает
  /// больше тысячи.
  String toMarkdown() {
    final out = StringBuffer()
      ..writeln('# Catalog build $date')
      ..writeln()
      ..writeln('- Built: ${built.length}')
      ..writeln('- Unchanged: ${unchanged.length}')
      ..writeln('- Withdrawn: ${withdrawn.length}')
      ..writeln('- Failed: ${failed.length}')
      ..writeln('- Waiting for the next run: ${waiting.length}')
      ..writeln('- Skipped rows: ${skipped.length}')
      ..writeln('- Release files deleted: ${deleted.length}')
      ..writeln('- Release files to delete: ${deletions.length}');
    if (rebuildBefore case final date?) {
      out.writeln(
        '- Rebuild before $date: $agedRebuilt rebuilt, $agedLeft left',
      );
    }
    if (staleRebuilt + staleLeft > 0) {
      out.writeln(
        '- Rebuild for $currentGenerator: $staleRebuilt rebuilt, '
        '$staleLeft left',
      );
    }
    if (built.isNotEmpty) {
      out.writeln(
        '- Cross reference links: $xtLinked ($xtByHref by link-href), '
        'unresolved $xtUnresolved',
      );
    }
    if (stopped case final stopped?) {
      out
        ..writeln()
        ..writeln('**$stopped; the rest waits for the next run.**');
    }
    for (final problem in [
      ?withdrawalRefused,
      ?rebuildProblem,
      ?editionProblem,
      ?authorProblem,
      ?numberingProblem,
    ]) {
      out
        ..writeln()
        ..writeln('**$problem.**');
    }
    void list(String title, Iterable<String> items) {
      if (items.isEmpty) {
        return;
      }
      out
        ..writeln()
        ..writeln('## $title')
        ..writeln();
      for (final item in items) {
        out.writeln('- $item');
      }
    }

    void sections(String title, Map<String, List<String>> items) {
      if (items.isEmpty) {
        return;
      }
      out
        ..writeln()
        ..writeln('## $title');
      for (final id in items.keys.toList()..sort()) {
        out
          ..writeln()
          ..writeln('### `$id`')
          ..writeln();
        for (final item in items[id]!) {
          out.writeln('- ${_escaped(item)}');
        }
      }
    }

    list('Built', [for (final id in built) '`$id`']);
    list('Commentaries', [
      for (final id in commentaries.keys.toList()..sort())
        '`$id`: ${commentaries[id]}',
    ]);
    for (final (title, modules) in [
      ('Editions', editions),
      ('Authors', authors),
    ]) {
      if (modules.isEmpty) {
        continue;
      }
      out
        ..writeln()
        ..writeln('## $title')
        ..writeln();
      for (final id in modules.keys.toList()..sort()) {
        final (:summary, :warnings) = modules[id]!;
        out.writeln('- `$id`: $summary');
        for (final warning in warnings) {
          out.writeln('  - ${_escaped(warning)}');
        }
      }
    }
    sections('Numbering changed', numberingHeld);
    sections('Failed', failed);
    list('Skipped rows', [
      for (final id in skipped.keys.toList()..sort())
        _skippedLine(id, skipped[id]!),
    ]);
    list('Withdrawn', [for (final id in withdrawn) '`$id`']);
    sections('Warnings', warnings);
    list('Release files deleted', [for (final file in deleted) '`$file`']);
    list('Release files not deleted', [
      for (final problem in deletionProblems) _escaped(problem),
    ]);
    list('Release files to delete next run', [
      for (final file in deletions) '`$file`',
    ]);

    return out.toString();
  }
}

// Строка пропущенной строки таблицы [id] с причиной [reason].
String _skippedLine(String id, String reason) {
  final name = id.isEmpty ? '(no translationId)' : _escaped(id);

  return '$name: ${_escaped(reason)}';
}

// В причинах и предупреждениях бывают `\v`, `|strong=` и подобное: знаки
// разметки Markdown экранируются, чтобы отчёт показал их как есть.
String _escaped(String text) => text.replaceAllMapped(
  RegExp(r'[\\`*_<>|\[\]]'),
  (match) => '\\${match[0]}',
);
