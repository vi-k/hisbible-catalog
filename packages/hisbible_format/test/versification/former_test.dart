import 'package:hisbible_format/hisbible_format.dart';
import 'package:test/test.dart';

/// Отпечатки таблиц версии 0.31.0, снятые с её кода этим же обходом
/// ([_print] по `Versification.standard` метки `hisbible_format-v0.31.0`):
/// места в канон и обратно по схеме, длины её глав и пары вторых книг.
///
/// Версия вышла, и числа не меняются никогда: не сошлось — в
/// `Versification.former` попала строка новее неё, и старая закладка
/// откроется не там, где её видел читатель.
const _prints = <String, int>{
  'org from': 2590681416,
  'lxx from': 2606291284,
  'org to': 1251228804,
  'lxx to': 3107142018,
  'rso to': 11180943,
  'rso from': 3470733653,
  'rsc to': 695228060,
  'rsc from': 1159499561,
  'vul to': 1751114652,
  'vul from': 1686636330,
  'eng lengths': 2637510719,
  'org lengths': 3400240224,
  'rso lengths': 1113997737,
  'rsc lengths': 56922614,
  'lxx lengths': 2008251562,
  'vul lengths': 186766954,
  'pairs': 2037620559,
};

const _schemes = [
  VerseScheme.eng,
  VerseScheme.org,
  VerseScheme.rso,
  VerseScheme.rsc,
  VerseScheme.lxx,
  VerseScheme.vul,
];

Map<String, int> _print(Versification tables) {
  final found = <String, int>{};
  // FNV-1a по числам: пишутся только места, которые схема сдвигает, и новая
  // книга в каталоге отпечатка не меняет.
  void add(String name, Iterable<int> values) {
    var hash = found[name] ?? 0x811c9dc5;
    for (final value in values) {
      hash = ((hash ^ value) * 0x01000193) & 0xffffffff;
    }
    found[name] = hash;
  }

  for (final BookInfo(number: book) in BookCatalog.all) {
    final psalms = BookCatalog.codeOf(book) == 'PSA';
    for (var chapter = 1; chapter <= (psalms ? 151 : 68); chapter++) {
      for (var verse = 0; verse <= (psalms ? 180 : 92); verse++) {
        final ref = VerseRef(book, chapter, verse);
        final here = [book, chapter, verse];
        for (final scheme in _schemes) {
          final to = tables.toCanonical(ref, scheme);
          if (to != ref) {
            add('${scheme.name} to', [...here, to.book, to.chapter, to.verse]);
          }
          final own = tables.fromCanonical(ref, scheme);
          if (own != ref) {
            add('${scheme.name} from', [
              ...here,
              own.book,
              own.chapter,
              own.verse,
            ]);
          }
        }
        if (tables.mainPlaceOf(ref) case final main?) {
          add('pairs', [...here, main.book, main.chapter, main.verse]);
        }
      }
    }
    for (final scheme in _schemes) {
      tables.lastVerses(scheme, book).forEach((chapter, last) {
        add('${scheme.name} lengths', [book, chapter, last]);
      });
    }
  }

  return found;
}

void main() {
  test('the former tables are those of version 0.31', () {
    expect(_print(Versification.former), _prints);
  });
}
