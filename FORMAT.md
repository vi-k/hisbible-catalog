# HisBible module format

A HisBible module is one SQLite database file with the extension `.hb`. One
file holds one module: a Bible translation, commentaries, or cross references.
This document describes version 2 of the file format, the verse markup, links
in commentaries, and the catalog index. The Dart package
`packages/hisbible_format` reads and writes these files (`ModuleWriter`,
`BibleModule`, `checkModuleFile`).

File names follow the module type: `<abbreviation>.hb` for a Bible,
`<abbreviation>.commentaries.hb` and `<abbreviation>.crossreferences.hb` for
the other types.

## File format

### Signature and version

- `PRAGMA application_id = 1214857833` (`0x48694269`, the bytes `HiBi`). A file
  is a HisBible module when its `application_id` is 1214857833 and its
  `user_version` is at least 1; any other SQLite database is not a module.
- `PRAGMA user_version` is the format version: `2`, or `3` for a module with
  interlinear glosses (`<g>`, see "Markup"). A reader that knows version `N`
  opens files of versions `1..N` and rejects newer ones.
- Adding an optional `meta` key, a table, or a column does not change the
  version: readers skip what they do not know. The version grows only with an
  incompatible change.
- A module contains only tables and their indexes: no views, triggers or
  virtual tables. A reader refuses a file with any other schema object.

### Schema of versions 2 and 3

```sql
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
CREATE TABLE books (
  position INTEGER PRIMARY KEY,  -- order of books in the module, from 1
  code TEXT NOT NULL UNIQUE,     -- USFM code or H<number>
  short_name TEXT NOT NULL,      -- "Gen", "Быт"
  long_name TEXT NOT NULL,       -- "Genesis", "Бытие"
  title TEXT,                    -- full title (\toc1)
  scheme TEXT NOT NULL,          -- eng | org | rso | rsc | lxx | vul
  color INTEGER                  -- deprecated: writers leave NULL, readers ignore it
);
CREATE TABLE verses (            -- one row per piece of a chapter
  book TEXT NOT NULL, chapter INTEGER NOT NULL,
  position INTEGER NOT NULL,     -- place of the piece in the chapter, from 0
  verse INTEGER NOT NULL, part TEXT NOT NULL,  -- start; part: '' or a letter
  verse_end INTEGER, part_end TEXT NOT NULL,   -- end; NULL: one verse
  text TEXT NOT NULL,            -- markup, see "Markup"
  PRIMARY KEY (book, chapter, position),
  UNIQUE (book, chapter, verse, part)
) WITHOUT ROWID;
CREATE TABLE headings (
  book TEXT NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  part TEXT NOT NULL,            -- the piece (verse, part) it stands above
  position INTEGER NOT NULL,     -- order above one piece, from 0
  kind TEXT NOT NULL,            -- major | section | title | parallel | acrostic | chapter | description
  level INTEGER NOT NULL,        -- 1..3
  text TEXT NOT NULL,            -- markup without <p/>, <l/>, <tr/> and <td/>
  PRIMARY KEY (book, chapter, verse, part, position)
) WITHOUT ROWID;
CREATE TABLE intros (            -- optional, bible; commentaries: FRT only
  book TEXT NOT NULL,            -- book code, or FRT for the preface
  position INTEGER NOT NULL,     -- order in the book, from 0
  kind TEXT NOT NULL,            -- title | paragraph | item | article | author
                                 -- | bookTitle | bookSubtitle
  text TEXT NOT NULL,            -- markup; <tr/> and <td/> only in the preface
  PRIMARY KEY (book, position)
) WITHOUT ROWID;
CREATE TABLE verse_labels (      -- optional, bible only
  book TEXT NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  part TEXT NOT NULL,            -- the piece (verse, part)
  label TEXT NOT NULL,           -- shown at the end of the piece; '' for none
  PRIMARY KEY (book, chapter, verse, part)
) WITHOUT ROWID;
CREATE TABLE verse_numbers (     -- optional, bible only
  book TEXT NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  part TEXT NOT NULL,            -- the piece (verse, part)
  number TEXT NOT NULL,          -- shown instead of the verse number
  PRIMARY KEY (book, chapter, verse, part)
) WITHOUT ROWID;
CREATE TABLE chapter_schemes (   -- optional, bible only
  book TEXT NOT NULL, chapter INTEGER NOT NULL,
  scheme TEXT NOT NULL,          -- as books.scheme; not the scheme of the book
  PRIMARY KEY (book, chapter)
) WITHOUT ROWID;
CREATE TABLE footnotes (
  id INTEGER PRIMARY KEY,        -- what <f id> refers to
  book TEXT NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  kind TEXT NOT NULL,            -- note | crossref
  caller TEXT NOT NULL,          -- footnote mark; '' for none
  text TEXT NOT NULL             -- markup
);
CREATE INDEX footnotes_place ON footnotes (book, chapter, verse);
CREATE TABLE footnote_ranges (   -- optional, bible only
  id INTEGER PRIMARY KEY,        -- footnotes.id
  chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  chapter_end INTEGER NOT NULL, verse_end INTEGER NOT NULL,
  text TEXT NOT NULL             -- footnotes.text of the same footnote
);
CREATE TABLE comments (          -- commentaries only
  id INTEGER PRIMARY KEY,
  book TEXT NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  chapter_end INTEGER, verse_end INTEGER,
  text TEXT NOT NULL             -- HTML, see "Links in commentaries"
);
CREATE INDEX comments_place ON comments (book, chapter, verse);
CREATE TABLE crossrefs (         -- cross references only
  book TEXT NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  verse_end INTEGER,
  to_book TEXT NOT NULL, to_chapter INTEGER NOT NULL, to_verse INTEGER NOT NULL,
  to_chapter_end INTEGER, to_verse_end INTEGER,
  votes INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX crossrefs_place ON crossrefs (book, chapter, verse);
```

