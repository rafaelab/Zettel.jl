export
	ZettelEntry,
	entryToDict,
	hasField,
	getKey,
	getType,
	getAllFields,
	getField,
	getAuthors,
	getTitle,
	getBookTitle,
	getBooktitle,
	getYear,
	getJournal,
	getDOI,
	getDoi,
	getURL,
	getUrl,
	getVolume,
	getNumber,
	getPages,
	getAbstract,
	getPublisher,
	getISBN,
	getIsbn


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	ZettelEntry

A single bibliographic entry stored as:
* a key;
* an entry type (e.g. `"article"`);
* an ordered dictionary of BibTeX-compatible field names to their string values.

# Fields
- `key` [`String`]: unique citation key (e.g. `"Einstein1905"`)
- `entryType` [`String`]: BibTeX entry type (e.g. `"article"`, `"book"`); the constructors keep it as given
- `fields` [`OrderedDict{String, String}`]: ordered mapping of field names, in lower case, to values

# Constructors
- `ZettelEntry(key, entryType[, fields])`: copies `fields` and lowers their names; the values and their order are kept as given
- `ZettelEntry(d::AbstractDict)`: from a dictionary with `"key"`, `"type"`, and `"fields"`, given as strings or symbols; a list, such as one of names, is joined with ` and `

# Exceptions
- `ArgumentError` if two field names are equal in lower case, if a value is not text, or if the dictionary does not have the shape above
"""
struct ZettelEntry
	key::String
	entryType::String
	fields::OrderedDict{String, String}

	function ZettelEntry(key::String, entryType::String, fields::OrderedDict{String, String})
		return new(key, entryType, _lowerFieldNames(key, fields))
	end
end

ZettelEntry(key::AbstractString, entryType::AbstractString, fields::AbstractDict = OrderedDict{String, String}()) = begin
	textPairs = [_requireText(name, "field name") => _requireText(value, string(name)) for (name, value) ∈ fields]
	allunique(first, textPairs) || throw(ArgumentError("The field names of an entry must differ, but some are repeated in \"$(key)\": $(join(first.(textPairs), ", "))."))
	textFields = OrderedDict{String, String}(textPairs)
	return ZettelEntry(String(key), String(entryType), textFields)
end

ZettelEntry(d::AbstractDict) = begin
	hasKey = haskey(d, "key") || haskey(d, :key)
	hasType = haskey(d, "type") || haskey(d, :type)
	hasFields = haskey(d, "fields") || haskey(d, :fields)
	if ! (hasKey && hasType && hasFields)
		throw(ArgumentError("Invalid entry object: expected keys \"key\", \"type\", \"fields\"."))
	end

	keyRaw = haskey(d, "key") ? d["key"] : d[:key]
	typeRaw = haskey(d, "type") ? d["type"] : d[:type]
	fieldsRaw = haskey(d, "fields") ? d["fields"] : d[:fields]
	if ! (fieldsRaw isa AbstractDict)
		throw(ArgumentError("Invalid entry object: \"fields\" must be a dictionary."))
	end

	key = _requireText(keyRaw, "key")
	entryType = _requireText(typeRaw, "type")
	fields = OrderedDict{Any, String}()

	for (field, v) ∈ fieldsRaw
		if v isa AbstractVector
			parts = String[]
			for rawName ∈ v
				name = strip(_requireText(rawName, string(field)))
				if ! isempty(name)
					push!(parts, name)
				end
			end
			fields[field] = join(parts, " and ")
		else
			fields[field] = _requireText(v, string(field))
		end
	end

	return ZettelEntry(key, entryType, fields)
end


@doc """
	_requireText(value, name)

Return `value` as a `String`, or refuse it: numbers and `nothing` have no unique spelling in a bibliography.
"""
_requireText(value::Union{AbstractString, Symbol}, ::AbstractString) = String(value)
_requireText(value, name::AbstractString) = throw(ArgumentError("Invalid entry object: \"$(name)\" must be text, but it is $(repr(value))."))


@doc """
	_lowerFieldNames(key, fields)

Copy `fields` with their names in lower case, as the accessors expect them.
Names that would become equal are refused, for one of the values would be lost; `key` serves the message only.
"""
function _lowerFieldNames(key::String, fields::OrderedDict{String, String})
	lowered = OrderedDict{String, String}()
	for (field, value) ∈ fields
		name = lowercase(field)
		haskey(lowered, name) && throw(ArgumentError("The field names of an entry must differ in lower case, but \"$(name)\" is repeated in \"$(key)\"."))
		lowered[name] = value
	end
	return lowered
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	entryToDict(entry)

Convert a [`ZettelEntry`](@ref) to an `OrderedDict` in library-record format:
`{"key": ..., "type": ..., "fields": {...}}`.
"""
function entryToDict(entry::ZettelEntry)
	d = OrderedDict{String, Any}()
	d["key"] = entry.key
	d["type"] = entry.entryType
	d["fields"] = OrderedDict{String, String}(entry.fields)
	return d
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	intersect(entry1, entry2)

