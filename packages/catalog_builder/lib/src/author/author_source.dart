import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:hisbible_format/hisbible_format.dart';
import 'package:path/path.dart' as p;

/// Папка настроек модулей авторов в корне открытого репозитория:
/// `authors/<id>.json`.
const authorsDir = 'authors';

/// Книга модуля автора в его настройках.
final class AuthorBook {
  /// Создаёт книгу настроек.
  const AuthorBook({
    required this.number,
    required this.scheme,
    required this.letters,
    this.chapterSchemes = const {},
  });

  /// Номер книги справочника.
  final int number;

  /// Схема нумерации книги.
  final VerseScheme scheme;

  /// Главы, которые считают стихи не так, как книга: глава → схема.
  final Map<int, VerseScheme> chapterSchemes;

  /// Сколько букв в книге было, когда писали настройки: книга, ставшая
  /// заметно короче, не выпускается.
  final int letters;
}

/// У каких книг модуля автора остаются номера Стронга.
enum AuthorStrongBooks {
  /// У всех.
  all,

  /// Только у Нового Завета.
  nt,

  /// Ни у одной.
  none,
}

/// Настройки модуля автора: файл, который автор держит на своём сайте
/// и сам обновляет, а каталог превращает в модуль.
final class AuthorSource {
  /// Создаёт настройки из полей файла `authors/<id>.json`.
  const AuthorSource({
    required this.id,
    required this.abbreviation,
    required this.name,
    required this.citation,
    required this.description,
    required this.language,
    required this.languageName,
    required this.languageNameEnglish,
    required this.script,
    required this.direction,
    required this.license,
    required this.copyright,
    required this.sourceUrl,
    required this.archiveUrl,
    required this.counts,
    required this.books,
    required this.settingsSha256,
    this.allowOlder,
    this.interlinear = false,
    this.strongPrefix = 'G',
    this.strongBooks = AuthorStrongBooks.all,
    this.extraScripts = const [],
  });

  /// Id модуля в каталоге.
  final String id;

  /// Аббревиатура перевода.
  final String abbreviation;

  /// Название перевода.
  final String name;

  /// Подпись перевода за местом цитаты (`citation` модуля).
  final String citation;

  /// Описание перевода.
  final String description;

  /// Код языка BCP 47.
  final String language;

  /// Название языка на нём самом.
  final String languageName;

  /// Название языка по-английски.
  final String languageNameEnglish;

  /// Код письменности ISO 15924.
  final String script;

  /// Направление письма.
  final WritingDirection direction;

  /// Лицензия модуля.
  final String license;

  /// Правообладатель и условия.
  final String copyright;

  /// Страница источника.
  final String sourceUrl;

  /// Адрес архива на сайте автора.
  final Uri archiveUrl;

  /// Сколько в переводе было разметки, когда писали настройки, по именам
  /// [authorCountNames]: перевод, где её стало заметно меньше,
  /// не выпускается.
  final Map<String, int> counts;

  /// Книги перевода: номер книги справочника → книга.
  final Map<int, AuthorBook> books;

  /// SHA-256 байтов файла настроек.
  final String settingsSha256;

  /// SHA-256 архива, который можно выпустить, хотя он старше выпущенного;
  /// `null` — такого нет.
  final String? allowOlder;

  /// Подстрочник: за словами оригинала стоит их перевод (`<n>…</n>`).
  final bool interlinear;

  /// Чьи номера Стронга в модуле: `G` — греческие, `H` — еврейские.
  final String strongPrefix;

  /// У каких книг остаются номера Стронга.
  final AuthorStrongBooks strongBooks;

  /// Письменности букв стихов, кроме [script]: коды ISO 15924.
  final List<String> extraScripts;

  /// Остаются ли номера Стронга у книги [number].
  bool keepsStrong(int number) => switch (strongBooks) {
    AuthorStrongBooks.all => true,
    AuthorStrongBooks.nt =>
      BookCatalog.byNumber(number)?.testament == Testament.newTestament,
    AuthorStrongBooks.none => false,
  };
}

// Поля-строки файла настроек; нужны все.
const _textFields = {
  'id',
  'abbreviation',
  'name',
  'citation',
  'description',
  'language',
  'languageName',
  'languageNameEnglish',
  'script',
  'direction',
  'license',
  'copyright',
  'sourceUrl',
  'archiveUrl',
};

// Код письменности ISO 15924.
final _scriptCode = RegExp(r'^[A-Z][a-z]{3}$');

// SHA-256 шестнадцатеричными строчными цифрами.
final _sha256 = RegExp(r'^[0-9a-f]{64}$');

