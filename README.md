# hisbible-catalog

The HisBible module format and a catalog of free Bible translations from
eBible.org.

- `packages/hisbible_format` is a pure Dart package: the book list, verse
  numbering schemes, verse markup, reading and writing module files, and
  reading USFM and writing a module from it.
- `FORMAT.md` describes the module file format, the markup, and the catalog
  index.

## Building the catalog

`packages/catalog_builder` builds the catalog: it reads
`https://ebible.org/Scriptures/translations.csv`, takes the translations marked
`Redistributable` and downloadable (minus `exclude` in `overrides.json`),
builds a module from each USFM archive, adds the commentaries listed in
`sources/crosswire.lock.json` (see "Commentaries from CrossWire") and in
`sources/commentaries.lock.json` (see "Commentaries from an archive"), the
editions in `editions/` (see "Own editions") and the translations listed in
`authors/` (see "Translations from their authors"), publishes the modules as
GitHub
release files, and writes `index/index.json` and `sources/sources.lock.json`. A
row of `translations.csv` whose `translationId` is the id of an edition or of
an author's translation is not taken: that source builds the module. The
`build` workflow runs it on the 1st of every month at 03:00 UTC and on demand.
On the 8th, 15th, 22nd and 29th it runs with `--limit 0`: eBible's new and
updated translations wait for the 1st, and new versions of the authors'
translations go out within about a week. Run the commands from the repository
root after `dart pub get`:

```
dart run catalog_builder:build [--csv <path or url>] [--limit <N>] [--deadline <minutes>] [--rebuild <id>]... [--rebuild-before <YYYY-MM-DD>] [--allow-mass-withdrawal] [--dry-run] [--work <dir>]
dart run catalog_builder:build --one <zip> --csv <csv> [--out <file>]
dart run catalog_builder:build --apply-deletions <deletions.json>
dart run catalog_builder:build --accept-numbering <id> <fingerprint>
dart run catalog_builder:build --accept-numbering --rules
dart run catalog_builder:build --fill-numbering
```

