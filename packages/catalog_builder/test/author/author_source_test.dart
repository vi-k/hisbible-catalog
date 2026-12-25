import 'dart:io';

import 'package:catalog_builder/catalog_builder.dart';
import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

import 'author_fixture.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('author_source_test');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test('reads every field', () {
    final json = authorJson();
    json['allowOlder'] = 'a' * 64;
    (json['books']! as Map)['PSA'] = {
      'scheme': 'lxx',
      'chapters': {'115': 'rso'},
      'letters': 5,
    };

    final source = readAuthorSource(writeAuthor(root, json));

    expect(source.id, authorId);
    expect(source.abbreviation, 'Автор LXX');
    expect(source.name, 'Перевод с греческого');
    expect(source.citation, 'пер. А. А. Автора');
    expect(source.description, 'Описание перевода');
    expect(source.language, 'ru');
    expect(source.languageName, 'Русский');
    expect(source.languageNameEnglish, 'Russian');
    expect(source.script, 'Cyrl');
    expect(source.direction, WritingDirection.ltr);
    expect(source.license, 'CC-BY-NC-4.0');
    expect(source.copyright, '(c) Автор');
    expect(source.sourceUrl, 'https://example.org/author/');
    expect(source.archiveUrl, Uri.parse(authorArchive));
    expect(source.allowOlder, 'a' * 64);
    expect(source.counts, {
      'headings': 3,
      'parts': 2,
      'footnotes': 2,
      'strong': 11,
    });
    expect(source.interlinear, isFalse);
    expect(source.strongPrefix, 'G');
    expect(source.keepsStrong(10), isTrue);
    expect(source.extraScripts, isEmpty);
    expect(source.books.keys, [10, 341, 230]);
    expect(source.books[10]!.scheme, VerseScheme.rsc);
    expect(source.books[10]!.letters, 62);
    expect(source.books[10]!.chapterSchemes, isEmpty);
    expect(source.books[230]!.chapterSchemes, {115: VerseScheme.rso});
  });

  test('reads the fields of an interlinear text', () {
    AuthorSource read(String strongBooks) {
      final json = authorJson()
        ..['interlinear'] = true
        ..['strongPrefix'] = 'H'
        ..['strongBooks'] = strongBooks
        ..['extraScripts'] = ['Ethi'];
      (json['counts']! as Map)['glosses'] = 7;

      return readAuthorSource(writeAuthor(root, json));
    }

    final source = read('nt');
    expect(source.interlinear, isTrue);
    expect(source.strongPrefix, 'H');
    expect(source.extraScripts, ['Ethi']);
    expect(source.counts['glosses'], 7);
    // Бытие, Матфей и книга вне справочника.
    expect([10, 470, 341].map(source.keepsStrong), [false, true, false]);
    expect([10, 470].map(read('all').keepsStrong), [true, true]);
    expect([10, 470].map(read('none').keepsStrong), [false, false]);
  });

  Map<String, Object?> genesis(Map<String, Object?> json) =>
      (json['books']! as Map<String, Object?>)['GEN']! as Map<String, Object?>;

  final refusals = <String, (void Function(Map<String, Object?>), String)>{
    'a missing field': ((j) => j.remove('citation'), 'citation'),
    'a blank field': ((j) => j['name'] = ' ', 'name'),
    'a field that is not text': ((j) => j['license'] = 4, 'license'),
    'an unknown field': ((j) => j['licence'] = 'PD', 'licence'),
    'an id other than the file name': ((j) => j['id'] = 'other', 'other'),
    'an unknown direction': ((j) => j['direction'] = 'up', 'up'),
    'an address without https': (
      (j) => j['archiveUrl'] = 'http://example.org/a.zip',
      'http://example.org',
    ),
    'allowOlder that is not a sha256': (
      (j) => j['allowOlder'] = 'yes',
      'allowOlder',
    ),
    'no counts': ((j) => j.remove('counts'), 'counts'),
    'a missing count': (
      (j) => (j['counts']! as Map).remove('footnotes'),
      'counts: footnotes null',
    ),
    'a count that is not a number': (
      (j) => (j['counts']! as Map)['strong'] = '13',
      'counts: strong 13',
    ),
    'an unknown count': (
      (j) => (j['counts']! as Map)['verses'] = 4,
      'counts: unknown fields: verses',
    ),
    'a count of translations in a text without them': (
      (j) => (j['counts']! as Map)['glosses'] = 4,
      'counts: unknown fields: glosses',
    ),
    'an interlinear text without a count of translations': (
      (j) => j['interlinear'] = true,
      'counts: glosses null',
    ),
    'interlinear that is not a flag': (
      (j) => j['interlinear'] = 'yes',
      'interlinear yes',
    ),
    'an unknown prefix': ((j) => j['strongPrefix'] = 'A', 'strongPrefix A'),
    'unknown books of numbers': (
      (j) => j['strongBooks'] = 'ot',
      'strongBooks ot',
    ),
    'a script that is not a code': (
      (j) => j['extraScripts'] = ['ethi'],
      'extraScripts [ethi]',
    ),
    'no books': ((j) => j['books'] = <String, Object?>{}, 'books'),
    'an unknown book': (
      (j) => (j['books']! as Map)['XYZ'] = {'scheme': 'eng', 'letters': 1},
      'XYZ',
    ),
    'a second name of a book': (
      (j) => (j['books']! as Map)['H10'] = {'scheme': 'eng', 'letters': 1},
      'H10',
    ),
    'an unknown scheme': ((j) => genesis(j)['scheme'] = 'rus', 'rus'),
    'no scheme': ((j) => genesis(j).remove('scheme'), 'GEN'),
    'an unknown field of a book': (
      (j) => genesis(j)['chapter'] = {'1': 'eng'},
      'GEN: unknown fields: chapter',
    ),
    'a chapter that is not a number': (
      (j) => genesis(j)['chapters'] = {'01': 'eng'},
      '01',
    ),
    'an unknown scheme of a chapter': (
      (j) => genesis(j)['chapters'] = {'2': 'rus'},
      'GEN 2',
    ),
    'no letters': ((j) => genesis(j)['letters'] = 0, 'letters 0'),
    'a scheme for a book out of the catalog': (
      (j) => (j['books']! as Map)['H999'] = {'scheme': 'rso', 'letters': 1},
      'H999',
    ),
    'a scheme for a book without numbering tables': (
      (j) => (j['books']! as Map)['H341'] = {'scheme': 'rso', 'letters': 1},
      'H341',
    ),
  };
  for (final MapEntry(key: name, value: (change, reason)) in refusals.entries) {
    test('refuses $name', () {
      final json = authorJson();
      change(json);
      final file = writeAuthor(root, json);

      expect(
        () => readAuthorSource(file),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(startsWith('$authorId.json: '), contains(reason)),
          ),
        ),
      );
    });
  }

  test('refuses a book written twice', () {
    final file = writeAuthor(root, authorJson());
    file.writeAsStringSync(
      file.readAsStringSync().replaceFirst(
        '"H341":',
        '"GEN" : {"scheme":"eng","letters":62},"H341":',
      ),
    );

    expect(
      () => readAuthorSource(file),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          '$authorId.json: books: GEN is there twice',
        ),
      ),
    );
  });

  test('scan keeps a broken file apart from the good ones', () {
    writeAuthor(root, authorJson());
    writeAuthor(root, authorJson(), name: 'copy');
    File('${root.path}/$authorsDir/README.md').writeAsStringSync('text');

    final (:authors, :broken) = scanAuthors(root);

    expect([for (final author in authors) author.id], [authorId]);
    expect(broken.keys, ['copy']);
    expect(broken['copy'], contains('is not the file name'));
  });

  test('scan without the folder is empty', () {
    final (:authors, :broken) = scanAuthors(root);

    expect(authors, isEmpty);
    expect(broken, isEmpty);
  });

  test('digest follows the settings and the archive', () {
    final first = readAuthorSource(writeAuthor(root, authorJson()));
    final second = readAuthorSource(
      writeAuthor(root, authorJson()..['name'] = 'Другое'),
    );

    expect(authorDigest(first, 'aa'), authorDigest(first, 'aa'));
    expect(authorDigest(first, 'aa'), isNot(authorDigest(first, 'bb')));
    expect(authorDigest(first, 'aa'), isNot(authorDigest(second, 'aa')));
  });

  // The card shows the description as written here, line by line: the terms
  // the author asked for, the warning about verse numbers, the address.
  test('the catalog carries what the author and the reader were promised', () {
    final (:authors, :broken) = scanAuthors(Directory('../..'));

    expect(broken, isEmpty);
    final source = authors.singleWhere((a) => a.id == 'vinokurov-lxx');
    expect(source.books, hasLength(55));
    expect(source.license, 'CC-BY-NC-4.0');
    expect(
      source.copyright,
      '(c) Алексей Вячеславович Винокуров, www.bible.in.ua. CC BY-NC 4.0',
    );
    expect(source.description.split('\n'), [
      startsWith('Перевод по изданию Ральфса.'),
      equals(
        'Автор запрещает обучать модели ИИ на этом переводе: '
        'https://www.bible.in.ua/underl/SUPP/use.htm',
      ),
      allOf(
        startsWith('В некоторых главах порядок или счёт стихов другой'),
        endsWith('могут там попасть в другой стих.'),
      ),
      'Источник: https://www.bible.in.ua/underl/',
    ]);
  });

  test('the interlinear texts carry the terms and the schemes', () {
    final (:authors, broken: _) = scanAuthors(Directory('../..'));
    AuthorSource of(String id) => authors.singleWhere((a) => a.id == id);
    final greek = of('vinokurov-grc');
    final hebrew = of('vinokurov-hbo');
    final plain = of('vinokurov-lxx');

    for (final source in [greek, hebrew]) {
      expect(source.interlinear, isTrue);
      expect(source.license, plain.license);
      expect(source.copyright, plain.copyright);
      // The ban is a paragraph of its own.
      expect(
        source.description.split('\n'),
        contains(
          'Автор запрещает обучать модели ИИ на этом переводе и оценивать '
          'их по нему: https://www.bible.in.ua/underl/SUPP/use.htm',
        ),
      );
      expect(
        source.description,
        endsWith('Источник: https://www.bible.in.ua/underl/'),
      );
    }
    // The Ethiopic text of Enoch may be copied only with this notice.
    expect(
      greek.description.split('\n'),
      contains(
        '1995 Library of Ethiopian Texts, created and maintained by Michal '
        'Jerabek, Prague. Permission to use, copy, and distribute this text, '
        'for any NONCOMMERCIAL purpose is hereby granted without fee, '
        'provided that the copyright notice and this permission notice appear '
        'in all copies of this text. This text cannot be sold under any '
        'circumstances.',
      ),
    );
    expect((greek.script, greek.direction), ('Grek', WritingDirection.ltr));
    expect(greek.extraScripts, ['Ethi']);
    expect(greek.strongBooks, AuthorStrongBooks.all);
    // Источники номеров Стронга, как их называет автор.
    expect(
      greek.description,
      allOf(contains('STEPBible.org'), contains('OpenScriptorium')),
    );
    expect(greek.description, contains('CATSS'));
    expect(greek.books, hasLength(83));
    expect((hebrew.script, hebrew.direction), ('Hebr', WritingDirection.rtl));
    expect(hebrew.strongPrefix, 'H');
    expect(hebrew.strongBooks, AuthorStrongBooks.all);
    expect(hebrew.books, hasLength(39));
    // Общие книги считаются, как в литературном переводе того же автора.
    for (final AuthorBook(:number, :scheme, :chapterSchemes)
        in greek.books.values) {
      if (plain.books[number] case final same?) {
        expect(scheme, same.scheme, reason: BookCatalog.codeOf(number));
        expect(chapterSchemes, same.chapterSchemes);
      }
    }
  });
}
