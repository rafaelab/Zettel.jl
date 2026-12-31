export
	ZettelLibrary


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	ZettelLibrary

A collection of [`ZettelEntry`](@ref) objects, indexed by their citation keys.

# Fields
- `entries` [`OrderedDict{String, ZettelEntry}`]: ordered mapping of citation keys to entries

# Constructors
- `ZettelLibrary()`: an empty library
- `ZettelLibrary(entries::Vector{ZettelEntry})`: a library with the given entries, in this order; repeated keys throw an `ArgumentError`
"""
struct ZettelLibrary
	entries::OrderedDict{String, ZettelEntry}
end


ZettelLibrary() = ZettelLibrary(OrderedDict{String, ZettelEntry}())

ZettelLibrary(entries::Vector{ZettelEntry}) = begin
	d = OrderedDict{String, ZettelEntry}()
	for entry ∈ entries
		haskey(d, entry.key) && throw(ArgumentError("The keys of a library must be unique, but \"$(entry.key)\" is repeated."))
		d[entry.key] = entry
	end
	return ZettelLibrary(d)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	length(lib)

Return the number of entries in a `ZettelLibrary`.
"""
@inline Base.length(lib::ZettelLibrary) = length(lib.entries)


Base.eltype(::Type{ZettelLibrary}) = ZettelEntry


@doc """
	keys(lib)

Return the citation keys stored in a `ZettelLibrary`.
"""
@inline Base.keys(lib::ZettelLibrary) = keys(lib.entries)


@doc """
	values(lib)

Return all [`ZettelEntry`](@ref) objects stored in a `ZettelLibrary`.
"""
@inline Base.values(lib::ZettelLibrary) = values(lib.entries)


@doc """
	getindex(lib, key)

Return the [`ZettelEntry`](@ref) with the given citation key.
"""
@inline Base.getindex(lib::ZettelLibrary, key::AbstractString) = lib.entries[key]


@doc """
	haskey(lib, key)

Return `true` if the library contains an entry with the given citation key.
"""
@inline Base.haskey(lib::ZettelLibrary, key::AbstractString) = haskey(lib.entries, key)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	push!(lib, entry)

Insert a [`ZettelEntry`](@ref) into the library. 
If an entry with the same key already exists it is overwritten.
"""
function Base.push!(lib::ZettelLibrary, entry::ZettelEntry)
	lib.entries[entry.key] = entry
	return lib
end


@doc """
	pop!(lib, key)

Remove and return the [`ZettelEntry`](@ref) with the given citation key.
"""
Base.pop!(lib::ZettelLibrary, key::AbstractString) = pop!(lib.entries, key)



@doc """
	iterate(lib[, state])

Iterate over the entries in a `ZettelLibrary`.
"""
Base.iterate(lib::ZettelLibrary) = iterate(values(lib.entries))
Base.iterate(lib::ZettelLibrary, state) = iterate(values(lib.entries), state)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	show(io, lib)

Print a brief summary of a `ZettelLibrary`.
"""
Base.show(io::IO, lib::ZettelLibrary) = begin
	print(io, "ZettelLibrary containing $(length(lib)) entries.\n")
end


# ----------------------------------------------------------------------------------------------- #
