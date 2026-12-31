# Zettel.jl

[![CI](https://github.com/rafaelab/Zettel.jl/actions/workflows/ci.yml/badge.svg)](https://github.com/rafaelab/Zettel.jl/actions/workflows/ci.yml)
[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://rafaelab.github.io/Zettel.jl/dev/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![codecov](https://codecov.io/gh/rafaelab/Zettel.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/rafaelab/Zettel.jl)

`Zettel.jl` reads, writes, and edits bibliographies in BibTeX, JSON, JSON Lines, and YAML.
It is a Julia interface to the Rust library of [zettel](https://github.com/rafaelab/zettel): the package holds the data types and the files, and Rust does the parsing, writing, searching, sorting, and the rest.

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/rafaelab/Zettel.jl")
```

You need Julia 1.12, and neither Rust nor Python: `Pkg` downloads the compiled library for macOS and Linux (x86-64 and ARM64) or Windows (x86-64).

## Example

```julia
using Zettel

write("refs.bib", """
@article{einstein1905a,
	author = {Albert Einstein},
	title = {Zur Elektrodynamik bewegter Körper},
	journal = {Annalen der Physik},
	year = {1905}
}
""")

lib = loadLibrary("refs.bib")
for entry ∈ searchEntries(lib; text = "korper")
	println(entry.key, ": ", getTitle(entry))
end

saveLibrary(lib, "refs.json")
```

```text
einstein1905a: Zur Elektrodynamik bewegter Körper
```

## The command line

Zettel.jl 3.0 has no command line.
It is now the `zettel` program of the [Rust repository](https://github.com/rafaelab/zettel).
If you have scripts written for Zettel.jl 2.x, see the [migration guide](https://rafaelab.github.io/Zettel.jl/dev/migration/).

## Documentation

The [documentation](https://rafaelab.github.io/Zettel.jl/dev/) has first steps, one example per task, the migration guide, and the reference.
Runnable scripts are in `examples/`.

## License

MIT © rafaelab