Tables by module type:

| type | tables |
|---|---|
| `bible` | `meta`, `books`, `verses`, `headings`, `footnotes`; optionally `intros`, `verse_labels`, `verse_numbers`, `chapter_schemes`, `footnote_ranges` |
| `commentaries` | `meta`, `comments`; optionally `intros` |
| `crossreferences` | `meta`, `crossrefs` |

Notes:

- `book` columns hold book codes: the USFM code (`GEN`, `PSA`, `MAT`) or
  `H<number>` for a book that has no USFM code; the number is a book number of
  the HisBible book list (`BookCatalog` in `hisbible_format`). Judges of
  Vaticanus (71), Tobit of Sinaiticus (171), Psalms of Solomon (235), Odes
  (245), Daniel of the Seventy (341) and Enoch (810) are `H71`, `H171`, `H235`,
  `H245`, `H341` and `H810`, although USFM has the codes `JDB`, `TBS`, `PSS`
  and `ODA`: earlier readers do not know them. USFM `ENO` is not read as Enoch:
  `H810` has 20 chapters, other editions have 108 or 42. Additions to
  Esther (192) are `ESG` since `hisbible_format` 0.17.2; a reader still takes
  their former code `H192`. `ESG` is either the whole Greek Esther (WEB) or
  only the additions, chapters 10–16 (KJV, RV); no scheme maps it, and its
  places map to themselves.
- A reader skips verses of a book that is not in `books`, and books whose code
  it does not know. A Bible has at least one verse of a book from `books`.
- `scheme` is the verse numbering of the book, named as the SIL versification
  files: `eng` (English), `org` (original: a psalm title is verse 1), `rso`
  (Russian Synodal, full edition), `rsc` (Russian Synodal, canonical edition),
  `lxx` (Septuagint: Greek psalm numbering, deuterocanonical books as `org`),
  `vul` (Vulgate). A reader that does not know a scheme reads the book as
  `eng`. The SIL files `eng` and `rso` do not map the deuterocanonical books;
  for them `eng` (numbered as the KJV and Brenton number them) and `rso` map to
  `org` (the Greek text as Rahlfs numbers it) by the tables of
  `hisbible_format` (`eng_deutero_vrs.dart`, `rso_deutero_vrs.dart`). The SIL
  file `lxx` maps the Greek Daniel under `DAG` only; `lxx_daniel_vrs.dart` maps
  chapters 3 and 4 of `DAN`. The books `H71`, `H171`, `H235`, `H245`, `H341`
  and `H810` are `eng` in a file and map to themselves; the Odes may be read
  as `lxx`, as told below. `second_books_vrs.dart` holds the places of Judges,
  Tobit, Daniel and the sources of the Odes that match them.
- `chapter_schemes` gives the scheme of a chapter that numbers its verses
  unlike its book, and exists only when some chapter has one. Where a
  translation numbers Hosea 1–2 as the Hebrew text (`org`: 1:9, 2:25) and the
  rest as the Synodal (`rsc`: 11:12, 12:14), the book is `rsc` and the table
  has the rows `('HOS', 1, 'org')` and `('HOS', 2, 'org')`. A place in such a
  chapter maps to other schemes by the scheme of the chapter. For a place that
  comes from another scheme the schemes of the chapters are tried first, in the
  order of the chapters, and the place goes where the first of them puts it
  into a chapter of that scheme; when none does, it goes by the scheme of the
  book. Chapter schemes are set by hand; a reader adds its own only in the cases
  of the next item. A reader skips a row with a scheme it does not know, of
  a book not in `books`, of a chapter without verses, or with the scheme of its
  book. A reader of an earlier version ignores the table and reads the whole
  book by its scheme.
