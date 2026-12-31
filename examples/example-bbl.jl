# Write a `.bbl` file from an `.aux` file, and a library with only the cited entries from a `.bbl` file.
# Run from the root of the repository: julia --project=. examples/example-bbl.jl

using Zettel


const masterLibrary = joinpath(@__DIR__, "data", "references.bib")
const sampleBbl = joinpath(@__DIR__, "data", "sample.bbl")
const outputDirectory = joinpath(@__DIR__, "tmp")

mkpath(outputDirectory)

# normally written by LaTeX
auxPath = joinpath(outputDirectory, "paper.aux")
write(auxPath, "\\citation{einstein1905a}\n\\citation{friedmann1922a}\n\\bibstyle{unsrt}\n")

written = writeBblFromAux(auxPath; libraryFiles = [masterLibrary])
println("Wrote $(length(written.usedKeys)) entries to $(written.outputPath).")

citedPath = joinpath(outputDirectory, "cited.bib")
cited = writeBibFromBbl(sampleBbl, masterLibrary, citedPath)
println("Extracted $(length(cited.present)) entries to $(citedPath).")
isempty(cited.absent) || println("Missing keys: ", join(cited.absent, ", "))