// Номер главы в `chapters`: без нулей впереди и знака.
final _chapterNumber = RegExp(r'^[1-9][0-9]*$');

/// Поля объекта `counts` настроек: заголовки, части стихов, сноски и номера
/// Стронга.
const authorCountNames = {'headings', 'parts', 'footnotes', 'strong'};

/// Ещё одно поле `counts` — у подстрочника: переводы слов.
const authorGlossesCount = 'glosses';

/// Читает настройки модуля автора из [file].
///
/// Нужны все поля, кроме `allowOlder`, `interlinear`, `strongPrefix`,
/// `strongBooks` и `extraScripts`; `id` — по имени файла, `archiveUrl` —
/// адрес https. `counts` — объект с числами [authorCountNames],
/// а у подстрочника ещё [authorGlossesCount]. `books` — объект: код книги →
/// `scheme`, `letters` и необязательный `chapters` (номер главы → схема).
/// Незнакомое поле, незнакомая или повторённая книга, незнакомая схема —
/// [FormatException].
AuthorSource readAuthorSource(File file) {
  final bytes = file.readAsBytesSync();
  Never fail(String problem) =>
      throw FormatException('${p.basename(file.path)}: $problem');

  final String text;
  final Object? decoded;
  try {
    text = utf8.decode(bytes);
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    fail(e.message);
  }
  if (decoded is! Map<String, Object?>) {
    fail('not a JSON object');
  }
  final json = decoded;
  final unknown = json.keys.toSet().difference({
    ..._textFields,
    'counts',
    'books',
    'allowOlder',
    'interlinear',
    'strongPrefix',
    'strongBooks',
    'extraScripts',
  });
  if (unknown.isNotEmpty) {
    fail('unknown fields: ${unknown.join(', ')}');
  }
  final missing = [
    for (final key in _textFields)
      if (json[key] case final Object? value
          when value is! String || value.trim().isEmpty)
        key,
  ];
  if (missing.isNotEmpty) {
    fail('no text in fields: ${missing.join(', ')}');
  }
  String field(String key) => json[key]! as String;

  final id = p.basenameWithoutExtension(file.path);
  if (field('id') != id) {
    fail('id ${field('id')} is not the file name $id');
  }
  final direction = switch (field('direction')) {
    'ltr' => WritingDirection.ltr,
    'rtl' => WritingDirection.rtl,
    final other => fail('direction $other is not ltr or rtl'),
  };
  final archiveUrl = Uri.tryParse(field('archiveUrl'));
  if (archiveUrl == null ||
      !archiveUrl.isScheme('https') ||
      archiveUrl.host.isEmpty) {
    fail('archiveUrl ${field('archiveUrl')} is not an https address');
  }
  final allowOlder = json['allowOlder'];
  if (allowOlder != null &&
      (allowOlder is! String || !_sha256.hasMatch(allowOlder))) {
    fail('allowOlder $allowOlder is not a sha256');
  }
  final interlinear = json['interlinear'] ?? false;
  if (interlinear is! bool) {
    fail('interlinear $interlinear is not true or false');
  }
  final strongPrefix = json['strongPrefix'] ?? 'G';
  if (strongPrefix != 'G' && strongPrefix != 'H') {
    fail('strongPrefix $strongPrefix is not G or H');
  }
  final strongBooks = json['strongBooks'] ?? AuthorStrongBooks.all.name;
  final extraScripts = json['extraScripts'] ?? const <Object?>[];
  if (extraScripts is! List<Object?> ||
      extraScripts.any((s) => s is! String || !_scriptCode.hasMatch(s))) {
    fail('extraScripts $extraScripts is not a list of script codes');
  }

  return AuthorSource(
    id: id,
    abbreviation: field('abbreviation'),
    name: field('name'),
    citation: field('citation'),
    description: field('description'),
    language: field('language'),
    languageName: field('languageName'),
    languageNameEnglish: field('languageNameEnglish'),
    script: field('script'),
    direction: direction,
    license: field('license'),
    copyright: field('copyright'),
    sourceUrl: field('sourceUrl'),
    archiveUrl: archiveUrl,
    counts: _readCounts(json['counts'], {
      ...authorCountNames,
      if (interlinear) authorGlossesCount,
    }, fail),
    books: _readBooks(json['books'], text, fail),
    settingsSha256: crypto.sha256.convert(bytes).toString(),
    allowOlder: allowOlder as String?,
    interlinear: interlinear,
    strongPrefix: strongPrefix as String,
    strongBooks:
        AuthorStrongBooks.values.asNameMap()[strongBooks] ??
        fail('strongBooks $strongBooks is not all, nt or none'),
    extraScripts: List.unmodifiable(extraScripts.cast<String>()),
  );
}