- Since `hisbible_format` 0.30.0 a reader gives some chapters a scheme by the
  last verses of chapters, and the Odes by the first verse with text
  (`readingChapterSchemes`), unless `chapter_schemes` names one. The file does
  not change.
  - Daniel 5 and 6 with 30 and 29 verses in a book that is `rso` or `eng` are
    `org`: Daniel 5:31 is 6:1 there. Without chapter 5 in the file, chapter 6
    is enough, and both get `org`.
  - 2 Esdras 8 in a book that is `rso`, but whose chapters 10 and 14 are not of
    60 and 48 verses, is `org`: only the Synodal divides 8:21–31 its own way.
  - A Bible whose Exodus 37, 38 and 39 end at verses 21, 27 and 23 is a
    Septuagint. Exodus 36–40, Numbers 1 and 26, 1 Kings 7, 11, 20 and 21 and
    some other chapters stand there in the Greek order; they get `greek` or
    `greekalt`, two schemes of `hisbible_format` whose tables
    (`greek_order_vrs.dart`) map a chapter straight to `eng`. Two more,
    `engalt` and `engalt2`, are for editions that have as many verses in a
    chapter as others but divide its text their own way, such as Tobit 11 in
    the Croatian Bible. These four names never stand in a file: a writer
    refuses them, and a reader takes them there for a scheme it does not
    know. Numbers 25 with 18 verses gets `greek` next to such a chapter 26: the
    Hebrew 25:19 is the beginning of 26:1.
  - A Bible whose Exodus 5 and 6 end at verses 24 and 29 counts as the Dutch
    Statenvertaling. If its Tobit 5 ends at verse 29, its deuterocanonical
    chapters get `dutch`, a fifth scheme that never stands in a file
    (`dutch_vrs.dart`), or a scheme that counts the chapter the same way.
  - Some chapters of the Crampon (Sirach 35 and 36 of 26 and 28 verses in a
    book that is `eng`) and of the Dutch Bible of 1939 (Sirach 16 and 22 of 31
    and 27 verses in a book that is `org`) get `greek`, `greekalt` or `engalt`.
  - Odes 5–9, 11 and 13 (`H245`) have the verse numbers of their sources: Ode 5
    is Isaiah 26:9–20, so its verses are 9–20. When the first verse with text
    of any of these odes stands before the start of its song, the book counts
    from one, and they are `lxx`, except a song whose first verse stands past
    its last verse counted from one and not before its first verse in the
    source. A verse of spaces (`~` in USFM) or of a footnote alone has no text.
- The canonical place of the Letter of Jeremiah is Baruch 6. A place of Baruch 6
  that lands in a chapter of `LJE` with a scheme of its own is looked for by the
  schemes of `LJE`; in a Bible with `LJE` and without `BAR` it is looked for in
  `LJE` at once, and a verse that the scheme leaves in Baruch 6 (`eng`) is the
  same verse of `LJE` 1.
- In a Bible whose 2 Chronicles follows `rsc` or `rso`, or, in a Bible without
  a book `MAN`, whose 2 Chronicles 36 has more than 23 verses, 2 Chronicles
  36:24–35 is the Prayer of Manasseh; in `rso`, so is 2 Chronicles 37. A reader
  finds where a Bible keeps the prayer from its books and chapters: with a book
  `MAN`, the prayer is that book; otherwise, with more than 23 verses in 2
  Chronicles 36, it follows verse 23 there; otherwise, with a chapter 37 of 2
  Chronicles, it is that chapter; otherwise the Bible has no prayer.
  Commentaries and cross references find it the same way from the places of
  their records. Places of the prayer map to and from `MAN` by the
  `2CH 37 = MAN` lines of the SIL file `rso` (2 Chronicles 36:24 is 37:1),
  whatever the scheme of 2 Chronicles.
- In `verses`, `chapter` is at most 200 and `verse` at most 1000. A file with a
  larger number in a row of a book from `books` is not a valid module.
- A row of `verses` is a piece of a chapter: text that starts at `verse` with
  the letter `part` and ends at `verse_end` with the letter `part_end`. An
  empty `part` is the whole verse; otherwise it is the letter of a part of
  the verse as the source marks it (`a`, `б`): one letter of `[a-zа-я]`.
  `verse_end` NULL is a piece within one verse, and then `part_end` is empty;
  with `verse_end` the piece is merged verses, and `part_end` is the part of
  the last verse (empty: the whole verse). `verse_end` is at most `verse` +
  200, and greater than `verse`: a piece within one verse has no `verse_end`.
  A file with a `verse_end` more than 200 above its `verse` is not a valid
  module.
- `position` is the place of the piece in the chapter, from 0, and the reader
  shows the pieces in that order: a translator may set verses out of the
  numbers or divide a verse into pieces in different places. Zechariah 4 in
  some editions reads 1–5, 6a, 10b–14, 6b–10a: four rows with `position` 0 to
  3, and `(verse, part)` of `(1, '')`, `(6, 'a')`, `(10, 'b')` and `(6, 'b')`;
  the last two have `verse_end` 14 and 10 and `part_end` '' and `a`. Pieces
  of one verse are never joined by a reader, even if they stand apart.
- Pieces do not overlap. Sort the pieces of a chapter by `(verse, part)`,
  the empty part before any letter, and compare pairs as pairs: the end of a
  piece, `(verse_end, part_end)` or, with no `verse_end`, `(verse, part)`,
  is strictly less than the `(verse, part)` of the next piece. So `1–6`
  before `6b`, and `6b–10a` before `10b`, are valid; `1–7` before `6`, and
  `1–6b` before `6b`, are not. A whole verse may be followed by its lettered
  pieces, as additions to a book (`29` then `29a` in the Greek Esther, or
  Esther `1` then `1a`). A file whose pieces overlap, with a part that is not
  one letter, with `part_end` without `verse_end`, or with a `verse_end` not
  greater than `verse` is not a valid module (`BadPiece` of
  `checkModuleFile`). A `verse_end` that is not an integer is read as NULL.
