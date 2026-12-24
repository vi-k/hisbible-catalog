# Russian Open Bible (РОБ)

A modern Russian translation of the 66 books, made from the Synodal
translation by the Russian Open Bible Committee. The module id is `rusrob`, the
abbreviation is `РОБ`.

## Source and licence

The text is taken from the repository `ru_rob` of Door43,
<https://git.door43.org/Door43-Catalog/ru_rob>, commit
`b3502e84b89e7cb1eda0e23deee563b472f7c81a` of 4 November 2021. The work
belongs to the Russian Open Bible Committee and the Door43 World Missions
Community.

The licence is Creative Commons Attribution-ShareAlike 4.0 International,
<https://creativecommons.org/licenses/by-sa/4.0/>. This edition is an adaptation
of the work and is available under the same licence. The authors of the
translation do not endorse it.

## What the edition changes

- **Verse numbers.** The translation counts verses as the Synodal Bible does,
  but the source keeps the number of verses of the English Bible in every
  chapter: the verses that do not fit stand in the last verse of the chapter
  (Numbers 13:33–34, Job 39:31–35, Daniel 3:31–33 and others), and the missing
  ones are covered by a range with one verse in it (Leviticus 14:56, Joshua 6:26
  and others). The edition gives the verses their Synodal numbers. In Jonah,
  1:17 becomes 2:1, and the last verse, which the source has twice, stands once;
  Acts 19:41 is the end of 19:40. No other text is dropped. In 44 places
  a sentence or a part of one stood under the number of the neighbouring verse
  (Exodus 6:30, 3 Kingdoms 15:17, Colossians 1:3 and others): the verse now
  begins where the Synodal one does. The words are the same.
- **Paragraphs.** The source has none. The paragraphs are those of the Synodal
  edition of this catalog (`editions/russyn`), except five that would break
  a sentence of this translation (1 Chronicles 4:38 and 23:27, Isaiah 28:16,
  Mark 8:10, John 18:32).
- **Typos.** Evident slips of the keyboard are corrected: a missing or extra
  letter, a Latin letter in a Russian word, `е` where the source writes `ё`
  elsewhere, words run together, a stray digit or asterisk. Names of people and places keep the spelling of the source, even
  where it varies.
- **Quotation marks and dashes.** The outer marks are `«»`, the inner ones
  `„“`, the dash is ` — ` with spaces. The source mixes `«»`, `"` and `„“` and
  often leaves a speech open. A mark is added or removed only where the end of
  the speech is clear.
- **Titles.** «1 Тимофею» is «Первое послание к Тимофею», as the titles of the
  other epistles, and «Четвертая книга Царств» gets its `ё`.

Every change of the text has a row in `CHANGES.md`: first the corrections with
their reasons, then the verses that begin in another place, then the verses
where only quotation marks and dashes changed.
`spelling.tsv` is empty.

## What stays as in the source

- The doxology of Romans stands twice, in two different renderings: in 14:24–26,
  as in the Synodal Bible, and in 16:25–27, as in the English one.
- Square brackets, mostly in 3 Kingdoms (1 Kings), mark the words that the
  Synodal Bible adds from the Septuagint.
- Fifteen quotation marks have no pair, because the end or the beginning of the
  speech is not clear: Psalm 44:2, Isaiah 30:1, 45:1, 48:16 and 49:1, Jeremiah
  4:11, 4:27, 9:7, 25:3, 25:8, 25:32 and 46:3, Micah 7:20, Habakkuk 2:2,
  Revelation 11:1.
- 1 Kingdoms (1 Samuel) 6:21 breaks off in the source: «Придите и». The edition
  puts an ellipsis there and adds no words.

## Files

- `edition.json`: module description. `schemes` sets the numbering of Romans by
  hand: the doxology in two places leaves the builder in doubt.
- `usfm/`: one USFM file per book and `00-FRT.usfm`, the article «Исправления»
  that lists the corrections for the reader of the module.
- `CHANGES.md`: log of changes to the source text.
- `spelling.tsv`: spelling table.

Build:
`dart run catalog_builder:build --edition editions/rusrob out/rusrob.hb`.
