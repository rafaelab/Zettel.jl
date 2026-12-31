# Load the sample library, convert it, and search it.
# Run from the root of the repository: julia --project=. examples/example-convert.jl

using Zettel


const sampleLibrary = joinpath(@__DIR__, "data", "references.bib")
const outputDirectory = joinpath(@__DIR__, "tmp")

mkpath(outputDirectory)
jsonPath = joinpath(outputDirectory, "references.json")
yamlPath = joinpath(outputDirectory, "references.yml")
bibPath = joinpath(outputDirectory, "references.bib")

convertBibliography(sampleLibrary, jsonPath)
convertBibliography(jsonPath, yamlPath)
convertBibliography(yamlPath, bibPath)
println("Converted to $(jsonPath), $(yamlPath), and $(bibPath).")

library = loadLibrary(bibPath)
for entry ∈ searchEntries(library; text = "einstein")
	println(entry.key, ": ", getTitle(entry))
end


# ----------------------------------------------------------------------------------------------- #
