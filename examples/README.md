# Examples

Run the scripts from the root of the repository, with `julia --project=. examples/<script>.jl`.
They read `examples/data/` and write to `examples/tmp/`.

- `example-convert.jl`: convert the sample library between formats, and search it.
- `example-bbl.jl`: write a `.bbl` from an `.aux` file, and extract the cited entries of a `.bbl`.
- `example-addBibtexToJsonLibrary.jl`: add one BibTeX entry, read from standard input, to a JSON library.