// Числа [names] из поля `counts` ([value]); о непонятном говорит [fail].
Map<String, int> _readCounts(
  Object? value,
  Set<String> names,
  Never Function(String problem) fail,
) {
  if (value is! Map<String, Object?>) {
    fail('counts is not an object');
  }
  final unknown = value.keys.toSet().difference(names);
  if (unknown.isNotEmpty) {
    fail('counts: unknown fields: ${unknown.join(', ')}');
  }

  return Map.unmodifiable({
    for (final name in names)
      name: switch (value[name]) {
        final int count when count >= 0 => count,
        final other => fail('counts: $name $other is not a number'),
      },
  });
}

// Книги из поля `books` ([value]) файла [text]; о непонятном говорит [fail].
Map<int, AuthorBook> _readBooks(
  Object? value,
  String text,
  Never Function(String problem) fail,
) {
  if (value is! Map<String, Object?> || value.isEmpty) {
    fail('books is not an object with books');
  }
  VerseScheme schemeOf(String where, Object? name) =>
      schemeOfValue(name) ?? fail('books: $where: $name is not a verse scheme');

  final books = <int, AuthorBook>{};
  for (final MapEntry(key: code, value: json) in value.entries) {
    final number = BookCatalog.numberOfCode(code);
    if (number == null || BookCatalog.codeOf(number) != code) {
      fail('books: $code is not a book code');
    }
    // Из повторённых ключей `jsonDecode` молча оставляет последний.
    if (RegExp('"$code"\\s*:').allMatches(text).length > 1) {
      fail('books: $code is there twice');
    }
    if (json is! Map<String, Object?>) {
      fail('books: $code is not an object');
    }
    final unknown = json.keys.toSet().difference(const {
      'scheme',
      'chapters',
      'letters',
    });
    if (unknown.isNotEmpty) {
      fail('books: $code: unknown fields: ${unknown.join(', ')}');
    }
    final scheme = schemeOf(code, json['scheme']);
    // Таблицы нумерации не знают ни книгу вне справочника, ни его книги без
    // кода SIL: второго Товита, Псалмы Соломона, Оды и второго Даниила.
    if (BookCatalog.byNumber(number)?.silCode == null &&
        scheme != VerseScheme.eng) {
      fail('books: $code: a book without numbering tables takes only eng');
    }
    final letters = json['letters'];
    if (letters is! int || letters <= 0) {
      fail('books: $code: letters $letters is not a positive number');
    }
    final chapters = json['chapters'] ?? const <String, Object?>{};
    if (chapters is! Map<String, Object?>) {
      fail('books: $code: chapters is not an object');
    }
    final chapterSchemes = <int, VerseScheme>{};
    for (final MapEntry(:key, value: name) in chapters.entries) {
      final chapter = _chapterNumber.hasMatch(key) ? int.tryParse(key) : null;
      if (chapter == null || chapter > maxChapterNumber) {
        fail('books: $code: $key is not a chapter');
      }
      chapterSchemes[chapter] = schemeOf('$code $key', name);
    }
    books[number] = AuthorBook(
      number: number,
      scheme: scheme,
      letters: letters,
      chapterSchemes: Map.unmodifiable(chapterSchemes),
    );
  }

  return Map.unmodifiable(books);
}

/// Настройки модулей авторов из [root]`/authors/` по именам файлов `.json`
/// и файлы, которые не читаются: id (имя файла) → причина.
({List<AuthorSource> authors, Map<String, String> broken}) scanAuthors(
  Directory root,
) {
  final authors = <AuthorSource>[];
  final broken = <String, String>{};
  final dir = Directory(p.join(root.path, authorsDir));
  if (!dir.existsSync()) {
    return (authors: authors, broken: broken);
  }
  final files = [
    for (final file in dir.listSync().whereType<File>())
      if (p.extension(file.path) == '.json') file,
  ]..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    try {
      authors.add(readAuthorSource(file));
    } on FormatException catch (e) {
      broken[p.basenameWithoutExtension(file.path)] = e.message;
    } on FileSystemException catch (e) {
      broken[p.basenameWithoutExtension(file.path)] = '$e';
    }
  }

  return (authors: authors, broken: broken);
}

/// Отпечаток сборки: настройки [source] и архив с SHA-256 [archiveSha256].
///
/// Меняется от любой правки файла настроек и от нового архива.
String authorDigest(AuthorSource source, String archiveSha256) => crypto.sha256
    .convert(utf8.encode('${source.settingsSha256}\n$archiveSha256'))
    .toString();
