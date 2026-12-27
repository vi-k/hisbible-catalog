import 'dart:convert';

import 'package:catalog_builder/src/catalog/overrides.dart';
import 'package:hisbible_format/hisbible_format.dart';

final _id = RegExp(r'\\id\s+([A-Za-z0-9]{3})(?![A-Za-z0-9])');

final _chapter = RegExp(r'\\c\s+(\d+)');

/// Файлы USFM [files] с поправками [fixes] (`Overrides.fixes`) и сообщения
/// о несделанных.
///
/// Поправка — точная замена в тексте главы: от её `\c` до следующего; у глав
/// подряд — от `\c` первой до конца последней. Так переносят границу глав:
/// замена с нею внутри встаёт целиком или не встаёт вовсе, а две, по одной
/// в главе, могли бы разойтись и потерять главу.
///
/// Кусок `from` обязан стоять в этом тексте ровно один раз. Нет его, стоит
/// он дважды или нет самой главы — исходник сменился: текст остаётся как есть,
/// а сообщение называет поправку.
({List<UsfmSource> files, List<String> warnings}) fixSources(
  List<UsfmSource> files,
  Map<SourceChapters, List<SourceFix>> fixes,
) {
  if (fixes.isEmpty) {
    return (files: files, warnings: const []);
  }
  final books = {for (final place in fixes.keys) place.book};
  final found = <SourceChapters>{};
  final warnings = <String>[];
  final fixed = <UsfmSource>[];
  for (final file in files) {
    var text = decodeUsfm(file.bytes);
    final book = _id.firstMatch(text)?[1]?.toUpperCase();
    if (!books.contains(book)) {
      fixed.add(file);
      continue;
    }
    for (final MapEntry(key: place, value: pairs) in fixes.entries) {
      final bounds = place.book == book ? _boundsOf(place, text) : null;
      if (bounds == null) {
        continue;
      }
      found.add(place);
      var part = text.substring(bounds.start, bounds.end);
      for (final fix in pairs) {
        final times = fix.from.allMatches(part).length;
        if (times == 1) {
          part = part.replaceFirst(fix.from, fix.to);
        } else {
          warnings.add('${_name(place)} has "${fix.from}" $times times');
        }
      }
      text = text.replaceRange(bounds.start, bounds.end, part);
    }
    fixed.add((name: file.name, bytes: utf8.encode(text)));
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

// Где в [text] стоят главы [place]; какой-то из крайних нет — `null`.
({int start, int end})? _boundsOf(SourceChapters place, String text) {
  final starts = _chapter.allMatches(text).toList();
  int at(int chapter, int from) =>
      starts.indexWhere((start) => int.parse(start[1]!) == chapter, from);
  final first = at(place.chapter, 0);
  final last = first < 0 ? -1 : at(place.last, first);

  return last < 0
      ? null
      : (
          start: starts[first].start,
          end: last + 1 < starts.length ? starts[last + 1].start : text.length,
        );
}

String _name(SourceChapters place) =>
    '${place.book} ${place.chapter}'
    '${place.last == place.chapter ? '' : '-${place.last}'}';
