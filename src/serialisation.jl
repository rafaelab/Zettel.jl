# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_nativeOutput

Output options with which the Rust library writes what [`_decodeEntries`](@ref) reads.
The native types hold no macros, preambles, or comments: the losses are allowed, and appear among the diagnostics.
"""
const _nativeOutput = (format = "json", profile = "zettelJl2", macros = "expand", allowLoss = "all")


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_encodeEntries(entries)

Write entries as a JSON list that the Rust library reads as [`JsonFormat`](@ref).
Lists of names are sent as one string, which Rust splits.

# Input
- `entries` [`ZettelLibrary`, `AbstractVector{ZettelEntry}`]: the entries

# Output
- `String`
"""
function _encodeEntries(entries)
	return JSON3.write([(key = entry.key, type = entry.entryType, fields = entry.fields) for entry ∈ entries])
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_decodeEntries(text)

Read the entries that the Rust library wrote with [`_nativeOutput`](@ref).

# Output
- `Vector{ZettelEntry}`
"""
function _decodeEntries(text::String)
	entries = ZettelEntry[]
	for record ∈ _readJson(text)
		push!(entries, ZettelEntry(record))
	end
	return entries
end


# ----------------------------------------------------------------------------------------------- #
