import 'dart:convert';
import 'dart:io';

import 'package:hisbible_format/hisbible_format.dart';

/// Собирает из `words.json` модули образца для снимков: греческий
/// и еврейский, с переводом слов на русском и английском.
///
/// `dart run site/sample/build_sample.dart <папка>` из корня репозитория.
/// В каталог эти модули не идут.
void main(List<String> arguments) {
  if (arguments.length != 1) {
    stderr.writeln('dart run site/sample/build_sample.dart <папка>');
    exit(64);
  }
  final folder = Directory(arguments.single)..createSync(recursive: true);
  final source = File.fromUri(Platform.script.resolve('words.json'));
  final texts = jsonDecode(source.readAsStringSync()) as Map<String, dynamic>;
  for (final MapEntry(key: name, value: text) in texts.entries) {
    for (final (index, language) in const ['ru', 'en'].indexed) {
      final path = '${folder.path}/sample-$name-$language.hb';
      _write(path, text as Map<String, dynamic>, name, language, index + 1);
      stdout.writeln(path);
    }
  }
}

const _names = {
  ('greek', 'ru'): ('Образец греч.', 'Образец подстрочника, греческий'),
  ('greek', 'en'): ('Sample Gr.', 'Interlinear sample, Greek'),
  ('hebrew', 'ru'): ('Образец евр.', 'Образец подстрочника, еврейский'),
  ('hebrew', 'en'): ('Sample Heb.', 'Interlinear sample, Hebrew'),
};

void _write(
  String path,
  Map<String, dynamic> text,
  String name,
  String language,
  int gloss,
) {
  final hebrew = name == 'hebrew';
  final (abbreviation, title) = _names[(name, language)]!;
  final writer = ModuleWriter.create(
    path,
    ModuleMeta(
      type: ModuleType.bible,
      abbreviation: abbreviation,
      name: title,
      language: language,
      direction: hebrew ? WritingDirection.rtl : WritingDirection.ltr,
      script: hebrew ? 'Hebr' : 'Grek',
      extraScripts: [if (language == 'ru') 'Cyrl' else 'Latn'],
      license: 'PD',
      version: '2026-12-30',
    ),
  );
  try {
    final book = BookCatalog.all.firstWhere(
      (book) => BookCatalog.codeOf(book.number) == text['book'],
    );
    writer.addBook(
      number: book.number,
      shortName: language == 'ru' ? book.ruShort : book.enShort,
      longName: language == 'ru' ? book.ruLong : book.enLong,
      scheme: VerseScheme.eng,
    );
    for (final (index, verse) in (text['verses'] as List).indexed) {
      writer.addVerse(
        book.number,
        text['chapter'] as int,
        index + 1,
        [
          for (final word in verse as List)
            '<g t="${_glossOf((word as List)[gloss] as String)}">${word[0]}</g>',
        ].join(' '),
      );
    }
    writer.finish();
  } on Object {
    writer.abort();
    rethrow;
  }
}

// Слово без перевода приложение узнаёт по дефису и оставляет под ним пусто.
String _glossOf(String gloss) => gloss == '—' ? '-' : gloss;
