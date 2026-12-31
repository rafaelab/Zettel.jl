using Test
using Zettel
using JSON3
using OrderedCollections


# ----------------------------------------------------------------------------------------------- #
#
# entries have no `==`: they are compared field by field, and the order of the fields counts
function isSameEntry(a::ZettelEntry, b::ZettelEntry)
	return a.key == b.key && a.entryType == b.entryType && collect(pairs(a.fields)) == collect(pairs(b.fields))
end


function isSameLibrary(a::ZettelLibrary, b::ZettelLibrary)
	return collect(keys(a)) == collect(keys(b)) && all(key -> isSameEntry(a[key], b[key]), keys(a))
end


# ----------------------------------------------------------------------------------------------- #
#
function buildSampleArticle()
	fields = OrderedDict{String, String}(
		"author" => "Einstein, A.",
		"title" => "Zur Elektrodynamik bewegter Körper",
		"journal" => "Annalen der Physik",
		"year" => "1905",
		"volume" => "322",
		"number" => "10",
		"pages" => "891-921",
		"doi" => "10.1002/andp.19053221004",
	)
	return ZettelEntry("Einstein1905", "article", fields)
end


function buildSampleBook()
	fields = OrderedDict{String, String}(
		"author" => "Misner, Charles W. and Thorne, Kip S. and Wheeler, John A.",
		"title" => "Gravitation",
		"publisher" => "W. H. Freeman",
		"year" => "1973",
		"isbn" => "978-0-7167-0344-0",
	)
	return ZettelEntry("Misner1973", "book", fields)
end


# ----------------------------------------------------------------------------------------------- #
#
include("types.jl")
include("bindings.jl")
include("inputOutput.jl")
include("fidelity.jl")
include("operations.jl")
include("latex.jl")
include("dataSources.jl")


# ----------------------------------------------------------------------------------------------- #
