import 'package:hisbible_format/hisbible_format.dart';

// Книги справочника: 2 Паралипоменон и Молитва Манассии.
const _chronicles = 140;
const _manasseh = 145;

// Даниил и дополнения к нему: Песнь трёх отроков, Сусанна, Вил.
const _daniel = 340;
const _danielAdditions = {323, 325, 345};

/// Где приложение откроет место [place] перевода со схемами [schemes]
/// в этом же переводе.
///
/// Приложение хранит место в канонической нумерации с якорем — местом
/// модуля и его схемой — и открывает его по схеме книги, а главы со своей
/// схемой пробует потом (`anchorIn` и `resolveIn` HisBible). Стих, который
/// стоит в тексте под тем же номером, оно открывает сразу: в книге с главами
/// своих схем и в главе, которой схему сменило чтение
/// (`BookSchemes.replaced`), на одно место канона приходятся и два стиха
/// (Исх 36:8 и 39:12 греческого счёта). У годного перевода ответ — само
/// [place].
///
/// Книг сборников приложения — Молитвы Манассии и дополнений к Даниилу
/// со схемой Синодального — функция не знает: у модуля их не бывает.
VerseRef reopenedPlace(VerseRef place, BookSchemes schemes) {
  final versification = Versification.standard;
  final manasseh = schemes.manasseh;
  // Книгу Молитвы Манассии приложение не перенумеровывает ни в какой схеме.
  final own = place.book == _manasseh
      ? VerseScheme.eng
      : schemes.ofChapter(place.book, place.chapter);
  final canonical = place.book == _manasseh
      ? place
      : versification.toCanonical(place, own, manasseh: manasseh);
  // Молитва Манассии внутри 2 Паралипоменон открывается по своему дому.
  if (place.book == _chronicles && canonical.book == _manasseh) {
    final home = switch (place.chapter) {
      36 => ManassehHome.chronicles36,
      37 => ManassehHome.chronicles37,
      _ => null,
    };
    if (home == manasseh) {
      return place;
    }
  }

  if (own != VerseScheme.eng &&
      schemes.replaced[place.book]?[place.chapter] != null) {
    return place;
  }

  VerseRef by(VerseScheme scheme) => scheme == own
      ? place
      : versification.fromCanonical(canonical, scheme, manasseh: manasseh);

  final book = canonical.book;
  // Дополнение к Даниилу у перевода без такой книги приложение ищет в самом
  // Данииле и только по схеме книги.
  if (_danielAdditions.contains(book) && !schemes.schemes.containsKey(book)) {
    if (schemes.schemes[_daniel] case final daniel?) {
      final found = by(daniel);
      if (found.book == _daniel) {
        return found;
      }
    }
  }
  final home = versification.bookOf(canonical, schemes);
  final others = {...?schemes.chapters[home]?.values}..remove(schemes.of(home));
  final last = schemes.lastVerses[home]?[place.chapter] ?? 0;
  if (others.isNotEmpty && place.book == home && place.verse <= last) {
    return place;
  }

  return versification.placeIn(schemes, home, by, canonical: canonical);
}