- Heading kinds: `major` is a heading above several sections, `section` a
  section heading, `title` a title that is part of the text, such as a psalm
  title, `parallel` a line of parallel places under a heading, such as
  `(Mk 1:1–8; Lk 3:1–9)`, with the places as `<x>` links (USFM `\r`, `\sr` at
  level 2 and `\mr` at level 1), `acrostic` the letter or name of a stanza of an
  acrostic, such as `Aleph` above Psalm 119:1 (USFM `\qa`); it is part of the
  text, and a reader shows it even where it hides other headings. `chapter` the
  label of a chapter as a printed edition numbers it from this place on, such as
  `A` for an addition to Esther (USFM `\cp`); the first `chapter` heading above
  the first piece of a chapter labels the chapter itself, and a reader shows it
  in place of the chapter number; any other `chapter` heading, a further one
  above the first piece included, a reader shows as a line of its own in its
  place. A reader shows chapter labels even where it hides other headings. The
  place keeps its own numbers: references, search and lists of verses use them.
  `description` a description of a chapter or a psalm by the edition, such as
  `Context: … (2 Sam 15:1-30)` (USFM `\cd`), with places in parentheses as `<x>`
  links; a reader hides it with other headings.
  A heading stands above the piece that starts at its `verse` and `part`;
  headings above one piece go in `position` order. A reader skips a heading of a
  kind it does not know.
- `intros` holds book introductions and exists only when some book has one. A
  part is a `title`, a `paragraph` or an `item`; the parts of a book go in
  `position` order and stand before the first chapter of the book. An `item`
  is a line of a list, such as a list of abbreviations: a paragraph without a
  first-line indent. In USFM it is `\ili`, `\ili1`, `\ili2` and so on. A
  reader skips a part of a kind it does not know, and a reader of an earlier
  version ignores the table. Footnotes of an introduction are in `footnotes`
  with `chapter` 0 and `verse` 0; the `<f id>` in the text of a part refers to
  them like any other.
- The lines of a book title, as the edition prints it above the first chapter,
  are parts of kind `bookTitle` and `bookSubtitle` at the start of the
  introduction. `bookTitle` is the main line (`\mt` or `\mt1` in USFM),
  `bookSubtitle` a smaller one (`\mt2`, `\mt3` and so on): «Первая книга
  Моисея» above «Бытие». They go in `position` order, so a smaller line may
  stand above or below the main one, and like other parts they may carry
  footnotes. A reader that knows them shows them in place of `books.title`;
  `books.title` stays the one-line title for lists and for readers of an
  earlier version, which skip these parts. The preface has no parts `bookTitle`
  and `bookSubtitle`: the `\mt` lines of the `FRT` file and of a book without
  verses (below) give headings of kind `title`.
- Rows of `intros` with `book` `FRT` are the preface of the module: the front
  matter of the edition, which stands before all books — a title page, a
  foreword. `FRT` is the USFM code of front matter; there is no such row in
  `books`. The preface has the same kinds of parts in `position` order. A reader
  shows it apart from the text, not before a book; a reader that does not know
  it never asks for the book `FRT`. A part of the preface, like the text of a
  verse, may carry links to places `<x>` and the rows and cells of a table,
  `<tr/>` and `<td/>`; a table ends with its part, and a reader that does not
  draw tables in the preface treats the tags as "Markup" says. A book
  introduction has no tables.
- A commentary may have a preface too: its `intros` holds only rows with `book`
  `FRT`, without footnotes and tables. Links to places in it are in the
  numbering of the commentary, `meta.numbering`. A reader of an earlier version
  ignores the table.
- Footnotes of the preface are rows of `footnotes` with `book` `FRT`,
  `chapter` 0 and `verse` 0; the `<f id>` in the preface refers to them. Their
  `id` differs from the ids of footnotes of books. A reader that does not know
  them never asks for the book `FRT` and shows the preface without its
  footnotes.
- `footnote_ranges` holds the verses a footnote is about when there is more
  than one: from `chapter`:`verse` to `chapter_end`:`verse_end`, in the
  numbering of the module; the book is that of the footnote. The table is made
  for the first such passage; replacing the footnotes may leave it empty. A
  reader of an earlier version ignores it. A table whose primary key is not the
  integer `id` is ignored too. The mark of the footnote stays where `<f id>`
  stands. `text` repeats the text of the footnote: a program that does not know
  the table may replace `footnotes` and leave old rows here, while the new
  footnotes keep the ids and the places. A reader skips a row, and shows a
  plain footnote, when `text` differs from `footnotes.text`, when the end is
  not after the start, or when the piece of text with the mark has no verse of
  the passage. In USFM the passage is the range in `\fr` or `\xo` (`3:3-4`,
  `3:3–4:2`); a range that lies inside one piece of text (`3:3-4` in the merged
  verses 3–4, `3:3b-4` in the piece 3b–4) is not written.
