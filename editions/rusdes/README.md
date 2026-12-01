# Desnitsky translation (Десн)

A modern Russian translation by Andrei Desnitsky from the Hebrew and the Greek:
the New Testament and 23 books of the Old Testament — Judges, 1–4 Kingdoms (1–2
Samuel, 1–2 Kings), Ezra, Nehemiah, Esther (from the Hebrew), Job, Isaiah,
Ezekiel, and the twelve Minor Prophets. The module id is `rusdes`, the
abbreviation is `Десн`.

## Source and licence

The text is taken from the translator's website, `perevod.desnitsky.net`, as it
stood on 30 November 2026 (last revised there on 21 November 2026). The module
also has what the website gives besides the text: the introductions to the
books, the translator's notes, the translator's preface, the prefaces of the
three printed volumes («Вожди и цари Израиля», «Пророки Израиля», «Послания
апостолов»), and the glossary of key terms of the New Testament.

The terms are the translator's own, from the website: the translations may be
freely read and used in any amount in non-commercial publications with the
author named; distributing them for money ("for example, as part of a software
product") needs his written consent; changing (that is, editing) them is
forbidden. The catalog and the app are non-commercial. The licence is recorded
as `redistributable`, because the terms are not a named licence; `copyright`
gives them in full.

## No changes to the text

Since the translator does not allow editing, the edition changes no word,
letter, or punctuation mark of the website, and `spelling.tsv` is empty.
`CHANGES.md` has one row: a space the typesetting of the website missed in
Isaiah 8:3 («сына.Господь»). That is the typesetting of the website, not the
text of the translation, and the edition changes the typesetting anyway, as
with the poetic lines below. The spelling (with ё in some words and not in
others), the dashes (` – `), the quotation marks, and the typos are those of
the website. The edition marks the typos it found with footnotes of its
compiler (see "Typos of the source").

What the edition adds is markup, which does not change the text: paragraphs,
poetic lines, and headings as the website marks them; poetic lines in the Old
Testament, which the website does not mark (see below); the notes where the
website puts them; links on the places of Scripture (see "Cross-references");
and the compiler's footnotes on the typos. In 2 Kings 1:17 and 8:16 the website
shows a note as raw USFM inside the verse; the edition makes it a footnote.

## What is in the text

- Each book begins with its introduction from the website. Footnotes are the
  translator's notes; words of the translation quoted in a note are marked as a
  quotation (`\fq`). Footnotes with the caller `*` are the compiler's notes on
  typos (see "Typos of the source").
- The New Testament marks poetic lines as the website does. In the Old
  Testament the website sets poetry as ordinary paragraphs, one line each, like
  prose. The edition marks these lines as poetry (`\q1`) where three or more
  short paragraphs in a row break verses in the middle, as only poetry does; a
  checked list corrects the edges: titles of oracles («Возвещено о Тире:»), the
  narrator's words before a speech («Так отвечал Иов:»), and the story after a
  song stay paragraphs. The website has no indents in the Old Testament, so all
  these lines are of one level. The line breaks are the translator's.
- The printed volumes set the name of God, ГОСПОДЬ, in small capitals, as their
  prefaces explain. The website has lost the small capitals, and the module,
  like the website, has «Господь» in ordinary letters.
- The translation follows the critical text of the New Testament: Mark 9:44, 46
  and Romans 16:24 are not in it, and the end of the Lord's Prayer, «Ибо
  царство, и сила, и слава…», is in the note to Matthew 6:13 as the reading of
  some ancient manuscripts.
- Verses stand where the translator put them:
  - Job 24:9 follows 24:3 and shows the number «(9)», as on the website; a note
    explains why.
  - Job 13:28 follows 14:2 and shows the number «13:28», as the translator
    explains in a note. The format keeps verses out of their order only inside
    a chapter, so the verse is the piece 14:2a shown as «13:28»
    (`\v 2a \vp 13:28\vp*`), and a reference to Job 13:28 finds no verse.
  - Nehemiah 9:38 shows «38 (10:1)», with the number of the Masoretic text, as
    on the website.
- Esther is the translation from the Hebrew. The website titles it «Книга
  Есфири (Евр)»; the module titles it «Книга Есфири».
- Hosea is numbered as on the website, and the numbering is mixed: chapters 1–2
  follow the Hebrew numbering (1:1–9, 2:1–25), chapters 11–12 the Russian one
  (11:1–12, 12:1–14), and the other chapters are numbered the same in both.
  `edition.json` sets the schemes by hand (`schemes`): the Russian Synodal
  scheme (`rsc`) for the book, the original one (`org`) for chapters 1 and 2.
  So the app matches every verse of Hosea with other translations: Hosea 2:1
  here is 1:10 in the English numbering.
- The front pages (`usfm/00-FRT.usfm`) are the translator's preface from the
  home page of the website, without the paragraph that asks for donations and
  gives bank details (the website draws the bullets of its list, and the module
  has them in the text, «• », as the preface to «Послания апостолов» has them
  on the website); the prefaces of the three printed volumes, the last one with
  the list of abbreviations of the books and the table of 2 Peter 1:3–11 given
  column by column; and the glossary of key terms, each term in bold.

## Cross-references

The website marks places of Scripture in the notes and the introductions of the
books, and the edition makes them links (`\xt …|link-href="…"\xt*`), 1215 of
them. On the front pages, the prefaces and the glossary, the website marks
none, and the edition finds 111 more: places with a book abbreviation («Мф
5:48; Мк 11:25-26»), four places where the book is named in words («в Послании
Колоссянам (3:11)», «3-ю главу книги Исход»), and the abbreviations listed in
the preface to «Послания апостолов», each a link to the first verse of its
book. The label stays as the translator wrote it; only the target is worked
out:

- A place without a book name belongs to the book named before it in the same
  note or introduction, to the book the words before it name («пророка Даниила
  (7:13)»), or else to the book it stands in. A few places where this goes
  wrong are set by hand in the script that writes the USFM.
- A place in a book of the module leads to the verse as the module numbers it.
  Places in Hosea 1–2 quoted from other books are in the Russian numbering and
  lead to the Hebrew numbering of the module: «Ос 2:23» in Romans 9:25 leads to
  Hosea 2:25.
- The app reads a place in a book the module does not have in the English
  numbering, so such places are converted from the Russian Synodal numbering:
  «Пс 21:2» leads to Psalm 22:1, and «Дан 6:16-23; 14:28-41» in a note to
  Hebrews 11:33 leads to Daniel 6:16-23 and Bel and the Dragon 1:28-41.
- Five marked places stay text: a book without a place («Гал», «2 Кор», «1
  Кор.»), «1» in «1 и 2 Кор», and Romans 16:24, which the translation does not
  have.

## Typos of the source

The text keeps the typos of the website, and a footnote of the compiler of the
module marks each one: `\f * \ft \it Примечание составителя модуля.\it*
Опечатка: правильно «господа».\f*`. The footnote stands right after the typo,
so it does not repeat what the website has, or right after the translator's
note that has it, one footnote for all the typos of that note. There are 89
such footnotes on 92 typos: 5 in the prefaces, 9 in the introductions of the
books, 47 in the text of the verses, and 31 in the translator's notes. One of
them is not a misspelt word: in the introduction to John the Samaritan woman at
the well is referred to «(гл. 2)», the link leads to chapter 2 as written, and
the footnote leads to chapter 4.

The typos were found by the macOS spelling checker run over every word of the
edition (rare words for which the dictionary or the edition itself has a close
word), by comparing names with nearby verses («Яаэль» in Judges 4:18, «Яэль» in
4:21 and 5:24). A typo that makes another real word («основной» for «основой»
in the preface to «Послания апостолов») passes these checks; only those seen
while reading are marked. The list is kept by the script that writes the USFM.

## Files

- `edition.json`: module description.
- `usfm/`: one USFM file per book; `00-FRT.usfm` holds the front pages.
- `CHANGES.md`: log of changes to the text; it has no rows.
- `spelling.tsv`: spelling table; it is empty.

The USFM is written from the website by a script and is not corrected by hand.
When the translator revises the website, the USFM is written again.

Build:
`dart run catalog_builder:build --edition editions/rusdes out/rusdes.hb`.
