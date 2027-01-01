# Changelog



---
## 3.0.1 — 2027-01-01

### Reading and writing
- The keyword `texAccents` of `renderBibliography` and `convertBibliography` defaults to `nothing` instead of `true`, and the Rust library chooses: `convertBibliography` from BibTeX that types accented letters in UTF-8 keeps them so. A `ZettelLibrary` is still written with TeX commands.
- `writeBibFromBbl` keeps UTF-8 under the same rule, instead of always writing TeX commands.
- With the new `libzettel`, braced accents and letter commands lose their braces on reading (`{\O}` gives `Ø`), `\ensuremath{X}` outside mathematics is read as `{$X$}`, ties in names become spaces, and `collaboration` and `collaborationauthor` are lists of literal names, split at `and` and at commas.
- With the new `libzettel`, BibTeX writes letter commands as `{\ae}` instead of `\ae{}`.


---
## 3.0.0 — 2026-12-31

`Zettel.jl` is now an interface to the Rust library `libzettel` of [zettel](https://github.com/rafaelab/zettel).
See the migration guide in the documentation for the replacements.

### Core
- **Breaking:** parsing, writing, names, keys, similarity, sorting, searching, LaTeX files, and DOI records are handled by `libzettel`, which `Pkg` downloads for macOS and Linux (x86-64 and ARM64) and Windows (x86-64). The environment variable `ZETTEL_LIBRARY` names another copy.
- **Breaking:** the dependencies on Python (`pybtex`, through `Pybtex.jl` and `PythonCall.jl`), `HTTP`, `YAML`, `ProgressMeter`, `Printf`, and `Logging` are gone.
- **Breaking:** failures of the library are `ErrorZettelOperation`, with a list of `Diagnostic`s, instead of `ArgumentError`.
- New: `ErrorZettelLibrary`, for a library that is missing or does not fit.

### Command line
- **Breaking:** the command line is gone, with its executable, build scripts, and `zettelCLI`. The `zettel` program of the Rust repository replaces it.
- **Breaking:** the extraction scripts of `tools/` and `ZETTEL_TOOLS_DIR` are gone.

### Removed functions
- **Breaking:** readers and writers: `readBibtexFile`, `readBibtexString`, `readBibtexEntry`, `readBibtexLibrary`, `writeBibtexLibrary`, `readJsonFile`, `readJsonString`, `readJsonEntry`, `readJsonLibrary`, `writeJsonLibrary`, `readYamlFile`, `readYamlString`, `readYamlEntry`, `readYamlLibrary`, `writeYamlLibrary`, `readEntries`.
- **Breaking:** conversions: `bibtexToJson`, `jsonToBibtex`, `bibtexToYaml`, `yamlToBibtex`, `yamlToJson`, `jsonToYaml`; use `convertBibliography`.
- **Breaking:** TeX and tidying: `decodeTex`, `encodeTex`, `fixJournalAbbreviations!`, `fixMonth!`, `orderFields!`.
- **Breaking:** DOI: `fetchFromCrossref`, `fetchFromDataCite`, `fetchCrossrefJson`, `saveCrossrefJson`, `crossrefJsonToZettelJson`.
- **Breaking:** similarity: `SimilarityConfig`, `similarityScores`, `totalSimilarityScore`, `verySimilarEntry`, `findVerySimilarEntry`, `similarityReport`.
- **Breaking:** helpers: `getFileExtension`, `nonEmptyString`, `stripOuterBraces`, `encodeUriComponent`, `isAsciiUnreserved`, `entryKeyFromNameAndYear`, `getString`, `splitGivenName`, `personRoles`, and the internal `fileExtensionFromFormat`.

### Reading and writing
- New: `parseBibliography` and `renderBibliography`; `JsonLinesFormat`; the profile `:version1` of JSON, JSON Lines, and YAML.
- **Breaking:** loading no longer rewrites months, expands journal macros, or reorders fields (see `normaliseLibrary`); braces inside values, empty fields, and `\ensuremath` are kept. Lists of names are written family name first.
- **Breaking:** a name without a comma that is recognised as a collaboration (`CMS Collaboration`, `CTA Consortium`, `Telescope Array`) is kept whole, without braces, where 2.x lists were otherwise rewritten family name first. BibTeX writes it in braces. A name already in braces that is recognised is returned without them.
- **Breaking:** collaborations that share a plural noun are read as separate names: `the ATLAS and CMS Collaborations` gives `ATLAS Collaboration and CMS Collaboration`.
- Collaborations separated by commas (`The LIGO Scientific Collaboration, the Virgo Collaboration, and the KAGRA Collaboration`) are read as one name each, not as a person.
- **Breaking:** where two or more collaborations follow one another, each loses a leading "the", "for the", or "on behalf of"; their capitals are kept.
- **Breaking:** `generateKeys` uses the short collaboration token (`cms`) when the first author is a collaboration, and ignores a leading "the", "for the", or "on behalf of (the)" (`The Pierre Auger Collaboration` gives `auger`).
- New: `texAccents = false` writes accented letters in BibTeX as they are, instead of as TeX commands.
- **Breaking:** writing fails if information would be lost, unless `allowLoss` accepts it. By default, only the white space that BibTeX does not keep, such as empty lines between paragraphs, is accepted.
- **Breaking:** a file with a repeated key is refused, unless a `policy` says what to do.
- **Breaking:** the extension `.jsonl` and the format name `jsonl` mean `JsonLinesFormat`, instead of `JsonFormat`.
- **Breaking:** `findEntryByKey` refuses a key that several entries have.
- New: `convertBibliography` takes the formats from the extensions when they are not given, and the keywords `allowLoss`, `permissive`, `profile`, `macros`, and `texAccents`.
- A file is replaced only once its new content is complete, so that a full disk or an interruption does not destroy a library.
- `convertBibliography` keeps `@string` macros where the output can hold them.
- **Breaking:** `entryToString` in JSON and YAML gives a list with one element.

### Entries and libraries
- **Breaking:** the constructor of `ZettelEntry` only copies the fields and lowers their names; names that become equal are an `ArgumentError`.
- **Breaking:** `ZettelLibrary` refuses repeated keys, instead of keeping the last.
- New: `getPersons`, `validateLibrary`, `normaliseLibrary`, `mergeLibraries`, `deduplicateLibrary`, `findDuplicates`, `generateKeys`.
- `sort` and `sort!` take `by` and `rev`.
- New: `searchEntries` takes `entryType` and `exact`.
- **Breaking:** searching and sorting ignore diacritics and TeX accents as well as case; `filterByField` with an empty value selects the entries that have the field.

### LaTeX
- **Breaking:** `.bbl` files are written with the styles of zettel, so their content may differ; an unknown style is an `ErrorZettelOperation`.
- **Breaking:** `writeBblFromAux` and `writeBibFromBbl` refuse to write over a file that they read. `libraryFiles` may be a single string.
- **Breaking:** a missing `.aux` file is an `ArgumentError`. Files of `\@input` outside the directory of the main file are not read, with a warning.
- No more progress or `@info` messages.

### DOI
- **Breaking:** the keyword `mailto` and the environment variables `CROSSREF_MAILTO`, `CROSSREF_PLUS_API_TOKEN`, `CROSSREF_USER_AGENT`, and `DATACITE_USER_AGENT` are gone; use `userAgent` and `plusToken`. Redirects are not followed.
- **Breaking:** a `fetcher` returns the HTTP status and the body, `(status, body)`, instead of the body only.
- **Breaking:** an entry keeps every plain value of the record of the provider as a field; an unknown source is an `ErrorZettelOperation`.

---
## 2.6.7 — 2026-12-29

### CLI
- `--query` now shows the publisher for `Book`, `InBook`, `InCollection`, and `InProceedings` entries when available.
- `InBook`, `InCollection`, and `InProceedings` entries also show `In: <booktitle>` when the book title differs from the contribution title.
- The arXiv identifier now follows the DOI and still appears when the DOI is absent.

### Workflows
- Add workflow to automatically create releases.

---
## 2.6.6 — 2026-12-24

### TeX escaping
- Fixed `\\&` in BibTeX output, which LaTeX reads as a line break followed by an alignment tab ("Misplaced alignment tab character &"). Since 2.6.4 `encodeTex` escaped every `&`, including one already written as `\&`, so a JSON or YAML value in TeX style (`A\&A`, written by hand or by versions before 2.6.4) became `A\\&A` on conversion to BibTeX. `encodeTex` now leaves an `&` preceded by an odd number of backslashes as it is, which makes it idempotent on ampersands; after an even number (`\\&`, a line break) the `&` is still escaped.
- A `.bib` file that already carries `\\&` is repaired by a BibTeX round trip (`zettel convert in.bib out.bib --to bib`): it is read as `\&` and written back as `\&`.
- `.bbl` files generated from an `.aux` file are now TeX-encoded, as BibTeX output is. Field values are stored with a plain `&`, which was copied as a bare `&` into the `.bbl` and broke compilation for journals such as `A&A`. Non-ASCII characters are now also written as TeX accents in the `.bbl` (`Müller` → `M\"uller`); `\bibitem[...]` labels are unchanged.

### AUX → BBL
- Fixed `\nocite{*}` (`\citation{*}` in the `.aux`): `writeBblFromAux` threw `UndefVarError: keys`, because a local variable shadowed `Base.keys`.
- Fixed `alpha` labels for first authors with non-ASCII names: the label sliced the name by bytes (`"Müller"[1 : 3]`) and threw a `StringIndexError`. It now takes the first three characters (`Mül21`) and drops grouping braces, so `{CMS}` gives `CMS12` rather than an unbalanced `{CM12`.

### CLI
- New option `--forceKey <key>` for `paste`, `libupdate` and `doi`: the new entry gets exactly `<key>`, in any case or pattern (e.g. `myKey22026a`), with no generated key, no interactive prompt and no 4-digit year required. The key must be non-empty and contain no whitespace and none of `{ } ( ) , " # % \ = ~`.
- A forced key never overwrites an entry: `paste --library` and `libupdate` refuse a key that already exists in the library. `paste --forceKey` requires exactly one pasted entry, and `libupdate` refuses `--key` together with `--forceKey`. Duplicate detection in `libupdate` still applies.
- The help text of `libupdate --key` now states that the key must follow the `surnameYYYYx` pattern (behaviour unchanged).

### Helpers
- `isAsciiUnreserved` returned `nothing` for every byte (a bare `return` on its own line), so `encodeUriComponent` threw a `TypeError` for any input. Both now work.
- `fileExtensionFromFormat(format)` called `getFileExtension` on a type and threw a `MethodError`; it now forwards to the method for the format's type.


---
## 2.6.6 — 2026-12-12

### Changed
- Fixed bug with bibkey for Fermi-LAT Collaboration.
- Fixed bug with KASCADE-Grande and Tibet ASγ collaboration name.


---
## 2.6.5 — 2026-08-14

### Changed
- `decodeTex` now unwraps `\ensuremath` into ordinary TeX math while parsing, so a title or keyword
  written as `\ensuremath{\beta}` is stored as `$\beta$`. The argument is read as a brace-balanced
  group (`\ensuremath{\frac{a}{b}}` → `$\frac{a}{b}$`) or, when unbraced, as the single macro token
  that follows (`\ensuremath\beta` → `$\beta$`). An empty argument is dropped instead of leaving an
  empty `$$`, nested occurrences and text already inside `$...$` only lose the wrapper, and an
  unterminated group is left exactly as written. Applies to every field, since all field values pass
  through `decodeTex` when a library is read.
- A brace group whose only content is the macro is dropped along with it, so the ADS-style
  `{\ensuremath{\beta}}` gives `$\beta$` rather than leaving `{$\beta$}` in the stored field. Repeated
  wrapping (`{{\ensuremath{\beta}}}`) and whitespace inside the group are handled the same way. Groups
  holding anything besides the macro keep their braces (`{\ensuremath{\beta} Pic}` →
  `{$\beta$ Pic}`), so the capitalisation protection BibTeX relies on is never silently removed.
- Both of the above apply to `zettel paste --library <file.json>`: pasted BibTeX passes through
  `decodeTex` on the way in, so a JSON library never receives `\ensuremath`. This keeps the direction
  already set in 2.6.4 — BibTeX carries TeX escapes, JSON and YAML carry plain UTF-8 with maths as
  `$...$`.
- Note that this is deliberately not round-trip preserving: `\ensuremath{\beta}` read from a `.bib`
  is written back out as `$\beta$`. Both render identically in LaTeX.
- Support ".jsonl" files.

---
## 2.6.4 — 2026-07-01

### Added
- Single-reference extraction helpers in `tools/` are now wired into the CLI so exact-key operations
  no longer parse the whole library. `tools/extractEntry KEY FILE` pulls one entry out of a `.bib`
  (perl), `.json` (`jq`), or `.yaml`/`.yml` (`yq`) file by exact citation key; the Julia side wraps
  them in `extractEntryWithTool` / `extractRawEntry` (`src/extract.jl`).
- `ZETTEL_TOOLS_DIR` environment variable to point at the `tools/` directory when the package is
  relocated or run from a compiled binary. Defaults to `tools/` next to the package source.

### Changed
- `--query <bibkey>` for `.bib` and `.yaml`/`.yml` libraries now extracts and parses **only** the
  requested entry via `tools/extractEntry`, instead of building every entry in the file. For BibTeX
  this avoids pybtex interop over the whole library; the in-process balanced-delimiter scan remains
  as an authoritative fallback (it also covers paren-delimited entries the extractor skips). JSON
  queries keep their existing in-process fast path. Results are unchanged.
- `zettel bbl <bbl> <master.bib> <out>` (`writeBibFromBbl`) now reads a BibTeX master once and parses
  **only** the cited entries in a single pass, rather than parsing the entire master library. JSON and
  YAML masters keep the cheap full-load. Output, citation order, and the missing-key report are
  unchanged.
- Every tool-backed path degrades gracefully: a missing interpreter (`perl`/`jq`/`yq`), a missing
  script, or unexpected output falls back to the validated full-load path, so behaviour is never worse
  than before.

### Fixed
- `tools/extractYamlEntry.sh` never matched a key: the `$1` in `select(.key == "$1")` was single-quoted
  and passed literally to `yq`. It now passes the key through the environment and uses `strenv`.
- The `tools/extractEntry` dispatcher and its helper scripts are now marked executable.

### Changed
- Encoding direction is now explicit: BibTeX uses TeX escapes, while JSON and YAML use plain UTF-8.
  The ampersand follows this rule — `\&` in BibTeX decodes to `&` in JSON/YAML, and `&` re-encodes to
  `\&` on BibTeX output — so journals such as `A&A` and `&` inside URLs/links round-trip losslessly.
- `decodeTex` no longer breaks down when grouping braces or whitespace surround a macro:
  `{{\'a}}` and `{ \'a }` decode to `á`, and no-argument letter macros decode regardless of a trailing
  `{}` or wrapping braces (`\l`, `\l{}`, `{\l}` → `ł`; likewise `\ss`, `\ae`, …). Journal macros
  such as `\aap`/`\apj` are left intact for later expansion.
- Long-running operations (parsing/building/writing libraries, `.bbl` extraction) now show a single
  `ProgressMeter` progress bar that updates in place, instead of repeating the same log line. The
  `reportTotal`/`reportProgress` helpers wrap a `ProgressMeter.Progress` object.
- `paste` help now documents that `--library <file.json>` inserts a pasted BibTeX entry into a
  `.json`/`.yaml` library, converting it to the library's format on the way in.
  - Removed `conversions.jl` and the six thin wrapper functions it exported
  (`bibtexToJson`, `jsonToBibtex`, `bibtexToYaml`, `yamlToBibtex`, `yamlToJson`,
  `jsonToYaml`). All callers (tests, examples, docs, precompile script) now call
  `convertBibliography(input, output, FromFormat(), ToFormat())` directly.
- `encoding.jl`: removed ~110 explicit per-letter accent entries from `tex2utf8` (acute,
  grave, circumflex, diaeresis, tilde, macron, caron, breve, double-acute, ogonek, dot-above,
  cedilla). Those entries exactly duplicated what the generic combining-mark engine
  (`_decodeAccentMacro` / `_encodeAccentFallback`) already computes, so all accented letters
  now route through that engine in both directions. The table retains only the non-derivable
  entries: no-argument letter macros/ligatures (`\ss`, `\l`, `\ae`, …), `\textasciitilde`,
  and punctuation. Removed the separate dotless-i/j pass in `decodeTex` (already covered by
  the no-arg macro loop). File shrinks from 375 → 266 lines; all 351 encoding tests pass.
- Split `src/cli.jl` (1,220 lines) into focused subfiles under a new `src/cli/` directory.
  `cli.jl` is now just six `include` lines:
  - `cli/usage.jl` — `usageCLI` help text
  - `cli/dispatch.jl` — `zettelCLI` entry point and argument dispatch, `isPossibleDoiInvocation`
  - `cli/commands.jl` — all `run*CLI` subcommand handlers (doi, query, bbl, convert, paste, libupdate, aux)
  - `cli/render.jl` — entry rendering for stdout (`renderDoiEntry`, `renderQueriedEntry`, `renderPastedEntry`, and query helpers)
  - `cli/libraryMutation.jl` — `addEntriesToLibrary` and the JSON text-splice helpers
  - `cli/terminal.jl` — interactive TTY prompts (`chooseKeyFromTty`, `acceptFileKeyFromTty`)

### Additions
- `externalauthor` and `collaborationauthor` are now treated like `author`/`collaboration`: they hold a
  list/vector in JSON/YAML and the internal `… and …` form in BibTeX.
- Added `ProgressMeter` as a dependency (the 2.6.2 changelog mentioned it, but it had not actually been
  added or wired up).


---
## 2.6.2 — 2026-06-30

### Performance

- `--query`: exact-key lookup on JSON libraries now scans for the requested key and builds
  only the matching entry instead of materialising the whole library. It now uses Julia's
  regex for the citation key. On a 5,000-entry synthetic bibtex file, querying one key 
  dropped from ~1,120 ms → ~0.9 ms (≈1,260× faster), returning a byte-identical entry.
  library the lookup drops from ~0.3 s to ~0.01 s (~26× faster). YAML and BibTeX libraries
  keep the full-load path.
- `decodeTex`: precompute sorted TeX key list once (`_tex2utf8SortedKeys`) instead of re-sorting on every call.
- `encodeTex`: reference the module constant `utf8ToTex` directly, dropping the per-call `isdefined`/`getfield` fallback.
- `orderFields!`: precompute lowercased default field order (`_preferredFieldOrderLower`); skip reallocation when the default order is used.
- BibTeX name parsing: one Python round-trip per person (`str(person)`) instead of five attribute accesses.

### Changed
- `utf8ToTex` was never bound (a `return` inside its top-level `begin` block); the dropped `encodeTex` guard had been masking this. Replaced `return d` with `d`.
- BibTeX accent macros requiring braces (e.g. `\v{S}` → Š) were mangled because the name helper stripped grouping braces; now uses `str(person)`, which preserves them, via `parseBibtexPerson`.
- Display status of tasks during long operations.

### Additions
- Added `examples/runAll` to run all examples at once.


---
## 2.6.1 — 2026-06-29

### Performance

- `--query`: exact-key lookup on JSON libraries now scans for the requested key and builds
  only the matching entry instead of materialising the whole library. It now uses Julia's
  regex for the citation key. On a 5,000-entry synthetic bibtex file, querying one key 
  dropped from ~1,120 ms → ~0.9 ms (≈1,260× faster), returning a byte-identical entry.
  library the lookup drops from ~0.3 s to ~0.01 s (~26× faster). YAML and BibTeX libraries
  keep the full-load path.

---
## 2.6.0 — 2026-06-22

### Performance

- `libupdate`: duplicate detection now skips the expensive per-entry similarity scoring
  (title Levenshtein distance and Unicode normalisation) for any entry whose year cannot
  match the pasted entry. A duplicate is only ever reported on an exact, non-empty year
  match, so the result is unchanged. On a 20k-entry library the duplicate scan drops from
  ~3.6 s to ~0.1 s (~33× faster, ~35× fewer allocations).
- `--query`: exact-key lookup on JSON libraries now scans for the requested key and builds
  only the matching entry instead of materialising the whole library. On a 20k-entry JSON
  library the lookup drops from ~0.3 s to ~0.01 s (~26× faster). YAML and BibTeX libraries
  keep the full-load path.
- `paste`/`libupdate`: sort the library in place (`sort!`) before saving instead of
  allocating a sorted copy.

### Added

- `findEntryByKey(filename, key)`: exact citation-key lookup that uses the JSON fast path
  where available and falls back to a full load for YAML/BibTeX libraries.

### Changed

- CLI routing: the `bbl` subcommand only uses the BibTeX/Python interpreter fallback when a
  `.bib` file is actually involved; `.bib`-free conversions (e.g. JSON → YAML) now run on the
  fast compiled path.
- Expanded the CLI precompile workload to exercise `--query`, the `bbl` subcommand, and the
  library-mutating `paste --library` / `libupdate` paths.


---
## 2.5.1 — 2026-06-17

### Changed

- Add tool to convert a .bbl file to .bib.
- Improve documentation.



