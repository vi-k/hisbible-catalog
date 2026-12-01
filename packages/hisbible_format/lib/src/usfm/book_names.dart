import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/src/usfm/book_names_en.dart';
import 'package:hisbible_format/src/usfm/book_names_ru.dart';

// Таблицы названий книг по языкам: код языка → номер книги справочника →
// названия. Язык без таблицы не в реестре. Чтобы добавить язык, нужен
// файл `book_names_<язык>.dart` с такой же таблицей и строка здесь.
// Рядом с таблицей — нумерация стихов, по которой пишут места на этом
// языке: английские тексты считают по `eng`, русские по Синодальному.
final Map<String, ({Map<int, List<String>> names, VerseScheme scheme})>
_tables = {
  'en': (names: englishBookNames, scheme: VerseScheme.eng),
  'ru': (names: russianBookNames, scheme: VerseScheme.rso),
};

/// Нумерация, по которой на языке [language] пишут места; `null` —
/// таблицы для языка нет.
VerseScheme? bookSchemeOf(String language) =>
    _tables[language.split('-').first]?.scheme;

/// Названия книг на языке [language] (`en`, `ru-RU` — берётся часть до
/// дефиса): номер книги справочника → названия, с которыми книгу пишут
/// в местах `\xt`; `null` — таблицы для языка нет.
///
/// Названия, которые у разных переводов значат разные книги, в таблицу
/// не входят.
Map<int, List<String>>? bookNamesOf(String language) =>
    _tables[language.split('-').first]?.names;

/// Названия из таблицы языка [language] для книг справочника, которых
/// нет среди [present]; пусто, если таблицы нет.
Map<int, List<String>> missingBookNames(String language, Set<int> present) => {
  for (final MapEntry(:key, :value)
      in (bookNamesOf(language) ?? const <int, List<String>>{}).entries)
    if (!present.contains(key)) key: value,
};
