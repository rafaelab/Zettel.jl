# Zettel.jl

`Zettel.jl` reads, writes, and edits bibliographies in BibTeX, JSON, JSON Lines, and YAML.
The bibliographic work (parsing, writing, names, keys, searching, sorting, LaTeX files) is done by the Rust library `libzettel` of [zettel](https://github.com/rafaelab/zettel).
The package provides the Julia types that hold the data, reads and writes the files, and calls the library.

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/rafaelab/Zettel.jl")
```

You need Julia 1.12.
`Pkg` downloads the compiled library for macOS and Linux (x86-64 and ARM64, with glibc on Linux) or Windows (x86-64); neither Rust nor Python is needed.
On other systems, build the library and point to it, as described in [Development](development.md).

## First steps

A library ([`ZettelLibrary`](@ref)) is an ordered collection of entries ([`ZettelEntry`](@ref)), indexed by their citation keys.
An entry has a key, a type, and fields, all of them strings.

```julia
using Zettel

lib = parseBibliography(BibtexFormat(), """
@article{einstein1905a,
	author = {Albert Einstein},
	title = {Zur Elektrodynamik bewegter Körper},
	journal = {Annalen der Physik},
	year = {1905}
}
""")

entry = lib["einstein1905a"]
println(entry.entryType, ", ", getYear(entry))
println(getAuthors(entry))
println(getPersons(entry))
```

```text
article, 1905
Einstein, Albert
PersonName[PersonName("Albert", "", "Einstein", "")]
```

Entries can also be made by hand, and a library can be extended.

```julia
using OrderedCollections

friedmann = ZettelEntry("friedmann1922a", "article", OrderedDict("author" => "Friedmann, A.", "title" => "Über die Krümmung des Raumes", "year" => "1922"))
push!(lib, friedmann)

println(collect(keys(lib)))
print(entryToString(friedmann, BibtexFormat()))
```

```text
["einstein1905a", "friedmann1922a"]
@article{friedmann1922a,
	author = {Friedmann, A.},
	title = {\"Uber die Kr{\"u}mmung des Raumes},
	year = {1922}
}
```

## Messages and errors

The library explains what it could not do, or what it left out, with a [`Diagnostic`](@ref).
After a success, a single warning lists the remarks.
A failure throws an [`ErrorZettelOperation`](@ref), which holds all of them.

```julia
try
	parseBibliography(BibtexFormat(), "@misc{a, year = 1905} @misc{a, year = 1915}")
catch exception
	showerror(stdout, exception)
end
```

```text
ErrorZettelOperation: the operation "parse" failed with status 3.
  convert.duplicateKey: the key "a" is repeated: Zettel.jl rejects such a file (entry "a")
```

Here, the keyword `policy` of [`parseBibliography`](@ref) says what to do with repeated keys: `policy = :rename` keeps both entries.

## Formats

| Format | Type | Extensions |
| --- | --- | --- |
| BibTeX | [`BibtexFormat`](@ref) | `.bib`, `.bibtex` |
| JSON | [`JsonFormat`](@ref) | `.json` |
| JSON Lines | [`JsonLinesFormat`](@ref) | `.jsonl` |
| YAML | [`YamlFormat`](@ref) | `.yaml`, `.yml` |

JSON, JSON Lines, and YAML are written by default as a list of entries with the keys `key`, `type`, and `fields`, in which `author` and other fields of names are lists.
This is the layout of Zettel.jl 2.x (`profile = :zettelJl2`).
With `profile = :version1` you get the document of the Rust library, with structured names; see [its description](https://github.com/rafaelab/zettel/blob/main/docs/book/src/reference/files.md).

## Where to go next

- [Examples](examples.md), one for each task
- [Migration from 2.x](migration.md)
- [API reference](api.md)
