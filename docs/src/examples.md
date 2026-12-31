# Examples

The blocks on this page are one session: run them in order, in an empty directory.

## Load and save

```julia
using Zettel

write("works.bib", """
@article{Einstein:1905,
	author = {Albert Einstein},
	title = {Zur Elektrodynamik bewegter Körper},
	journal = {Annalen der Physik},
	month = jan,
	year = {1905},
	volume = {322},
	pages = {891--921},
	doi = {10.1002/andp.19053221004}
}

@article{friedmann1922a,
	author = {Friedmann, A.},
	title = {Über die Krümmung des Raumes},
	journal = {Zeitschrift für Physik},
	year = {1922},
	volume = {10},
	pages = {377--386},
	doi = {10.1007/BF01332580}
}
""")

lib = loadLibrary("works.bib")
saveLibrary(lib, "works.yml")
print(read("works.yml", String))
```

```text
- key: "Einstein:1905"
  type: "article"
  fields:
    author:
    - "Einstein, Albert"
    title: "Zur Elektrodynamik bewegter Körper"
    journal: "Annalen der Physik"
    month: "jan"
    year: "1905"
    volume: "322"
    pages: "891–921"
    doi: "10.1002/andp.19053221004"
- key: "friedmann1922a"
  type: "article"
  fields:
    author:
    - "Friedmann, A."
    title: "Über die Krümmung des Raumes"
    journal: "Zeitschrift für Physik"
    year: "1922"
    volume: "10"
    pages: "377–386"
    doi: "10.1007/BF01332580"
```

[`readBibliography`](@ref) and [`writeBibliography`](@ref) do the same with the format given explicitly, and [`readEntry`](@ref) reads a file that holds exactly one entry.
To read one entry out of a large file, use [`findEntryByKey`](@ref).

```julia
println(findEntryByKey("works.yml", "friedmann1922a"))
```

```text
ZettelEntry [article] friedmann1922a
  title: Über die Krümmung des Raumes
  author: Friedmann, A.
  year: 1922
```

## Convert

[`convertBibliography`](@ref) converts the file itself, so that what a library cannot hold survives where the new format can hold it.
The formats follow from the extensions.

```julia
convertBibliography("works.bib", "works.jsonl")
print(read("works.jsonl", String))
```

```text
{"key":"Einstein:1905","type":"article","fields":{"author":["Einstein, Albert"],"title":"Zur Elektrodynamik bewegter Körper","journal":"Annalen der Physik","month":"jan","year":"1905","volume":"322","pages":"891–921","doi":"10.1002/andp.19053221004"}}
{"key":"friedmann1922a","type":"article","fields":{"author":["Friedmann, A."],"title":"Über die Krümmung des Raumes","journal":"Zeitschrift für Physik","year":"1922","volume":"10","pages":"377–386","doi":"10.1007/BF01332580"}}
```

Conversion is strict: if information would be lost, it fails, unless `allowLoss` accepts the loss.

```julia
write("preamble.bib", "@preamble{\"A preamble\"}\n@misc{a, year = 1905}\n")

try
	convertBibliography("preamble.bib", "preamble.json")
catch exception
	showerror(stdout, exception)
end
println()
convertBibliography("preamble.bib", "preamble.json"; allowLoss = ["convert.lossPreambles"])
```

```text
ErrorZettelOperation: the operation "render" failed with status 3.
  convert.lossPreambles: Zettel.jl files cannot hold `@preamble`
┌ Warning: The bibliography was processed with remarks:
│ convert.lossPreambles: Zettel.jl files cannot hold `@preamble`
└ @ Zettel …/src/bindings.jl:331
```

## Search and sort

Case and diacritics are ignored unless `caseSensitive = true`.

```julia
println(getKey.(searchEntries(lib; text = "krummung")))
println(getKey.(filterByField(lib, "author", "Albert Einstein"; exact = true)))
println(getKey.(searchEntries(lib; entryType = "book")))
println(collect(keys(sort(lib; by = "year", rev = true))))
```