- Without `--one`, `--apply-deletions` or a numbering key, the command builds
  the catalog. It
  publishes through `gh release` (credentials from `GH_TOKEN`) and writes
  `index/index.json`, `sources/sources.lock.json`,
  `sources/pending-deletions.json`, `sources/editions.lock.json`,
  `sources/numbering.lock.json`, `sources/numbering-held.json` (see "A module
  that counts verses differently"), and `out/report.md`. `--limit` caps the number of translation builds in one run,
  and the rest wait for the next run (commentaries, editions and authors'
  translations do not count toward it); `--work` is the folder for downloaded
  archives and built modules (default `out/work`).
- A run does not delete the release files that its new index no longer uses. It
  lists them in `sources/pending-deletions.json`, which is committed with the
  index. The next run deletes them at its start; by then the CDN of
  raw.githubusercontent.com serves the new index. A listed file that the
  current index, `sources/sources.lock.json` or
  `sources/commentaries.lock.json` uses is not deleted. A
  failed deletion stays in the list for the run after that.
- `--deadline` stops taking new translations that many minutes after the start;
  the translation in progress is finished, and the run writes its files as
  usual. The `build` workflow passes `--deadline 300`.
- If `translations.csv` lacks a column the builder reads, or `Redistributable`
  or `downloadable` is neither `True` nor `False`, the run fails before it
  changes anything. A row whose `translationId` is not letters, digits, `_` and
  `-`, or whose `UpdateDate` is not a real `YYYY-MM-DD` date (not
  `2026-02-30`), is skipped and listed in the report; the module built from it
  earlier stays as it is.
- A run withdraws at most 20 modules, or 5% of the catalog if that is more. If
  more translations disappear from `translations.csv`, the run withdraws none
  of them, deletes nothing of theirs, and says so in the report. It still
  writes the index, the lock and the report with all modules kept, and then
  exits with code 3. The `build` workflow commits and pushes `index/` and
  `sources/` as usual, and only then fails, naming the reason and the key. If
  eBible really withdrew them, run the build again with
  `--allow-mass-withdrawal` (in the workflow, the `allow_mass_withdrawal`
  input).
- When `gh` reports the GitHub API rate limit, the run stops at once: the
  translation in progress fails, the rest wait for the next run, and the report
  says why. A `GITHUB_TOKEN` allows about 1000 API requests an hour, and each
  module takes four or five. Build the first, full catalog in runs of about
  `--limit 200`, an hour apart.
- `--dry-run` publishes and deletes nothing and writes the same five files to
  `out/dry-run/`. It still downloads from eBible.org, CrossWire and authors'
  sites, checks the CrossWire archives against `sources/crosswire.lock.json`,
  and prints the files a real run would delete and upload.
- `--apply-deletions` deletes the files listed in a deletion list, for manual
  use: for example, `sources/pending-deletions.json` when no run is planned
  soon. Run it only when the pushed index has not used those files for at least
  ten minutes. A listed file that the index or `sources/` in the current folder
  still refers to is not deleted, and the command fails. Deleting a file that
  is already gone is not an error.
- `--one` builds one module from a USFM archive named
  `<translationId>_usfm.zip` or `<translationId>-<UpdateDate>_usfm.zip`; the
  translation is looked up in the given `translations.csv`. It ignores
  `overrides.json`.

### A book under a wrong code

A source may hold a book under the code of another one: in `grclxx` Ezra is
`2ES` and 4 Maccabees is `2MA`. The app then says that the translation has no
Ezra and shows Ezra as 2 Esdras. Name the real book in `overrides.json`:
`"books": {"<translationId>": {"<code in the source>": "<real code>"}}`, and
rebuild the module. The title of the book stays as in the source; `schemes`
below take the real code. A place that a reader saved under the wrong code
finds no book in the rebuilt module.

When the source has a book of its own under the real code, the build fails.
When it no longer has a book under the wrong one, the report warns: eBible has
probably corrected the source, so check the translation and remove the line. A
sign of a wrong code is a doubtful scheme in the report that matches none of
the chapters ("0 of 18 chapters").

### Verse numbering of a book

The builder finds the numbering scheme of each book (`eng`, `org`, `rso`,
`rsc`) from the last verses of its chapters. A Greek translation (language
`grc`) may also get `lxx`, a Latin one (`la`) `vul`: chapter lengths tell what
a book matches, not where its text comes from, so these two are offered only by
the language. Where the builder guesses wrong, set the scheme in
`overrides.json`:
`"schemes": {"<translationId>": {"<book code>": "<scheme>"}}`. For example,
`"grclxx": {"TOB": "lxx"}`: Tobit of the LXX lacks three verses, and its
chapters end as in the Russian Synodal. Then rebuild the module (see below).

The build report warns about a book whose scheme is doubtful: the scheme
matches fewer than 95% of its chapters (a chapter shorter than in every scheme,
translated in part, does not count), another scheme matches as often in the
chapters where the two differ, or `lxx` or `vul`, which the builder offers only
by the language, matches at least two chapters more: an English translation of
the Septuagint or the Vulgate; set such a scheme in `overrides.json`. A book
with a scheme in `overrides.json` is not checked. To check modules already
built, download them into a folder and run
`dart run catalog_builder:scheme_doubts <folder> overrides.json <out.tsv>` in
`packages/catalog_builder`: a line per doubtful book.

### A module that counts verses differently

Bookmarks, notes and links keep a place by verse number, so a new version that
counts the verses of a chapter differently moves them without a word. The
builder keeps, in `sources/numbering.lock.json`, how each released Bible counts
its verses: per book, the numbering of the book and the last verse of every
chapter, with the numbering of a chapter after `:` (stored in the module) or
`=` (found by the reading rules) when it is another one. A run compares every
Bible it builds with this record before the upload. A chapter changed when a
verse number of it leads to another place in any other numbering, or a place of
another numbering leads to another verse of it. Another number of verses alone,
a new chapter or a new book is not a change.

A changed version is not published: the previous one stays in the catalog, the
new reading goes to `sources/numbering-held.json`, the report lists the
chapters under "Numbering changed", and the run ends with exit code 3, so the
`build` workflow commits the index and then turns red. The rest of the catalog
is built as usual. Read the chapters in both versions. If the new count is
right, run the command from the report and push `sources/`:

```
dart run catalog_builder:build --accept-numbering <id> <fingerprint>
```

The command takes a version held by `--dry-run` too, from `out/dry-run/`.
The next run releases that version first, past `--limit`. If the version has
changed again by then, it goes out when its changes are among the allowed ones,
and is held again otherwise. If the count is wrong, correct the builder or
`overrides.json`; a version that counts verses as before goes out by itself.

A change of the reading rules in `hisbible_format` can move places in modules
that are already released, without any build. `dart test` fails then: run
`--accept-numbering --rules`, which reads every record again and prints the
chapters that count verses differently, read them, and commit the file with the
change of the rules.

`--fill-numbering` writes the records that are missing or belong to another
version, from the released modules; it downloads them. `--edition` and
`--author` compare the module they build as well, when they run in the root of
this repository, and exit with code 3 when the next build would hold it: accept
it before the push.

### A verse without its number

A source may lose the number of a verse: the verse then stands inside the one
before it, and a link to it opens the next verse. In `grclxx` the number is
often plain text ("δόλου. 29 κατὰ"), or a verse carries only the first number
of two ("1" for 1–2); Brenton has "23a" for 24. Or it divides a verse no
numbering divides: a place past the end of the chapter leads nowhere, so the
two stand under one number ("42–43"). Correct the text in `overrides.json`:
`"fixes": {"<translationId>": {"<code in the source> <chapter>": [["<was>",
"<becomes>"]]}}`, for example
`"1MA 8": [["δόλου. \u00a029 κατὰ", "δόλου.\n\\v 29 κατὰ"]]` or
`"1SA 13": [["\\v 1 ", "\\v 1-2 "]]`, and rebuild the module.

A source may also end a chapter in the wrong place: `eng-lxx2012` keeps Genesis
37:1 as 36:44. Give such a fix both chapters, `"GEN 36-37"`, and one piece that
holds the end of the first and the `\c` of the second. Never move the marker with
two fixes, one for each chapter: when the source changes, one of them may be made
without the other, and the module loses a chapter.

A fix is an exact replacement in the USFM text of its chapters, before it is
read; the code of the book is the one in the source, whatever `books` says. The
piece must stand in that text exactly once. Otherwise the module is built
without the fix and the report warns: the source has changed, so check the
place and correct or remove the line. Change numbers only, never the words of a
translation. Leave a merged verse alone where the numbering of the edition
already opens it by its present number: Tobit 4:7a–7l of Brenton are 4:7 in the
tables, and 4:8–18 would lead a link to the wrong verse. Give such a verse a
range at most.

### Copyright line of a module

The card of a module shows the copyright line of eBible.org. Where it leaves
something out, set the whole line in `overrides.json`:
`"copyrights": {"<translationId>": "<line>"}`, and rebuild the module. The
license of the module does not depend on it. The King James Version has such a
line: it is in the public domain except in the United Kingdom, where rights in
it are vested in the Crown.

### Rebuilding a module

A module is rebuilt by itself only when its translation gets a new `UpdateDate`
on eBible.org. To rebuild a module whose `UpdateDate` is the same, for example
after a change to `overrides.json` or to the builder, pass its translation id
to `--rebuild`; repeat the key for several modules. In the `build` workflow,
put the ids in the `rebuild` input, separated by spaces or commas. To rebuild
many modules, for example after a change to how the builder writes modules,
pass `--rebuild-before <YYYY-MM-DD>`; in the workflow, fill `rebuild_before`.
The run rebuilds, as `--rebuild` does, the modules the run takes whose current
file was built before that date (the date is in the release name `build-<date>`
of the file address; an address that cannot be read counts as older). They come
after explicit `--rebuild` ids and new or updated translations, and count
toward `--limit` and the deadline. A rebuilt module lands in the release of the
current run, so it is no longer before the date: when the run does not reach
all of them, run again with the same date and it continues where it stopped,
without rebuilding a module twice. Modules not reached are not an error: the
run exits normally, and the report says how many were rebuilt and how many are
left (a module that fails to build stays in "Failed" and in "left").

The builder also writes its version (`generator`, for example
`catalog_builder 0.4.0`) into the index entry of each module it builds. The
constant `builderVersion` grows in the same change that alters what the builder
writes into a module, and the run itself rebuilds the modules built by another
version: it queues them like `--rebuild-before` does, after explicit ids and
new or updated translations, and within `--limit` and the deadline, so they
never starve new work. Editions, commentaries and authors' translations of
another version are rebuilt first, like a forced rebuild. The report says how
many were rebuilt and how many are left ("Rebuild for catalog_builder 0.4.0: N
rebuilt, M left"); run again to continue.

The version stays when the change leaves most modules the same byte for byte:
growing it would offer everyone an update with nothing new in it. The table
`footnote_ranges` is such a change: only the editions with footnotes to several
verses get it. Rebuild those by id with `--rebuild`; the others write the table,
if they ever need it, at their next build.

A rebuilt module is published as the next revision of its version: `2025-03-04`
becomes `2025-03-04.1`, then `2025-03-04.2` (see "Versions" in `FORMAT.md`).
The app offers it as an update to everyone who installed the module. The run
builds it from the saved source copy in `sources/sources.lock.json`, and
downloads the archive from eBible.org only if there is no copy of the current
`UpdateDate`. The module goes to a new file, `<id>-<version>.hb` in
`build-<date>`, and the old file goes to `sources/pending-deletions.json` as
usual. When eBible publishes a new `UpdateDate`, the version starts again from
the bare date.

Rebuilds come first in the run, before new and updated translations, and count
toward `--limit`. An id that the run does not take (not in `translations.csv`,
not redistributable, excluded or skipped) is listed under "Failed" in the
report. The ids are not remembered between runs: a rebuild that is left out by
`--limit`, the deadline or the rate limit, or that fails, must be requested
again. Such a run writes its files as usual, names the ids in the report, and
exits with code 3; the `build` workflow commits and pushes `index/` and
`sources/` and then fails, naming them.

## Built-in cross references

The app ships one cross-reference module of its own, built from
[OpenBible.info](https://www.openbible.info/labs/cross-references/). It is not
part of the catalog and is not published: run
`dart run catalog_builder:build --openbible <out.hb>` and take the file. The
command downloads `https://a.openbible.info/data/cross-references.zip`, reads
`cross_references.txt` from the archive in memory, drops links with negative
votes, links to themselves and places outside the English numbering (`eng`),
and writes a `crossrefs` module, `numbering` `eng`, `license` `CC-BY-4.0`. Its
`version` is the date of the archive's `Last-Modified` header.

The first run writes the archive's sha256 and `Last-Modified` date to
`sources/openbible.lock.json`. A later run with another archive stops with an
error and leaves the lock and the module as they were; check the new data and
run again with `--accept-new-source` to take it. The same archive keeps the
version from the lock.

## Commentaries from CrossWire

Two public-domain commentaries of the
[CrossWire SWORD](https://www.crosswire.org/sword/) library can be built into
`commentaries` modules: `Clarke` (Adam Clarke) and `KD` (Keil and Delitzsch).
`dart run catalog_builder:build --crosswire <module> <out.hb>` builds one into
a file and records its archive in `sources/crosswire.lock.json`; the catalog
run builds and publishes every module recorded there. The command downloads
`https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/<module>.zip`
and reads the module's `.conf` and its zCom or zCom4 files from the archive in
memory. The module must be OSIS, UTF-8, ZIP-compressed, in the KJV
versification and `Public Domain`; anything else stops with an error and writes
nothing. The module gets `numbering` `eng`, `license` `PD`, `source`
`crosswire:<module>`, and its `version` is the `SwordVersionDate` of the
`.conf`.

OSIS markup becomes HTML, and references become links. The record of verse 1
often begins with an introduction to the book or the chapter; it is split off
into a book article (chapter 1) or a chapter article: in `Clarke` the comment
on the verse begins at the bold label "Verse 1", in `KD` at a paragraph opened
by a reference to verse 1. In `KD` a record often sits on the last verse of the
passage it explains, and the passage is named by the single reference of its
first paragraph; when that reference is in the same chapter and covers the
record's verses, the comment takes its range. The command prints how many
comments, articles and links it wrote.

Where `KD` has no such reference, the introduction is split off by a boundary
that someone read and wrote down in
`packages/catalog_builder/lib/src/crosswire/kd_boundaries.dart`: the record,
the beginning of the paragraph where the comment starts, the verses it is on
and a digest of the record's text. A record that has changed since stops the
build of the module, and so does a split that loses or repeats a word: read
the record again and correct its entry.

`KD` also has introductions at the end of the comment on another chapter:
usually the previous one, sometimes a distant one. They move to their own
chapter by
`packages/catalog_builder/lib/src/crosswire/kd_moves.dart`: the record, its
digest, the words the introduction starts with and the chapter it belongs to.
A moved introduction goes before the chapter's own article, and in chapter 1
after the article on the book; the verses of the comments do not change. The
same checks stop the build.

The archive stays the same when a boundary or a move changes, so the change
reaches the catalog only with a rebuild of `crosswire-kd`
(`--rebuild crosswire-kd`).

The first run of each module writes its archive's URL, sha256, version and date
to `sources/crosswire.lock.json`; the entries of other modules stay as they
are. A later run with another archive stops with an error and leaves the lock
and the module as they were; check the new data and run again with
`--accept-new-source` to take it.

### Commentaries in the catalog

To add a module to the catalog, run `--crosswire <module> <out.hb>` (with
`--accept-new-source` for a new archive of a module already listed) and commit
`sources/crosswire.lock.json`. The catalog run never takes a new archive
itself, in the workflow or not. For every module in the lock it downloads the
archive from CrossWire and checks its sha256 against the lock; an archive that
differs, or that cannot be downloaded, fails the module in the report, and the
module already in the index stays there as it was. The commentaries come first
in the run and do not count toward `--limit`; they are not withdrawn for being
absent from `translations.csv`, only when their entry leaves the lock.

A commentaries module enters the index with `type` `commentaries`, the id
`crosswire-<module in lowercase>` (`crosswire-clarke`, `crosswire-kd`),
`language` `en`, and the abbreviation of the module. Like a translation, its
archive is saved to `sources-<date>` and listed in `sources/sources.lock.json`
(as `<id>-<SwordVersionDate>.zip`), and the module goes to `build-<date>` as
`<id>-<version>.hb`. The version is the `SwordVersionDate`. A module whose
version has that date and whose saved copy is of the same archive is left as it
is. It becomes the next revision (`.1`, `.2`…) when an accepted archive has the
same `SwordVersionDate`, or when its id is given to `--rebuild`, or when it was
built before `--rebuild-before`; a new `SwordVersionDate` starts again from the
bare date. The report lists the comments, articles and links of each
commentaries module built.

## Commentaries from an archive

A commentary prepared elsewhere comes as a zip archive and is built into a
`commentaries` module. The archive is a release file, not a part of the git
history: a book whose rights holder asks to remove it can be removed for good.
It holds:

- `commentary.json`: `format` `1`, `id`, `abbreviation`, `name`, `description`,
  `language`, `languageName`, `languageNameEnglish`, `script`, `license`,
  `copyright`, `numbering` (`eng` or `rso`), `version` (a module
  version, the date of the archive), and `books`: book code to the number of
  its articles, at least one. An optional `direction` is `ltr` or `rtl`, `ltr`
  by default. An optional `withdrawn` lists the codes of the books removed
  from the commentary. An optional `private: true` marks an archive that must
  not be published: `--commentary` builds it as a user's own file, without
  `catalog` and `catalog_id`, and `--publish-commentary` and the catalog run
  refuse it. An optional `preface` is a list of articles about the commentary,
  `{"title": text, "parts": [{"kind": "title" | "paragraph" | "item", "text":
  text}]}`: the module shows them in its card. The `text` of a part is a plain
  string or a list of pieces: a string, `{"text": text, "bold": true}` or a link
  `{"text": text, "ref": "MAT.5.3-MAT.5.5"}` in the numbering of the archive; a
  link that leads nowhere is an error;
- `<CODE>.jsonl` for each book, an article per line: `{"c": chapter, "v":
  verse, "ec": last chapter, "e": last verse, "n": number, "h": HTML}`.
  Chapter 0 is an article on the book, verse 0 on the chapter; `e` is there
  only for a range, `ec` only for a range that ends in another chapter, `n`
  only for the second article of the same place (`2`) and those after it. The
  words of the verse may stand in a paragraph of their own, see "The verse in
  a commentary" in `FORMAT.md`.

```
dart run catalog_builder:build --commentary <zip> <out.hb>
dart run catalog_builder:build --publish-commentary <zip> [--csv <csv>] [--dry-run]
dart run catalog_builder:build --check-withdrawal <id>
```

`--commentary` builds the module into a file and publishes nothing. An article
on a place that the numbering does not have, a tag the app does not show, a
link that leads nowhere, a number of articles other than declared, or a file
that is in the archive twice or has a wrong checksum fails the build with the
reasons and exit code 1.

`--publish-commentary` checks the archive the same way, uploads it to the
`commentaries` release as `<id>-<version>.zip`, downloads it back to compare,
and writes its address, sha256, version, date and `withdrawn` books to
`sources/commentaries.lock.json`. It refuses an `id` that belongs to an
edition, an author, CrossWire, a row of `translations.csv` (`--csv` names
another copy of it) or an entry of the index that is not a commentary, even a
withdrawn one: readers may still have that module. The index does not say what
a withdrawn module was, so to bring back a commentary take its entry out of
`withdrawn` in `index/index.json` by hand. It also refuses a version that is
not newer than the recorded one (`.10` comes after `.9`), and an archive whose
`withdrawn` lacks a book the recorded one named. To bring such a book back on
purpose, take its code out of the lock first. The former archive goes to
`sources/pending-deletions.json`. A published archive is never replaced: a
changed one needs a new `version`. If the command fails halfway, run it again.
Then commit and push `sources/`. `--dry-run` uploads and writes nothing.

The catalog run builds the module after the editions and by their rules: it
does not count toward `--limit`; the module is rebuilt when the sha256 of its
archive or its `withdrawn` differ from those in the digest of
`sources/editions.lock.json`, when its id is given to `--rebuild`, or when it
was built before `--rebuild-before` or by another version of the builder; one that fails to build keeps its index entry
and is reported as an edition not built, with exit code 3. The version of the
module is the version of the archive, or the next revision of the previous
module when that has the same date or a later one. A commentary whose id
belongs to another source by the rule above, or whose archive has a book that
the lock names withdrawn, is not built and is reported the same way; the module
that holds the id is not touched. The index entry has `source` `commentary`.
The module leaves the catalog when its entry leaves the lock; add its archive
to `sources/pending-deletions.json` by hand then.

### Removing a book

1. Make an archive without the book, with its code in `withdrawn` and a new
   `version`. The description should say that the book was removed.
2. Run `--publish-commentary <zip>`, commit and push `sources/`, and run the
   `build` workflow. The run deletes the former archive, builds the module
   without the book, and lists the former module for deletion.
3. Pull. Ten minutes after the workflow pushed the index, delete the former
   module without waiting for the next run:
   `dart run catalog_builder:build --apply-deletions sources/pending-deletions.json`.
4. Run `--check-withdrawal <id>` in a full clone. It reads the former addresses
   of the module and its archives from the git history and says which of them do
   not answer 404, which other files with this id are still in the releases, and
   whether the current archive and module still hold a book that the lock has
   ever named as withdrawn. Until it exits with 0 the removal is not finished:
   delete what it names, or repeat step 3 if a deletion failed, and check again.

Links from other books to the removed one stay: they lead to the Bible. A
module already installed loses the book when its reader updates it.

## Own editions

An edition is a translation kept in this repository as USFM, corrected here,
and built into a catalog module by the catalog run. It lives in
`editions/<id>/`:

- `edition.json` gives the module's `id`, `abbreviation`, `name`,
  `description`, `language`, `languageName`, `languageNameEnglish`, `script`,
  `direction`, `license`, `copyright`, and `sourceUrl`; all of them are
  required. The `id` is the name of the folder, and `direction` is `ltr` or
  `rtl`. An optional `citation` becomes the module's `citation`. An optional
  `schemes` sets verse numbering by hand: a key is a book code (`HOS`) or a
  book code and a chapter (`HOS 1`), a value is a scheme of `FORMAT.md` (`rsc`,
  `org`). A book scheme replaces the detected one, and the build does not doubt
  it; a chapter scheme is for a chapter that numbers its verses unlike its book
  (the `chapter_schemes` table). A scheme that does not reach the module — no
  such book or chapter, or a chapter scheme equal to the scheme of its book —
  fails the build.
- `usfm/` holds the books, one USFM file each, ending in `.usfm` or `.sfm`;
  other files there are not read. Besides standard USFM, a verse may carry the
  user marker `\zvl` right after its number: `\v 24 \zvl а\zvl*` shows the
  verse without its number and with *[а]* at its end, as the printed edition
  marks it; `\zvl\zvl*` shows neither (the `verse_labels` table of
  `FORMAT.md`). The verse keeps its number as its place. A number the edition
  prints otherwise than the verse or range is the standard `\vp`:
  `\v 1-5 \vp 1–6а\vp*` is verses 1–5 shown as *1–6а* (the `verse_numbers`
  table).
- `spelling.tsv` is the spelling table: one `old<TAB>new` pair per line, in
  lowercase and without stress marks; empty lines and lines starting with `#`
  are skipped. The USFM keeps the spelling of its source, and the builder
  replaces whole words by the table, keeping a capital letter and stress marks
  and leaving markers and attributes alone. A word is taken out of the modern
  spelling by deleting its line.
- `CHANGES.md` is the log of changes to the text of the source: the verse, the
  reading of the source, and the reading taken. Every change of the text has a
  line there. Stress marks, notes and cross references are not listed; the
  edition's `README.md` describes them.
- `README.md` says what the edition is based on and what its brackets, italics
  and notes mean.

To correct the text, edit the USFM file, add a line to `CHANGES.md`, and
commit. The next catalog run sees that the edition changed and rebuilds the
module; nothing else has to be run. To check a change first, build the module
into a file:

```
dart run catalog_builder:build --edition editions/<id> <out.hb>
```

The command publishes nothing. It prints the number of verses, the books of the
Old Testament, the New Testament and the deuterocanon, the words the spelling
table replaced, the cross references that became links and those that did not,
and how many books are in each numbering scheme, followed by warnings. A module
that would lose text (an unknown marker, a dropped fragment), keep markup in
its text, or have a different number of verses than there are `\v` markers is
not written: the command lists the reasons and exits with code 1.

### Editions in the catalog

The catalog run builds the editions first, before the commentaries, and they do
not count toward `--limit`. The module of an edition takes the place of the
eBible module with the same id: the id stays, the eBible row is not taken, and
the module is never withdrawn because eBible drops that row. Its index entry
has `source` `edition`.

The run records a digest of each edition folder (`edition.json`,
`spelling.tsv`, and the files of `usfm/`) in `sources/editions.lock.json`. An
edition is rebuilt when its digest differs from the recorded one, when its
index entry does not come from the edition yet, when its id is given to
`--rebuild` (in the workflow, the `rebuild` input), or when it was built before
`--rebuild-before`; otherwise its entry stays as it is. The version of the
module is the date of the run. When the previous version has the same date or a
later one, as after a second build on the same day, the version is the next
revision of the previous one (`.1`, `.2`…): it never goes back. The run date is
later than the date of the eBible module it replaces, so the app offers the
edition as an update to everyone who installed that module.

The module goes to `build-<date>` as `<id>-<version>.hb`. The old module file
goes to `sources/pending-deletions.json`, and so does the saved eBible source
copy with the same id, which leaves `sources/sources.lock.json`. An edition
that fails to build is listed under "Failed" in the report; its index entry and
its digest stay as they were, the next run tries again, and the run ends with
exit code 3, so the workflow commits the index and then turns red with "Edition
not built". The same goes for a folder of `editions/` that cannot be read (a
broken `edition.json`, no `usfm/` or `spelling.tsv`), known by the `id` in its
`edition.json` if that can be read and by the folder name otherwise, and for an
id that two folders declare: neither of them is built. Such an id still keeps
the eBible row out and is not withdrawn, and the rest of the run goes on. The
report lists each built edition under "Editions" with the numbers `--edition`
prints except the book counts: verses, words replaced, links, unresolved cross
references, and numbering schemes. Its warnings go under it; an edition that
was not built is listed there with the reasons.

## Translations from their authors

Some translators publish and update their work on a site of their own. The
catalog takes such a translation, with its author's consent, from there: the
repository keeps only its settings, never its text, and does not correct it. A
mistake in the text goes to the author, and the next catalog run picks up the
corrected file.

The settings are `authors/<id>.json`:

- `id`, `abbreviation`, `name`, `citation`, `description`, `language`,
  `languageName`, `languageNameEnglish`, `script`, `direction`, `license`,
  `copyright`, `sourceUrl` (the page of the translation) and `archiveUrl` (the
  `https` address of the file) are required. The `id` is the name of the file.
- `counts` is how much markup the translation has: `headings`, `parts` (pieces
  of a verse), `footnotes` and `strong` (Strong's numbers).
- `books` lists every book: a book code of `FORMAT.md` → `scheme`, the
  numbering scheme of the book; `chapters`, optional, the chapters that number
  their verses unlike the book (`{"7": "rsc"}`); and `letters`, the number of
  letters in the book. A book without numbering tables (`H171`, or any book out
  of the book catalog) takes only `eng`.
- `interlinear`, optional, `true` for a text whose words are followed by their
  translation (`<n>…</n>`); `counts` then has `glosses`, the number of these
  translations.
- `strongPrefix`, optional, `G` (the default) or `H`: whose Strong's numbers
  the text has. `strongBooks`, optional, the books that keep them: `all` (the
  default), `nt` or `none`.
- `extraScripts`, optional, the scripts of the verses besides `script`
  (`["Ethi"]`), ISO 15924 codes. A letter of any other script, or a listed
  script the text does not have, stops the build.
- `allowOlder`, optional, is the sha256 of an archive that may go out although
  it is older than the published one (see below).

An unknown or missing field, book or scheme, or a book written twice, makes the
file unreadable.

The archive is a ZIP of two SQLite files, `*.SQLite3` with the text and
`*.commentaries.SQLite3` with the footnotes, which an interlinear text may
lack; a third file, a file written twice or a checksum that differs stops the
build. The builder knows their markup: Strong's numbers after words, footnote
marks, headings, and labels of the pieces of a verse (`(24a)`), which become
`part` of `FORMAT.md`. Nothing is guessed: another tag, a translation without a
word before it, a number without a word, a footnote mark that differs from the
list of footnotes, a book that is not in the settings or is missing from the
archive stops the build. Only whitespace (spaces, tabs, line breaks) at the
ends of a verse, a footnote, a heading or a translation of a word is dropped.
The written module is then read back and compared with the archive: the text,
the translations of words, the numbers and the marks of every piece, every
footnote and heading, the books and their schemes. Every place must open as
itself in the app, a book must keep at least 90% of its `letters`, the whole
translation at least 98% of the letters and 95% of each of its `counts`. When
the author has removed markup on purpose, or has put it back (the site shows
the same), write the new number into `counts`.

To write or check the settings, build the module into a file; the command
publishes nothing:

```
dart run catalog_builder:build --author <id> <archive.zip> <out.hb>
```

It prints the number of verses, of parts, headings, footnotes and Strong's
numbers for `counts`, and of books, the sha256 and the last change of the
archive, and the letters of each book for `letters`. A module that fails a
check is not written: the command lists the reasons and exits with code 1.

### Authors' translations in the catalog

The catalog run builds them after the editions and the CrossWire commentaries,
and they do not count toward `--limit`. Every run downloads the archive, up to
three times when the site does not answer. The module is built when the digest
of the settings and the archive differs from the recorded one, when its id is
given to `--rebuild`, when it was built before `--rebuild-before`, or by
another version of the builder; otherwise its entry stays as it is. The version
is the date of the run or the next revision, as for an edition. The index entry
has `source` `author`.

The archive goes to `sources-<date>` as `<id>-<version>.zip` and is listed in
`sources/sources.lock.json`; the module goes to `build-<date>`. The entry of
the module in `sources/editions.lock.json` has the `digest`, the sha256 of the
`archive`, the date of its last change (`revised`) and the archives the catalog
has `replaced`. An archive that was replaced already, or whose last change is
earlier than `revised`, is not an update: the author's site may have an old
file back. It fails the build until its sha256 is in `allowOlder`.

A translation that fails for any reason (the site, the archive, the settings,
an upload, an id that an edition holds) keeps its previous entry, digest and
saved copy. The report lists it with the reasons under "Authors", and the run
ends with exit code 3: the workflow commits the index and then turns red with
"Author module not built". To withdraw a translation, delete its settings file.

## License

The code is under the MIT License (see `LICENSE`). Third-party notices are in
`packages/hisbible_format/NOTICE`. Bible modules keep the licenses of their
translations.

The releases of this repository also republish files of others:

- the `fonts` release holds Noto fonts, under the SIL Open Font License 1.1
  (OFL-1.1), which each font file carries;
- the `sources-<date>` pre-releases hold the USFM archives of eBible.org as
  they were downloaded, unchanged, under the terms of each translation, and the
  archives of the translations in `authors/`, unchanged, under the license in
  their settings;
- the `commentaries` pre-release holds the archives described in "Commentaries
  from an archive". A module with `license` `unknown` has parts whose rights
  holders are not known; its description says where to write about them.

The built-in cross-reference module (see "Built-in cross references") is made
from OpenBible.info data under CC BY 4.0; the module carries the attribution in
its `copyright`.