- The preface may be split into articles, each under its own name. A part of
  kind `article` is the name of an article: the article is the parts after it
  up to the next `article` part. Parts before the first name form an article
  without a name. A reader that does not know the kind skips the names and
  shows the preface as one text. A book introduction has no `article` parts. In
  USFM an article starts with `\periph <name>` in the `FRT` file; attributes
  after `|` other than `x-author` (below) are dropped, and `\periph` in a book
  of the Bible is read as a title. Books of USFM without verses give articles
  too, after those of `FRT` and in this order: `INT`, `BAK`, `OTH`, `CNC`,
  `GLO`, `TDX`, `NDX`, `XXA` to `XXG`. The text of such a book (a glossary, an
  introduction, an appendix of the edition) is an article named by the `\h`
  line of the book, or else by `\toc2`, `\toc1`, the first `\mt` or `\mt1` line
  before the first chapter or the code of the book; a book whose text starts
  with `\periph` takes the name from it. As in `FRT`, the `\mt` lines of such a
  book stay in its text as parts of kind `title`; only a first part that
  repeats the name of the article, letter case aside, is dropped. `\periph`
  inside such a book starts a new article as in `FRT`; an article with nothing
  after its name (and author) is dropped, here and in `FRT`, and a book left
  without text is skipped. Verses of the book are dropped. The `FRT` file is
  read the same way, except that it takes no name from `\h` or the other lines:
  its parts before the first `\periph` form the article without a name.
- A part of kind `author` right after the name of an article names its author,
  for an article that is not by the author of the module. It is not a part of
  the text of the article: a reader may show it beside the name. In USFM it is
  the attribute `x-author` of `\periph`:
  `\periph Foreword|id="foreword" x-author="John Smith"`. A reader that does
  not know the kind skips it. A book introduction has no `author` parts.
- `verse_labels` holds pieces that a printed edition marks otherwise than
  with a number, and exists only when some piece has a label. A piece with a
  row here shows no number in the text; a label that is not empty stands at
  the end of the piece, before the punctuation that ends it, in italics and
  square brackets. The Synodal edition marks the verses of the Prayer of
  Manasseh this way: 2 Chronicles 36:24 ends with *[а]* (`праведного [а],`),
  36:35 has no number and no label. The verse keeps its number as its place:
  references, search and the verse list use it. `verse` and `part` are the
  `verse` and `part` of a row of `verses`. A reader of an earlier version
  ignores the table and shows the numbers.
- `verse_numbers` holds verse numbers as a printed edition prints them, where
  they are not the plain number or range, and exists only when some piece has
  one. The text shows `number` in place of the number of the piece. A verse
  split between two ranges is the case: where an edition prints Matthew
  1:1–6а and 6б–11, the file has the pieces `1–6а` and `6б–11`: rows
  `(1, '')` with `verse_end` 6 and `part_end` `а`, and `(6, 'б')` with
  `verse_end` 11. The numbers are then the plain labels of the pieces and
  the table needs no row; it holds a number only where the print differs
  from them.
  The piece keeps its numbers as its place: references, search and the verse
  list use them. `verse` and `part` are the `verse` and `part` of a row of
  `verses`. A piece in `verse_labels` shows no number, and its row here is
  not used. A reader of an earlier version ignores the table and shows the
  numbers.
- A comment covers the place from `chapter`:`verse` to `chapter_end`:
  `verse_end`; without `chapter_end` it ends in the same chapter, without
  `verse_end` it is one verse. A reader finds comments by the chapter where
  they start. A cross reference goes from `verse` (to `verse_end`) of `book` to
  the place `to_*`, with the same rule for the end; a larger `votes` means a
  more fitting reference. `chapter` 0 is an article on the whole book, `verse`
  0 an article on the whole chapter; a range may start there. A commentary or
  cross reference module has at least one record with a book code the reader
  knows.
- A footnote kind is `note` or `crossref`. `caller` is the footnote mark as the
  source gives it; an empty string means no mark. A footnote whose `<f id>` is
  in the text of a heading is stored with the `chapter` and `verse` of the
  verse below that heading.

### Version 1

A file of version 1 has the same tables except these, which have no `part`,
`part_end` and `position` in `verses` and no `part` in `headings`,
`verse_labels` and `verse_numbers`:

```sql
CREATE TABLE verses (
  book TEXT NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
  verse_end INTEGER,             -- last of merged verses; NULL: one verse
  text TEXT NOT NULL,
  PRIMARY KEY (book, chapter, verse)
) WITHOUT ROWID;
-- headings: PRIMARY KEY (book, chapter, verse, position)
-- verse_labels, verse_numbers: PRIMARY KEY (book, chapter, verse)
```

A reader reads a version 1 file as pieces without parts: a row is a piece,
its place in the chapter is its `verse`, and the pieces go in the order of the
numbers. `verse_end` there is greater than `verse`, at most `verse` + 200, and
less than the `verse` of the next row of the same chapter; a reader reads any
other `verse_end` as NULL, and such a file is still a valid module. A version
1 file is not rewritten: a version 2 reader opens it, and a version 1 reader
rejects a file of version 2 as newer. Matthew 1:1–6а and 6б–11 in version 1
is the rows 1–5 and 6–11 with `verse_numbers` `1–6а` and `6б–11`, the text of
6а in the first.

### `meta` keys

The first five keys are required.