```text
["friedmann1922a"]
["Einstein:1905"]
String[]
["friedmann1922a", "Einstein:1905"]
```

## Validate and normalise

[`validateLibrary`](@ref) takes a library or a file name.
Warnings alone leave it valid.

```julia
valid, diagnostics = validateLibrary(ZettelLibrary([ZettelEntry("incomplete", "article")]))
println(valid)
foreach(println, diagnostics)
```

```text
true
validate.missingField: required field author is absent (entry "incomplete")
validate.missingField: required field title is absent (entry "incomplete")
validate.missingField: required field journal or journaltitle is absent (entry "incomplete")
validate.missingField: required field year or date is absent (entry "incomplete")
```

[`normaliseLibrary`](@ref) returns a tidied copy: by default, journal macros are expanded, months are written as numbers, and the fields are put in the usual order.

```julia
tidy = normaliseLibrary(lib)
println(getField(lib["Einstein:1905"], "month"), " -> ", getField(tidy["Einstein:1905"], "month"))
```

```text
jan -> 01
```

## Merge and remove duplicates

[`mergeLibraries`](@ref) compares keys; [`findDuplicates`](@ref) and [`deduplicateLibrary`](@ref) compare the works.

```julia
colleague = parseBibliography(BibtexFormat(), """
@article{einstein-sr,
	author = {Einstein, A.},
	title = {Zur Elektrodynamik bewegter Körper},
	year = {1905},
	doi = {10.1002/andp.19053221004}
}
""")

both = mergeLibraries(lib, colleague).library
println(findDuplicates(both))

result = deduplicateLibrary(both; policy = :keepFirst)
println(collect(keys(result.library)))
println(result.renamed)
```

```text
[(keys = ["Einstein:1905", "einstein-sr"], reasons = [:doi])]
["Einstein:1905", "friedmann1922a"]
["einstein-sr" => "Einstein:1905"]
```

The match is a judgement from the data, so look at `result.removed` before you save.

## Citation keys

[`generateKeys`](@ref) makes keys such as `einstein1905a`, and reports what changed, so that you can update your `.tex` files.

```julia
keyed, renamed = generateKeys(lib)
println(renamed)
```

```text
["Einstein:1905" => "einstein1905a"]
```

## LaTeX

Given the `.aux` file of a document, [`writeBblFromAux`](@ref) writes its `.bbl`, in place of BibTeX.
Here the `.aux` file is written by hand; normally, LaTeX writes it.
Without `libraryFiles`, the names in `\bibdata` are looked for next to the `.aux` file.

```julia
write("paper.aux", """
\\citation{friedmann1922a}
\\citation{Einstein:1905}
\\bibstyle{unsrt}
\\bibdata{works}
""")

result = writeBblFromAux("paper.aux"; libraryFiles = ["works.bib"])
print(read(result.outputPath, String))
```

```text
\begin{thebibliography}{2}

\bibitem{friedmann1922a}
Friedmann, A.. \"Uber die Kr\"ummung des Raumes. \emph{Zeitschrift f\"ur Physik}, 10:377--386, 1922.

\bibitem{Einstein:1905}
Einstein, Albert. Zur Elektrodynamik bewegter K\"orper. \emph{Annalen der Physik}, 322:891--921, 1905.

\end{thebibliography}
```

The reverse direction, from a `.bbl` to a library with only the cited works, is [`writeBibFromBbl`](@ref).

```julia
println(writeBibFromBbl("paper.bbl", "works.bib", "cited.bib"))
```

```text
(present = ["friedmann1922a", "Einstein:1905"], absent = String[])
```

## Fetch a DOI

This needs the network, and is not run here.

```julia
# needs the network
article = fetchFromDoiSource("10.1038/nphys1170")
dataset = fetchFromDoiSource("10.5281/zenodo.25144429", DataCiteSource())
```

The default source is Crossref.
No e-mail address is sent; `userAgent` and `plusToken` are optional keywords (see [`fetchFromDoiSource`](@ref)).
The data are as registered, so read them before you rely on them, and give the entry a uniform key with [`generateKeys`](@ref) before you add it to a library.
