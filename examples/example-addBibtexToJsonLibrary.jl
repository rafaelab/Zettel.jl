# Add one BibTeX entry, read from standard input, to a JSON library, under a generated key.
# The input ends at its end or at a line with only `;;`.
# Run from the root of the repository: julia --project=. examples/example-addBibtexToJsonLibrary.jl [library.json [fileDirectory]] < entry.bib
# Without arguments, a copy of the sample library in `examples/tmp/` is used.

using Zettel


const sissaJournals = ("Journal of Cosmology and Astroparticle Physics", "Journal of High Energy Physics")


function readPastedText(io::IO)
	lines = Iterators.takewhile(line -> strip(line) ≠ ";;", eachline(io))
	return join(lines, "\n")
end


# the journals of SISSA give the volume as the number
function fixSissaVolume!(entry::ZettelEntry)
	if getJournal(entry) ∈ sissaJournals && hasField(entry, "number")
		entry.fields["volume"] = entry.fields["number"]
	end
	return entry
end


# look for `files/<first letter>/<key>.pdf` (or `.djvu`)
function attachFile!(entry::ZettelEntry, fileDirectory::AbstractString)
	for (extension, kind) ∈ (("pdf", "PDF"), ("djvu", "djvu"))
		path = joinpath("files", string(first(entry.key)), "$(entry.key).$(extension)")
		if isfile(joinpath(fileDirectory, path))
			entry.fields["file"] = ":$(path):$(kind)"
			return entry
		end
	end
	return entry
end


function addEntry!(library::ZettelLibrary, text::AbstractString, fileDirectory::AbstractString)
	pasted = entryFromString(text, BibtexFormat())
	tidy = normaliseLibrary(ZettelLibrary([pasted]))
	named = generateKeys(tidy; scope = :all, reserved = collect(keys(library))).library
	entry = first(named)
	haskey(library, entry.key) && throw(ArgumentError("The key $(entry.key) is already in the library."))

	candidates = ZettelLibrary([collect(values(library)); entry])
	for group ∈ findDuplicates(candidates)
		entry.key ∈ group.keys && throw(ArgumentError("The entry seems to be in the library already: $(join(group.keys, ", "))."))
	end

	fixSissaVolume!(entry)
	attachFile!(entry, fileDirectory)
	push!(library, entry)
	return entry.key
end


function main(arguments::Vector{String})
	if isempty(arguments)
		libraryPath = joinpath(@__DIR__, "tmp", "library.json")
		mkpath(dirname(libraryPath))
		cp(joinpath(@__DIR__, "data", "references.json"), libraryPath; force = true)
	else
		libraryPath = arguments[1]
	end
	fileDirectory = length(arguments) ≥ 2 ? arguments[2] : dirname(libraryPath)

	library = loadLibrary(libraryPath)
	key = addEntry!(library, readPastedText(stdin), fileDirectory)
	saveLibrary(library, libraryPath)
	println("Added $(key) to $(libraryPath).")

	return nothing
end


main(ARGS)