| key | value |
|---|---|
| `type` | `bible`, `commentaries`, `crossreferences` |
| `abbreviation` | the abbreviation the module is installed under |
| `name` | name in the module's language |
| `language` | the shortest BCP 47 tag: `ru`, `en`, `grc`; `und` if unknown |
| `direction` | `ltr` or `rtl` |
| `citation` | how a quotation names the translation after the place, in the module's language: `пер. С. С. Аверинцева` in «(Мф 1:1, пер. С. С. Аверинцева)»; without it, `name` |
| `script` | ISO 15924 code: `Cyrl`, `Hebr`; may be absent |
| `extra_scripts` | ISO 15924 codes of the other scripts of the text, space separated: `Ethi` for a Greek module whose Enoch is partly Ethiopic; a reader needs fonts for them too; may be absent |
| `license` | `PD`; any Creative Commons license as its SPDX-style id `CC-<terms>-<version>`, such as `CC-BY-4.0`, `CC-BY-SA-4.0`, `CC-BY-ND-4.0`, `CC-BY-NC-4.0`, `CC-BY-NC-SA-4.0` or `CC-BY-NC-ND-4.0`; `redistributable` (the source allows redistribution without naming a license), `unknown` (a user's own file, or a catalog module with parts whose rights are not settled; its `copyright` and `description` say so); `unknown` if absent. CC0 and the Public Domain Mark are written `PD`. A jurisdiction port of a Creative Commons license is written without the jurisdiction: `by-nc/2.5/in` is `CC-BY-NC-2.5` |
| `copyright` | rights holder and copyright notice as given by the source |
| `description` | description of the module as given by its source |
| `source` | where the module comes from: `ebible:<translationId>` for a translation from eBible.org, `crosswire:<module>` for a module of CrossWire (`crosswire:Clarke`), `edition:<id>` for an edition kept in the catalog repository (`edition:russyn`), `commentary:<id>` for a commentary built from an archive in the releases of that repository (`commentary:lopukhin`), `author:<id>` for a translation its author publishes on a site of their own (`author:vinokurov-lxx`); other sources may use their own value |
| `source_url` | page of the source |
| `version` | module version, see "Versions": `YYYY-MM-DD`, for catalog modules the eBible.org `UpdateDate`, for a CrossWire module its `SwordVersionDate`, for an edition or an author's translation the date of the catalog run, or for a commentary built from an archive the date of the archive, optionally followed by a revision `.N` |
| `created` | date the file was written, `YYYY-MM-DD` |
| `catalog`, `catalog_id` | the catalog and the module id in it; absent in a user's own files |
| `chapter_word`, `chapter_word_psalms` | the module's words for "Chapter" and "Psalm" |
| `numbering` | commentaries and cross references: verse numbering of their references, `eng` or `rso` |
| `paragraphs` | `1` if verses contain `<p/>` |
| `generator` | what wrote the file: `catalog_builder 0.1.0`, `hisbible 1.1.0` |

Values are text. Optional keys with no value (absent or blank) are not written,
and a reader treats a blank value as absent. A reader keeps unknown keys as
they are.

### Versions

A module version is a date `YYYY-MM-DD`, optionally followed by `.N`, a
revision: N is an integer from 1, without leading zeros. Examples:
`2025-03-04`, `2025-03-04.1`, `2025-03-04.2`. The date must exist in the
calendar. For a catalog module the date is the eBible.org `UpdateDate` of the
translation; for a module converted from CrossWire it is the `SwordVersionDate`
in the `.conf` of the CrossWire module; for an edition kept in the catalog
repository it is the date of the catalog run that built it; for a commentary
built from an archive it is the date of the archive. A revision is a
rebuild by the catalog with the same date, for example after a fix in the
builder or, for a CrossWire module, from a new archive with the same
`SwordVersionDate`: `2025-03-04` → `2025-03-04.1` → `2025-03-04.2`. A new date
starts again from the bare date. An edition or a commentary from an archive
built again with the same date, or when its previous version has a later date,
gets the next revision of the previous version, so its version never goes back.

Readers compare versions only for inequality and show only the date part. The
function `moduleVersionDate` of `hisbible_format` checks a version and returns
its date part. The same rule applies to the `version` of an index entry.

### Example

A Bible with Genesis 1:1–2 and Psalm 3, where Psalm 3 has a title above verse
1, a footnote on verse 2, and verses 4–5 merged:

```sql
PRAGMA application_id = 1214857833;
PRAGMA user_version = 2;
-- CREATE TABLE statements of the schema above
INSERT INTO meta VALUES
  ('type', 'bible'), ('abbreviation', 'TST'), ('name', 'Test Bible'),
  ('language', 'en'), ('direction', 'ltr'), ('script', 'Latn'),
  ('license', 'PD'), ('copyright', 'Public Domain'),
  ('source', 'ebible:engtst'), ('version', '2025-03-04'),
  ('created', '2026-10-25'), ('paragraphs', '1'),
  ('generator', 'catalog_builder 0.1.0');
INSERT INTO books VALUES
  (1, 'GEN', 'Gen', 'Genesis', 'The First Book of Moses', 'eng', NULL),
  (2, 'PSA', 'Ps', 'Psalms', NULL, 'eng', NULL);
INSERT INTO verses VALUES
  ('GEN', 1, 0, 1, '', NULL, '',
   'In the beginning God created the heavens and the earth.'),
  ('GEN', 1, 1, 2, '', NULL, '', '<p/>The earth was formless and empty.'),
  ('PSA', 3, 0, 1, '', NULL, '', 'Yahweh, how my adversaries have increased!'),
  ('PSA', 3, 1, 2, '', NULL, '',
   'Many there are who say of my soul<f id="1" c="a"/>, ...'),
  ('PSA', 3, 2, 4, '', 5, '',
   'I cry to Yahweh with my voice. <l i="1"/>I laid myself down and slept.');
INSERT INTO headings VALUES
  ('PSA', 3, 1, '', 0, 'title', 1,
   'A Psalm by David, when he fled from Absalom his son.');
INSERT INTO footnotes VALUES
  (1, 'PSA', 3, 2, 'note', 'a', 'Or, <em>life</em>');
```

## Markup

The text of a verse, a heading, and a footnote is a string with a small set of
tags. Everything outside tags is text as is; whitespace is significant.

| tag | meaning |
|---|---|
| `<p/>` | paragraph break |
| `<p m="1"/>` | paragraph break where the paragraph goes on with the sentence before it, after a quotation or poetry lines (USFM `\m`); it is printed without a first-line indent |
| `<p b="1"/>` | paragraph break after a blank line (USFM `\b`): a section break in prose or a stanza break in poetry; combines with `m="1"` |
| `<p i="1"/>` … `<p i="4"/>` | paragraph indented as a whole by 1..4 steps: USFM `\pi#`, `\mi` (with `m="1"`), the paragraphs of a letter `\pm`, `\pmo` and `\pmc` (the last two with `m="1"`); combines with `m="1"` and `b="1"` |
| `<p a="c"/>`, `<p a="e"/>` | paragraph aligned to the centre (USFM `\pc`) or to the end of the line — right, or left in right-to-left text (USFM `\pr`, `\pmr`, `\cls`); written with `m="1"`, combines with `b="1"` and `i` |
| `<l/>`, `<l i="1"/>` … `<l i="4"/>` | new poetry line with indent 0..4 |
| `<l a="c"/>`, `<l a="e"/>` | poetry line aligned to the centre (USFM `\qc`) or to the end of the line (USFM `\qr`); combines with `i` |
| `<tr/>` | start of a table row; consecutive rows are one table, across verses; a table ends at `<p/>`, `<l/>`, a heading or the end of the chapter |
| `<td/>`, `<td h="1"/>`, `<td a="c"/>`, `<td a="e"/>` | start of a table cell (USFM `\tc#`); `h="1"` — a column heading (`\th#`), `a` as at `<p/>` (`\tcc#`, `\tcr#`); the column is the order of `<td/>` in its row; text between `<tr/>` and the first `<td/>` is the first cell |
| `<wj>…</wj>` | words of Christ |
| `<add>…</add>` | words added by the translators |
| `<em>…</em>` | emphasis |
| `<nd>…</nd>` | divine name |
| `<qt>…</qt>` | quotation |
| `<n>…</n>` | note inside the text |
| `<h>…</h>` | heading inside the text |
| `<b>…</b>` | bold (USFM `\bd`, and `\k` — a keyword, such as a term of a glossary; `\bdit` is `<b><em>…</em></b>`) |
| `<sc>…</sc>` | small capitals (USFM `\sc`) |
| `<rq>…</rq>` | the source of a quotation (USFM `\rq`), such as `Isaiah 7:14` after a quotation from it; places in it are `<x>` links; a reader sets it in smaller type at the end of the line |
| `<qs>…</qs>` | "Selah" (USFM `\qs`); a reader sets it at the end of the line |
| `<sup>…</sup>` | superscript (USFM `\sup`), such as `th` in `1000th` |
| `<va>…</va>` | the number of a part of a verse in another numbering (USFM `\va`), such as `35·3` in the additions of the Septuagint; a reader shows it as a verse number and leaves it out of copies without verse numbers and out of search |
| `<w s="H7225 H853" m="HNcfsa">…</w>` | a word with Strong numbers (`s`, space separated) and morphology (`m`); both attributes are optional |
| `<g t="God">…</g>` | interlinear text: one or more words of the original and their common translation `t`, plain text; inside are only `<w>` and text, and a footnote reference goes after it; format version 3 |
| `<f id="12" c="a"/>` | footnote reference: `id` of a `footnotes` row, `c` the mark |
| `<x r="MAT.1.1">…</x>` | link to a place, `r` in the form of `ref:` without the prefix, in the numbering of this module |

Entities are `&amp;`, `&lt;`, `&gt;`, and `&quot;`. Style tags may nest.

Readers are tolerant: an unknown tag is dropped and its text kept; an unclosed
tag is closed at the end; an extra closing tag is skipped; `<f>` without a
numeric `id` is dropped; `<x>` without a readable `r` keeps its text; `<g>`
without `t` or without words keeps its content, and whatever may not stand
inside it follows it; an indent
outside 0..4 is clamped; an unknown `a` is the start of the line, and a reader
that does not align or indent paragraphs ignores `a` and `i` of `<p/>`; a reader
to which `<tr/>` and `<td/>` are unknown drops them and runs the text of the
cells together; a reader that knows the tags but does not draw tables shows each
cell as a paragraph or puts a space between cells. A reader that does not use
Strong numbers shows a `<w>` word as its text. A reader shows the translation of
`<g>` under its words; it never runs the two together as one text.

## Links in commentaries

The text of a commentary is HTML as given by its source. Links inside it use
two forms:

- `ref:<CODE>.<chapter>.<verse>` for a verse and
  `ref:<CODE>.<chapter>.<verse>-<CODE>.<chapter>.<verse>` for a range, where
  `<CODE>` is a book code as in `books.code`: `ref:JHN.3.16`,
  `ref:GEN.1.1-GEN.2.3`;
- `strong:<H|G><number>` for a Strong number: `strong:H7225`, `strong:G26`.

Converters rewrite links of the source into these forms. Other links lose their
`href`; their text stays.

## The verse in a commentary

A commentary may quote the verse it explains, for instance in Church Slavonic.
The words that repeat the verse stand in a paragraph of their own, right before
a plain paragraph of the commentary:

```html
<p class="hisbible-verse" title="по-славянски"><i>И изшедше…</i></p><p>О том, что апостолы…</p>
```

HisBible folds such a paragraph into a button at the start of the next one:
the reader already has the verse on the screen. `title` is the label of the
button, in the language of the commentary; both attributes are required, in this
order. The paragraph stands at the top level of the article, not inside another
tag, and nothing separates it from the next one, not even a line break. A
reader that does not know the class shows the words as a paragraph. A paragraph
that is not followed by a plain `<p>`, is empty, or has an empty `title` is
shown as it is.

## Index

The catalog is described by `index/index.json` in this repository. HisBible
reads it from
`https://raw.githubusercontent.com/vi-k/hisbible-catalog/main/index/index.json`.
Another catalog is the same file anywhere: module addresses in it are full
URLs. HisBible itself reads only this catalog, and takes module and font files
only from the releases of this repository: a `url` that does not start with
`https://github.com/vi-k/hisbible-catalog/releases/download/` drops its entry.

```json
{
  "format": 1,
  "catalog": "hisbible",
  "name": "HisBible",
  "updated": "2026-11-01",
  "modules": [
    {
      "id": "russyn", "type": "bible", "source": "ebible",
      "abbreviation": "russyn",
      "name": "Синодальный перевод", "description": "…",
      "language": "ru", "languageName": "Русский",
      "languageNameEnglish": "Russian", "script": "Cyrl", "direction": "ltr",
      "license": "PD", "copyright": "Public Domain",
      "books": {"ot": 39, "nt": 27, "dc": 0},
      "size": 4567890, "sha256": "…",
      "url": "https://github.com/vi-k/hisbible-catalog/releases/download/build-2026-11-01/russyn-2025-03-04.hb",
      "version": "2025-03-04", "moduleFormat": 1,
      "generator": "catalog_builder 0.3.0"
    }
  ],
  "fonts": {
    "Ethi": {
      "family": "Noto Sans Ethiopic", "license": "OFL-1.1",
      "size": 512345, "sha256": "…",
      "url": "https://github.com/vi-k/hisbible-catalog/releases/download/fonts/NotoSansEthiopic-Regular-86b9c07c.ttf"
    }
  },
  "withdrawn": [
    {"id": "xyz", "abbreviation": "xyz", "name": "…", "since": "2026-12-01"}
  ]
}
```

- `format` is the index version; it grows only with an incompatible change. A
  client that finds an index newer than it knows treats the catalog as
  unavailable and asks the user to update the app.
- `moduleFormat` is the file format version of the module. A client hides
  modules with a `moduleFormat` newer than it knows and modules of an unknown
  `type`. Unknown fields are skipped.
- `extraScripts`, a list of ISO 15924 codes, names the other scripts of the
  module text, as `extra_scripts` of its `meta`; the field is left out when
  there are none.
- `type` is `bible` for the translations of eBible.org, the editions of this
  repository and the translations taken from their authors, and `commentaries`
  for commentaries. A commentaries entry has the same fields; the `id` of one
  converted from CrossWire is `crosswire-<module in lowercase>`
  (`crosswire-kd`), so it never meets a `translationId` of eBible.org; one built
  from an archive has the `id` that its archive gives (`lopukhin`).
- `source` says where the module comes from: `ebible` for a translation of
  eBible.org, `crosswire` for commentaries converted from CrossWire, `edition`
  for an edition kept as USFM in this repository (`editions/<id>/`, see
  `README.md`), `commentary` for a commentary built from an archive in the
  releases of this repository, `author` for a translation taken from its
  author's site (`authors/<id>.json`, see `README.md`). A reader treats a value
  it does not know as no value. The builder always writes it. An entry without
  it comes from an index written before the field: it is `crosswire` when its
  `id` starts with `crosswire-` and `ebible` otherwise.
- `books` counts the books of the Old Testament, the New Testament, and the
  deuterocanon; for commentaries, the books that have comments or articles.
  `size` and `sha256` describe the file at `url`. `sha256` is 64 lowercase hex
  digits.
- `description` and `copyright` of a module are optional: the field is left out
  when the source gives no value.
- `version` follows "Versions" above; a client drops a module entry whose
  `version` is not a version. A module has an update when its `version` in the
  index differs from the installed one.
- `generator` names the builder version that produced the module file, as the
  `generator` key of its `meta` (`catalog_builder 0.3.0`). The builder rebuilds
  a module of another `generator` with a new `version`; an entry without the
  field comes from a builder that did not write it. A reader ignores the field.
- `fonts` maps ISO 15924 script codes to fonts for scripts that system fonts
  may lack. The field is optional; another catalog may leave it out.
- `withdrawn` lists modules removed from the catalog and the date of removal.
- HisBible asks for the index at most once a day, with `If-None-Match` and the
  previous `ETag`.
