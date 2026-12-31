@doc """
	Zettel

Read, write, and edit bibliographies in BibTeX, JSON, JSON Lines, and YAML.
The package holds the data types and the files; the Rust library `libzettel` does the rest.
"""
module Zettel

using Artifacts
using Downloads
using JSON3
using Libdl
using OrderedCollections


include("common.jl")
include("exceptions.jl")
include("formats.jl")
include("entry.jl")
include("person.jl")
include("library.jl")
include("bindings.jl")
include("serialisation.jl")
include("inputOutput.jl")
include("operations.jl")
include("latex.jl")
include("dataSources.jl")


end