Return a `ZettelEntry` containing only the fields that appear in both entries.

# Input
- `entry1` [`ZettelEntry`]: left-hand entry
- `entry2` [`ZettelEntry`]: right-hand entry

# Output
- A `ZettelEntry` whose `key` and `entryType` come from `entry1`, and whose fields are the common field names present in both entries. 
When a field is shared, the value from `entry1` is preserved.
"""
function Base.intersect(entry1::ZettelEntry, entry2::ZettelEntry)
	fields = OrderedDict{String, String}()
	for (field, value) ∈ entry1.fields
		if haskey(entry2.fields, field)
			fields[field] = value
		end
	end
	return ZettelEntry(entry1.key, entry1.entryType, fields)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	union(entry1, entry2)

Return a `ZettelEntry` containing the fields from both entries.

# Input
- `entry1` [`ZettelEntry`]: left-hand entry
- `entry2` [`ZettelEntry`]: right-hand entry

# Output
- A `ZettelEntry` whose `key` and `entryType` come from `entry1`, and whose fields contain the combination of fields from both entries. 
When a field exists in both entries, the value from `entry2` overwrites the value from `entry1`.
"""
function Base.union(entry1::ZettelEntry, entry2::ZettelEntry)
	fields = OrderedDict{String, String}(entry1.fields)
	for (field, value) ∈ entry2.fields
		fields[field] = value
	end
	return ZettelEntry(entry1.key, entry1.entryType, fields)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	show(io, entry)

Print a human-readable summary of a `ZettelEntry`.
"""
function Base.show(io::IO, entry::ZettelEntry)
	s = "ZettelEntry [$(entry.entryType)] $(entry.key)\n"
	if haskey(entry.fields, "title")
		s *= "  title: $(entry.fields["title"])\n"
	end
	if haskey(entry.fields, "author")
		s *= "  author: $(entry.fields["author"])\n"
	end
	if haskey(entry.fields, "year")
		s *= "  year: $(entry.fields["year"])\n"
	end
	print(io, s)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	getKey(entry)

Return the citation key of a [`ZettelEntry`](@ref).
"""
@inline getKey(entry::ZettelEntry) = entry.key


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	getType(entry)

Return the BibTeX entry type string (e.g. `"article"`) of a [`ZettelEntry`](@ref).
"""
@inline getType(entry::ZettelEntry) = entry.entryType


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	getTitle(entry)

Return the title of a [`ZettelEntry`](@ref), or `""` if the `title` field is absent.
"""
@inline getTitle(entry::ZettelEntry) = getField(entry, "title")


@doc """
	getAuthors(entry)

Return the author string of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getAuthors(entry::ZettelEntry) = getField(entry, "author")


@doc """
	getYear(entry)

Return the year string of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getYear(entry::ZettelEntry) = getField(entry, "year")


@doc """
	getJournal(entry)

Return the journal name of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getJournal(entry::ZettelEntry) = getField(entry, "journal")


@doc """
	getBookTitle(entry)
	getBooktitle(entry)

Return the book title of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getBookTitle(entry::ZettelEntry) = getField(entry, "booktitle")
const getBooktitle = getBookTitle


@doc """
	getDOI(entry)
	getDoi(entry)

Return the DOI of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getDOI(entry::ZettelEntry) = getField(entry, "doi")
const getDoi = getDOI


@doc """
	getURL(entry)
	getUrl(entry)

Return the URL of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getURL(entry::ZettelEntry) = getField(entry, "url")
const getUrl = getURL


@doc """
	getVolume(entry)

Return the volume of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getVolume(entry::ZettelEntry) = getField(entry, "volume")


@doc """
	getNumber(entry)

Return the issue/number of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getNumber(entry::ZettelEntry) = getField(entry, "number")


@doc """
	getPages(entry)

Return the pages of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getPages(entry::ZettelEntry) = getField(entry, "pages")


@doc """
	getAbstract(entry)

Return the abstract of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getAbstract(entry::ZettelEntry) = getField(entry, "abstract")


@doc """
	getPublisher(entry)

Return the publisher of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getPublisher(entry::ZettelEntry) = getField(entry, "publisher")


@doc """
	getISBN(entry)
	getIsbn(entry)

Return the ISBN of a [`ZettelEntry`](@ref), or `""` if absent.
"""
@inline getISBN(entry::ZettelEntry) = getField(entry, "isbn")
const getIsbn = getISBN


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	hasField(entry, field)

Return `true` if `field` (case-insensitive) is present in the entry's fields.
"""
@inline hasField(entry::ZettelEntry, field::AbstractString) = haskey(entry.fields, lowercase(field))


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	getAllFields(entry)

Return the collection of field names present in the entry.
"""
@inline getAllFields(entry::ZettelEntry) = keys(entry.fields)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	getField(entry, field)

Return the value of `field` in the entry, or `""` if the field is absent.
"""
@inline getField(entry::ZettelEntry, field::AbstractString) = get(entry.fields, lowercase(field), "")


# ----------------------------------------------------------------------------------------------- #
