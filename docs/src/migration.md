# Migration from 2.x

Version 3.0 replaces the parsers, writers, and styles written in Julia with the Rust library `libzettel`, and drops the command line.
The types [`ZettelEntry`](@ref), [`ZettelLibrary`](@ref), and `PersonName` are kept.

## Removed names

| 2.x | 3.0 |
| --- | --- |
| `readBibtexLibrary`, `readJsonLibrary`, `readYamlLibrary`, `readEntries` | [`loadLibrary`](@ref) or [`readBibliography`](@ref) |
| `readBibtexFile`, `readJsonFile`, `readYamlFile` | [`loadLibrary`](@ref) |
| `readBibtexString`, `readJsonString`, `readYamlString` | [`parseBibliography`](@ref) |
| `readBibtexEntry`, `readJsonEntry`, `readYamlEntry` | [`readEntry`](@ref) or [`entryFromString`](@ref) |
| `writeBibtexLibrary`, `writeJsonLibrary`, `writeYamlLibrary` | [`saveLibrary`](@ref) or [`writeBibliography`](@ref) |
| `bibtexToJson`, `jsonToBibtex`, `bibtexToYaml`, `yamlToBibtex`, `yamlToJson`, `jsonToYaml` | [`convertBibliography`](@ref) |
| `decodeTex`, `encodeTex` | done on reading and on writing (`texAccents = false` writes the letters themselves in BibTeX) |
| `fixJournalAbbreviations!`, `fixMonth!`, `orderFields!` | [`normaliseLibrary`](@ref) |
| `fetchFromCrossref`, `fetchFromDataCite` | [`fetchFromDoiSource`](@ref) |
| `fetchCrossrefJson`, `saveCrossrefJson`, `crossrefJsonToZettelJson` | [`fetchFromDoiSource`](@ref) and [`saveLibrary`](@ref); the raw record of the provider is no longer available |
| `SimilarityConfig`, `similarityScores`, `totalSimilarityScore`, `similarityReport`, `verySimilarEntry`, `findVerySimilarEntry` | [`findDuplicates`](@ref), with a `threshold` for titles; no scores |
| `entryKeyFromNameAndYear` | [`generateKeys`](@ref) |
| `splitGivenName` | [`getPersons`](@ref) |
| `personRoles` | none; it was `("author", "editor", "translator")` |
| `stripOuterBraces`, `nonEmptyString`, `getString`, `getFileExtension`, `encodeUriComponent`, `isAsciiUnreserved` | none; these were helpers |
| `zettelCLI` | the [`zettel` program](#The-command-line) |

## Changed behaviour

- **Loading changes less.** Months are not rewritten, journal macros such as `\apj` are not expanded, and fields are not reordered. Call [`normaliseLibrary`](@ref) for what 2.x did on loading.
- **Lists of names are rewritten**, family name first (`"Albert Einstein"` becomes `"Einstein, Albert"`), on reading and by [`normaliseLibrary`](@ref), [`mergeLibraries`](@ref), [`deduplicateLibrary`](@ref), and [`generateKeys`](@ref).
  A collaboration is recognised and kept whole without braces (`LIGO Scientific Collaboration`, `CTA Consortium`, `Telescope Array`); see [`renderBibliography`](@ref) for the rule.
  Collaborations that share a plural noun, or are separated by commas, get one name each: `the ATLAS and CMS Collaborations` becomes `ATLAS Collaboration and CMS Collaboration`, and a series loses its leading "the".
  Capitals are kept as written.
  Put any other name that must not be split in braces (`{Max Planck Society}`), or it is taken for a person and becomes `Society, Max Planck`; do not count on a warning when a file is read.
- **Braces inside values are mostly kept**, as are empty fields. A braced accent or letter command loses its braces (`{\O}` is read as `Ø`, and `{{\O}}` as `{Ø}`), since BibTeX does not protect the case of such a group.
- **`\ensuremath{X}` outside mathematics** is read as `{$X$}`.
- **`collaboration` and `collaborationauthor`** are lists of literal names, split at `and` and at commas, and never persons: a name with a comma, as in `"Kim, Lee"`, is returned in braces.
- **Ties in names become spaces**: `B.~P.` is read as `B. P.`.
- **Names are written family name first**, too, whatever the form in the entry, with a warning for a name that could be read in more than one way.
- **TeX accents are still written in BibTeX**, in part with other braces (`{\"o}`, `{\ae}`), with one exception: [`convertBibliography`](@ref) and [`writeBibFromBbl`](@ref) keep UTF-8 if the BibTeX file that they read types accented letters in it. [`renderBibliography`](@ref), [`saveLibrary`](@ref), and the other writers of a [`ZettelLibrary`](@ref) write TeX commands, since a library does not keep the spelling of the file. `texAccents = true` or `false` forces either. JSON, JSON Lines, and YAML are always in UTF-8.
- **Writing is strict.** If the format cannot hold the data, writing fails unless `allowLoss` accepts the loss. One loss is accepted by default, with a warning: BibTeX trims a value and turns each run of white space in it into one space, so that an abstract with several paragraphs becomes a single one.
- **Repeated keys are refused** by `ZettelLibrary(entries)` (2.x kept the last) and on reading, even if the entries are equal. Choose a `policy` in [`parseBibliography`](@ref) to resolve them. Keys that differ only in case are read, with a warning, but a `policy` and [`mergeLibraries`](@ref) treat them as repeated.
- **`@string` macros survive a conversion** from BibTeX to BibTeX, by [`convertBibliography`](@ref) and [`writeBibFromBbl`](@ref); elsewhere they are expanded.
- **Files are replaced only when the new content is complete**, and [`writeBblFromAux`](@ref) and [`writeBibFromBbl`](@ref) refuse to write over a file that they read.
- **Constructing an entry** only copies the fields and lowers their names, and refuses two names that become equal.
- **`entryToString` in JSON and YAML** gives a list with one element, not a bare object.
- **Searching** ignores diacritics and TeX accents as well as case, and matches a person as `Family, Given` and as `Given Family`.
- **`filterByField` with an empty value** selects the entries that have the field, not every entry.
- **Sorting** takes `by` and `rev`, ignores case and diacritics, and puts an entry named by `crossref` after the entry that names it.
- **LaTeX files.** A missing `.aux` file is an `ArgumentError` (2.x gave an empty `AuxData`). Files included by `\@input` from outside the directory of the main file are not read, with a warning. The styles are those of zettel, so the `.bbl` may differ, and there are no more progress or `@info` messages.
- **DOI requests** send no e-mail address and read no environment variable: `mailto`, `CROSSREF_MAILTO`, `CROSSREF_PLUS_API_TOKEN`, and `CROSSREF_USER_AGENT` are gone. Use the keywords `userAgent` and `plusToken`. Redirects are not followed.
- **A `fetcher`** given to [`fetchFromDoiSource`](@ref) returns the HTTP status and the body, `(status, body)`, where 2.x expected the body only. `DATACITE_USER_AGENT` is no longer read either.
- **The extension `.jsonl`**, and the format name `"jsonl"`, now mean [`JsonLinesFormat`](@ref), with one entry per line, instead of [`JsonFormat`](@ref).
- **[`findEntryByKey`](@ref) refuses a key that several entries have.**
- **A DOI entry keeps every plain value of the provider's record** as a field (2.x kept a selection).
- **Failures are `ErrorZettelOperation`**, where 2.x threw `ArgumentError` for malformed text, an unknown DOI source, or an unknown style.
- **The dependency on Python (`pybtex`) is gone.**

## What 3.0 does not do

- Interactive prompts, progress bars, and the library update with time-stamped backups, sorted insertion, and lookup of attachment files (`libupdate`).
- A forced key on import. Set it afterwards, with `zettel keys` or by building a new [`ZettelEntry`](@ref).
- Weighted similarity scores between two entries.
- The raw JSON record of Crossref.

## The command line

The `zettel` program of the [Rust repository](https://github.com/rafaelab/zettel) replaces the former command line.
Build it from a clone with `cargo install --locked --path crates/zettel-cli` (Rust 1.89 or newer).
Its [command reference](https://github.com/rafaelab/zettel/blob/main/docs/book/src/reference/commands.md) describes all options; note that the arguments differ from those of 2.x.
In JSON and YAML, `zettel` writes the layout of version 1 by default; give `--profile zetteljl2` for that of Zettel.jl 2.x.

| 2.x | `zettel` |
| --- | --- |
| `zettel in.bib out.json`, `zettel convert in out --to fmt` | `zettel convert in.bib -o out.json` (`--from`, `--to`) |
| `zettel --query KEY --library FILE` | `zettel get FILE --key KEY`, which prints the entry, not the former summary |
| `zettel bbl paper.bbl lib.bib used.bib` | `zettel cited paper.bbl lib.bib -o used.bib` |
| `zettel paper.aux [--style S] [--output FILE]` | `zettel bbl paper.aux [--style S] [-o FILE]` |
| `zettel paper.aux --library FILE` | none: `zettel bbl` reads the libraries next to the `.aux` file; in Julia, [`writeBblFromAux`](@ref) has `libraryFiles` |
| `zettel doi DOI --source NAME --output FILE`, `zettel DOI` | `zettel fetch DOI --provider NAME -o FILE` (no `--mailto`, `--plus-token`, or `--forceKey`) |
| `zettel paste --to fmt` | `zettel convert - --from bib --to fmt` |
| `zettel paste --library FILE` | save the entry in `new.bib`, then `zettel merge --policy rename FILE new.bib -o all.bib` |
| `zettel libupdate --library FILE` | `merge` as above, then `keys` and `duplicates`; no backup and no attachments |
| `zettel --help` | `zettel --help` |
