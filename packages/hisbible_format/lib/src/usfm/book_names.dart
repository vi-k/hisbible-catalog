import 'package:hisbible_format/src/usfm/book_names_en.dart';
import 'package:hisbible_format/src/usfm/book_names_ru.dart';

// Таблицы названий книг по языкам: код языка → номер книги справочника →
// названия. Язык без таблицы не в реестре. Чтобы добавить язык, нужен
// файл `book_names_<язык>.dart` с такой же таблицей и строка здесь.
final Map<String, Map<int, List<String>>> _tables = {
  'en': englishBookNames,
  'ru': russianBookNames,
};

/// Названия книг на языке [language] (`en`, `ru-RU` — берётся часть до
/// дефиса): номер книги справочника → названия, с которыми книгу пишут
/// в местах `\xt`; `null` — таблицы для языка нет.
///
/// Названия, которые у разных переводов значат разные книги, в таблицу
/// не входят.
Map<int, List<String>>? bookNamesOf(String language) =>
    _tables[language.split('-').first];

/// Названия из таблицы языка [language] для книг справочника, которых
/// нет среди [present]; пусто, если таблицы нет.
Map<int, List<String>> missingBookNames(String language, Set<int> present) => {
  for (final MapEntry(:key, :value)
      in (bookNamesOf(language) ?? const <int, List<String>>{}).entries)
    if (!present.contains(key)) key: value,
};
