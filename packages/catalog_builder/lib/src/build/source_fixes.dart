import 'dart:convert';

import 'package:catalog_builder/src/catalog/overrides.dart';
import 'package:hisbible_format/hisbible_format.dart';

final _id = RegExp(r'\\id\s+([A-Za-z0-9]{3})(?![A-Za-z0-9])');

final _chapter = RegExp(r'\\c\s+(\d+)');

/// Файлы USFM [files] с поправками [fixes] (`Overrides.fixes`) и сообщения
/// о несделанных.
///
/// Поправка — точная замена в тексте главы: от её `\c` до следующего.
/// Кусок `from` обязан стоять в главе ровно один раз. Нет его, стоит
/// он дважды или нет самой главы — исходник сменился: глава остаётся как есть,
/// а сообщение называет поправку.
({List<UsfmSource> files, List<String> warnings}) fixSources(
  List<UsfmSource> files,
  Map<SourceChapter, List<SourceFix>> fixes,
) {
  if (fixes.isEmpty) {
    return (files: files, warnings: const []);
  }
  final books = {for (final chapter in fixes.keys) chapter.book};
  final found = <SourceChapter>{};
  final warnings = <String>[];
  final fixed = <UsfmSource>[];
  for (final file in files) {
    final text = decodeUsfm(file.bytes);
    final book = _id.firstMatch(text)?[1]?.toUpperCase();
    if (!books.contains(book)) {
      fixed.add(file);
      continue;
    }
    final starts = _chapter.allMatches(text).toList();
    final result = StringBuffer(
      text.substring(0, starts.firstOrNull?.start ?? text.length),
    );
    for (final (index, start) in starts.indexed) {
      final end = index + 1 < starts.length
          ? starts[index + 1].start
          : text.length;
      final place = (book: book!, chapter: int.parse(start[1]!));
      var chapter = text.substring(start.start, end);
      for (final fix in fixes[place] ?? const <SourceFix>[]) {
        final times = fix.from.allMatches(chapter).length;
        if (times == 1) {
          chapter = chapter.replaceFirst(fix.from, fix.to);
        } else {
          warnings.add('${_name(place)} has "${fix.from}" $times times');
        }
      }
      found.add(place);
      result.write(chapter);
    }
    fixed.add((name: file.name, bytes: utf8.encode(result.toString())));
  }

  return (
    files: fixed,
    warnings: [
      for (final warning in [
        ...warnings,
        for (final place in fixes.keys)
          if (!found.contains(place)) 'no ${_name(place)}',
      ])
        'overrides.json: a fix is not made, the source has changed: $warning',
    ],
  );
}

String _name(SourceChapter place) => '${place.book} ${place.chapter}';
