export
	findByKey,
	findEntryByKey,
	searchEntries,
	filterByField,
	validateLibrary,
	normaliseLibrary,
	mergeLibraries,
	deduplicateLibrary,
	findDuplicates,
	generateKeys,
	getPersons


###################################################################################################
#                                        finding one entry                                        #
###################################################################################################


@doc """
	findByKey(lib, key)

Return the [`ZettelEntry`](@ref) of `lib` with the citation key `key`, or `nothing` if there is none.
"""
@inline findByKey(lib::ZettelLibrary, key::AbstractString) = get(lib.entries, key, nothing)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	findEntryByKey(filename, key)
	findEntryByKey(format, filename, key)

Read the entry with the citation key `key` from a bibliography file, without building a [`ZettelLibrary`](@ref).
The key must be equal, including its case.

# Input
- `format` [`BibliographyFormat`]: format of the file (default: according to the extension of `filename`)
- `filename` [`AbstractString`]: path to the file
- `key` [`AbstractString`]: citation key

# Output
- [`ZettelEntry`](@ref), or `nothing` if no entry has the key

# Exceptions
- `ArgumentError` if there is no file `filename`, if it is not UTF-8, or if its extension is unknown
- [`ErrorZettelOperation`](@ref) if the file is malformed, or if several entries have the key
"""
function findEntryByKey(filename::AbstractString, key::AbstractString)
	return findEntryByKey(identifyBibliographyFormat(filename), filename, key)
end

function findEntryByKey(format::BibliographyFormat, filename::AbstractString, key::AbstractString)
	text = _readFile(filename)

	response = try
		_execute("get"; inputs = [(format, text)], options = (key = key, ), output = _nativeOutput)
	catch exception
		_isAbsentEntry(exception) || rethrow()
		return nothing
	end

	_reportDiagnostics(response.diagnostics)
	return only(_decodeEntries(response.output::String))
end


@doc """
	_isAbsentEntry(exception)

Whether `exception` says that the operation `get` found no entry, as opposed to any other failure.
"""
_isAbsentEntry(exception) = false
_isAbsentEntry(exception::ErrorZettelOperation) = any(diagnostic -> diagnostic.code == "get.notFound", exception.diagnostics)


###################################################################################################
#                                            searching                                            #
###################################################################################################


@doc """
	searchEntries(lib; text, field, entryType, exact, caseSensitive)

Return the entries of `lib` that contain `text`, in the order of the library.
Unless `caseSensitive` is set, case and diacritics are ignored (`"muller"` finds `Müller`); TeX accents and braces are always ignored.
A person is found as `Family, Given` and as `Given Family`.

# Input
- `lib` [`ZettelLibrary`]: the library to search

# Keywords
- `text` [`AbstractString`]: what to find; if empty, no condition on the text is made (default `""`)
- `field` [`AbstractString`, `Nothing`]: the only field to search, or `nothing` for the key and every field (default `nothing`)
- `entryType` [`AbstractString`, `Nothing`]: keep only entries of this type, ignoring case (default `nothing`)
- `exact` [`Bool`]: whether the whole value, or one whole name, must equal `text` (default `false`)
- `caseSensitive` [`Bool`]: whether case and diacritics matter (default `false`)

# Output
- `Vector{ZettelEntry}`: the entries of `lib` themselves, not copies

# Exceptions
- [`ErrorZettelOperation`](@ref) if the library cannot be passed to the Rust library (e.g. a key with white space)
"""
function searchEntries(lib::ZettelLibrary; text::AbstractString = "", field::Maybe{AbstractString} = nothing, entryType::Maybe{AbstractString} = nothing, exact::Bool = false, caseSensitive::Bool = false)
	terms = isempty(text) ? [] : [(text = text, field = field)]
	return _searchTerms(lib, terms; entryType = entryType, exact = exact, caseSensitive = caseSensitive)
end


@doc """
	_searchTerms(lib, terms; entryType, exact, caseSensitive)

Do the operation `search`, and return the entries of `lib` at the positions that it reports.
"""
function _searchTerms(lib::ZettelLibrary, terms::AbstractVector; entryType::Maybe{AbstractString} = nothing, exact::Bool, caseSensitive::Bool)
	options = (terms = terms, entryType = entryType, exact = exact, caseSensitive = caseSensitive)
	response = _execute("search"; inputs = [(JsonFormat(), _encodeEntries(lib))], options = options, output = _nativeOutput)

	entries = collect(ZettelEntry, values(lib))
	# positions are counted from 0
	return ZettelEntry[entries[match.position + 1] for match ∈ response.report.matches::JSON3.Array]
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	filterByField(lib, field, value; exact, caseSensitive)

Return the entries of `lib` whose field `field` contains `value`, or equals it if `exact` is set.
An entry without the field never matches, so that an empty `value` (with `exact = false`) selects the entries that have the field.
Text is compared as in [`searchEntries`](@ref).

# Input
- `lib` [`ZettelLibrary`]: the library to search
- `field` [`AbstractString`]: name of the field
- `value` [`AbstractString`]: what to find

# Keywords
- `exact` [`Bool`]: whether the whole value, or one whole name, must equal `value` (default `false`)
- `caseSensitive` [`Bool`]: whether case and diacritics matter (default `false`)

# Output
- `Vector{ZettelEntry}`: the entries of `lib` themselves, not copies
"""
function filterByField(lib::ZettelLibrary, field::AbstractString, value::AbstractString; exact::Bool = false, caseSensitive::Bool = false)
	return _searchTerms(lib, [(text = value, field = field)]; exact = exact, caseSensitive = caseSensitive)
end


###################################################################################################
#                                             sorting                                             #
###################################################################################################


@doc """
	sort(lib::ZettelLibrary; by, rev)

Return a new [`ZettelLibrary`](@ref) with the entries of `lib` in order; the entries are shared, not copied.
Text is compared ignoring case and diacritics, and numbers by their values.
Entries that lack a criterion come last, also in reverse order, and entries that compare equal keep their order.
An entry named by the `crossref` field of another is placed after it, as classic BibTeX requires, even if this breaks the order.

# Input
- `lib` [`ZettelLibrary`]: the library to sort

# Keywords
- `by` [`AbstractString`, `Symbol`, `AbstractVector{<: AbstractString}`]: criteria, the most significant first: `"key"`, `"type"`, `"year"` (the date), or the name of a field (default `"key"`)
- `rev` [`Bool`]: whether the order is reversed (default `false`)

# Output
- [`ZettelLibrary`](@ref)

# Exceptions
- [`ErrorZettelOperation`](@ref) if the library cannot be passed to the Rust library (e.g. a key with white space)

# Example
```julia
sort(lib; by = ["author", "year"])
```
"""
function Base.sort(lib::ZettelLibrary; by = "key", rev::Bool = false)
	order = _computeOrder(lib, by, rev)
	return ZettelLibrary(OrderedDict{String, ZettelEntry}(key => lib[key] for key ∈ order))
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	sort!(lib::ZettelLibrary; by, rev)

Put the entries of `lib` in order (mutated), and return `lib`.
The arguments are those of [`sort`](@ref).
If sorting fails, `lib` is left unchanged.
"""
function Base.sort!(lib::ZettelLibrary; by = "key", rev::Bool = false)
	sorted = [key => lib[key] for key ∈ _computeOrder(lib, by, rev)]

	empty!(lib.entries)
	for (key, entry) ∈ sorted
		lib.entries[key] = entry
	end
	return lib
end


@doc """
	_computeOrder(lib, by, rev)

Keys of `lib` in the order that the operation `sort` gives.
Of its remarks, only those about the criteria are reported, such as a name that no entry has.
"""
function _computeOrder(lib::ZettelLibrary, by, rev::Bool)
	options = (by = _listCriteria(by), descending = rev)
	response = _execute("sort"; inputs = [(JsonFormat(), _encodeEntries(lib))], options = options, output = _nativeOutput)
	_reportDiagnostics(filter(diagnostic -> startswith(diagnostic.code, "sort."), response.diagnostics))

	return String[record.key for record ∈ _readJson(response.output::String)]
end


@doc """
	_listCriteria(by)

Sorting criteria as a list, so that a single name may be given alone.
"""
_listCriteria(by::Union{AbstractString, Symbol}) = [by]
_listCriteria(by) = by


###################################################################################################
#                                     validation and tidying                                      #
###################################################################################################


@doc """
	validateLibrary(lib)
	validateLibrary(filename)

Look for what is wrong or doubtful in a library or in a bibliography file, such as a missing `crossref` parent or an absent required field.
The findings are returned, and no warning is shown.
The library is valid if none of them has severity `:error`.

# Input
- `lib` [`ZettelLibrary`]: the library to check
- `filename` [`AbstractString`]: the file to check, in the format of its extension; checking a file also finds what a library cannot hold, such as repeated keys

# Output
- `(valid = ::Bool, diagnostics = ::Vector{Diagnostic})`

# Exceptions
- `ArgumentError` if there is no file `filename`, if it is not UTF-8, or if its extension is unknown
- [`ErrorZettelOperation`](@ref) if the text cannot be read at all
"""
function validateLibrary(lib::ZettelLibrary)
	return _validate(JsonFormat(), _encodeEntries(lib))
end

function validateLibrary(filename::AbstractString)
	return _validate(identifyBibliographyFormat(filename), _readFile(filename))
end


@doc """
	_validate(format, text)

Do the operation `validate` on one bibliography.
"""
function _validate(format::BibliographyFormat, text::String)
	response = _execute("validate"; inputs = [(format, text)])
	return (valid = response.report.valid::Bool, diagnostics = response.diagnostics)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	normaliseLibrary(lib; journals, months, fieldOrder, dropEmpty)

Return a new [`ZettelLibrary`](@ref) in which values written in different ways are made uniform.
The default keywords do what Zettel.jl 2.x did on loading a file.
Whatever the keywords, lists of names are rewritten by the Rust library, with the family name first (`"Albert Einstein"` becomes `"Einstein, Albert"`).

# Input
- `lib` [`ZettelLibrary`]: the library (not mutated)

# Keywords
- `journals` [`Bool`]: whether journal macros such as `\\apj` are replaced by the names of the journals (default `true`)
- `months` [`Symbol`, `Nothing`]: spelling of the months, `:number` (`01`) or `:abbreviation` (`jan`); `nothing` leaves them as they are (default `:number`)
- `fieldOrder` [`Bool`]: whether the fields are put in the usual order (default `true`)
- `dropEmpty` [`Bool`]: whether empty fields are removed (default `false`)

# Output
- [`ZettelLibrary`](@ref)

# Exceptions
- [`ErrorZettelOperation`](@ref) if an option is invalid, or if the library cannot be passed to the Rust library
"""
function normaliseLibrary(lib::ZettelLibrary; journals::Bool = true, months = :number, fieldOrder::Bool = true, dropEmpty::Bool = false)
	options = (journals = journals, months = months, fieldOrder = fieldOrder, dropEmpty = dropEmpty)
	response = _execute("normalise"; inputs = [(JsonFormat(), _encodeEntries(lib))], options = options, output = _nativeOutput)
	_reportDiagnostics(response.diagnostics)
	return ZettelLibrary(_decodeEntries(response.output::String))
end


###################################################################################################
#                                      merging and duplicates                                     #
###################################################################################################


@doc """
	mergeLibraries(libraries...; policy, prefer)

Join libraries into one.
Exact repetitions of an entry are dropped; different entries whose keys are equal ignoring case are treated as `policy` says.
Works that appear under different keys are not looked for: see [`deduplicateLibrary`](@ref).
Lists of names are rewritten as by [`normaliseLibrary`](@ref).

# Input
- `libraries` [`ZettelLibrary`]: at least one library (not mutated)

# Keywords
- `policy` [`Symbol`]: `:error`, `:keepFirst`, `:keepLast`, `:rename`, or `:combine` (default `:error`)
- `prefer` [`Symbol`, `Nothing`]: which value `:combine` keeps where the entries differ, `:first` or `:last`; `nothing` makes a difference an error; it must be `nothing` if `policy` is `:error` (default `nothing`)

# Output
- `(library = ::ZettelLibrary, removed = ::Vector{ZettelEntry}, renamed = ::Vector{Pair{String, String}})`: the joined library; the entries that were dropped or changed by combining, as they were (exact repetitions are not listed); and the old and new keys, for updating citations

# Exceptions
- `ArgumentError` if `prefer` is given although `policy` is `:error`
- [`ErrorZettelOperation`](@ref) if no library is given, or if `policy` cannot settle the repeated keys

# Example
```julia
library, removed, renamed = mergeLibraries(lib1, lib2; policy = :rename)
```
"""
function mergeLibraries(libraries::ZettelLibrary...; policy = :error, prefer = nothing)
	_checkPrefer(policy, prefer)
	inputs = Tuple{BibliographyFormat, String}[(JsonFormat(), _encodeEntries(lib)) for lib ∈ libraries]
	return _resolveEntries("merge", inputs, (policy = policy, prefer = prefer))
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	deduplicateLibrary(lib; policy, prefer, threshold)

Resolve the entries that describe one work, as found by [`findDuplicates`](@ref).
The match is a judgement from the data: check what was removed.
Lists of names are rewritten as by [`normaliseLibrary`](@ref).

# Input
- `lib` [`ZettelLibrary`]: the library (not mutated)

# Keywords
- `policy` [`Symbol`]: `:error`, `:keepFirst`, `:keepLast`, or `:combine` (default `:error`)
- `prefer` [`Symbol`, `Nothing`]: which value `:combine` keeps where the entries differ, `:first` or `:last`; `nothing` makes a difference an error; it must be `nothing` if `policy` is `:error` (default `nothing`)
- `threshold` [`Real`, `Nothing`]: similarity of titles, from 0 to 1; `nothing` for that of the Rust library (default `nothing`)

# Output
- `(library = ::ZettelLibrary, removed = ::Vector{ZettelEntry}, renamed = ::Vector{Pair{String, String}})`: as for [`mergeLibraries`](@ref)

# Exceptions
- `ArgumentError` if `prefer` is given although `policy` is `:error`
- [`ErrorZettelOperation`](@ref) if an option is invalid, or if `policy` cannot settle the duplicates
"""
function deduplicateLibrary(lib::ZettelLibrary; policy = :error, prefer = nothing, threshold::Maybe{Real} = nothing)
	_checkPrefer(policy, prefer)
	inputs = Tuple{BibliographyFormat, String}[(JsonFormat(), _encodeEntries(lib))]
	return _resolveEntries("deduplicate", inputs, (policy = policy, prefer = prefer, _buildThresholdOptions(threshold)...))
end


@doc """
	_checkPrefer(policy, prefer)

Refuse a `prefer` that the policy `:error` would ignore, as [`parseBibliography`](@ref) does.
"""
function _checkPrefer(policy, prefer)
	if Symbol(policy) == :error && ! isnothing(prefer)
		throw(ArgumentError("`prefer` must be `nothing` when `policy` is `:error`, but it is $(repr(prefer)): choose `policy = :combine`, or leave `prefer` out."))
	end
	return nothing
end


@doc """
	_resolveEntries(operation, inputs, options)

Do an operation that removes or renames entries, `merge` or `deduplicate`.
The remarks that only repeat what is returned are not reported.
"""
function _resolveEntries(operation::String, inputs::Vector{Tuple{BibliographyFormat, String}}, options::NamedTuple)
	response = _execute(operation; inputs = inputs, options = options, output = _nativeOutput)
	_reportDiagnostics(filter(diagnostic -> diagnostic.code ∉ ("merge.renamed", "resolve.removed"), response.diagnostics))

	library = ZettelLibrary(_decodeEntries(response.output::String))
	return (library = library, removed = _decodeRemoved(response.report), renamed = _decodeRenamed(response.report))
end


@doc """
	_decodeRemoved(report)

Entries that an operation removed, which its report holds as a version 1 JSON document.
They are read one at a time, because they may share keys, and a list in the layout of [`_nativeOutput`](@ref) cannot.
"""
function _decodeRemoved(report::JSON3.Object)
	removed = ZettelEntry[]
	haskey(report, :removed) || return removed

	document = _readJson(report[:removed]::String)
	for record ∈ document.entries
		text = JSON3.write((schemaVersion = document.schemaVersion, entries = [record]))
		response = _execute("parse"; inputs = [(JsonFormat(), text)], output = _nativeOutput)
		append!(removed, _decodeEntries(response.output::String))
	end
	return removed
end


@doc """
	_decodeRenamed(report)

Old and new keys that an operation reports.
"""
function _decodeRenamed(report::JSON3.Object)
	haskey(report, :renamed) || return Pair{String, String}[]
	return Pair{String, String}[change.from => change.to for change ∈ report[:renamed]::JSON3.Array]
end


@doc """
	_buildThresholdOptions(threshold)

The option `threshold`, which must be left out, and not be null, for the default of the Rust library.
"""
_buildThresholdOptions(::Nothing) = (; )
_buildThresholdOptions(threshold::Real) = (threshold = threshold, )


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	findDuplicates(lib; threshold)

Find the entries of `lib` that seem to describe one work, without changing anything.
Citation keys are not compared.

# Input
- `lib` [`ZettelLibrary`]: the library

# Keywords
- `threshold` [`Real`, `Nothing`]: similarity of titles, from 0 to 1; `nothing` for that of the Rust library (default `nothing`)

# Output
- `Vector{@NamedTuple{keys::Vector{String}, reasons::Vector{Symbol}}}`: one element for each group, with the keys in the order of the library and the reasons, among `:identical`, `:doi`, `:arxiv`, and `:metadata`

# Exceptions
- [`ErrorZettelOperation`](@ref) if `threshold` is not from 0 to 1, or if the library cannot be passed to the Rust library
"""
function findDuplicates(lib::ZettelLibrary; threshold::Maybe{Real} = nothing)
	response = _execute("duplicates"; inputs = [(JsonFormat(), _encodeEntries(lib))], options = _buildThresholdOptions(threshold))

	Group = @NamedTuple{keys::Vector{String}, reasons::Vector{Symbol}}
	return Group[(keys = collect(String, group.keys), reasons = Symbol[Symbol(reason) for reason ∈ group.reasons]) for group ∈ response.report.groups::JSON3.Array]
end


###################################################################################################
#                                               keys                                              #
###################################################################################################


@doc """
	generateKeys(lib; scope, reserved)

Give generated citation keys, such as `einstein1905a`, to entries of a library.
The `crossref` and `xdata` fields that name a renamed entry follow; citations in `.tex` files must be updated from the returned list.
An entry without a year keeps its key, with a warning.
Lists of names are rewritten as by [`normaliseLibrary`](@ref).

# Input
- `lib` [`ZettelLibrary`]: the library (not mutated)

# Keywords
- `scope` [`Symbol`]: which entries are renamed: `:nonConforming`, those whose keys do not have the generated form, or `:all` (default `:nonConforming`)
- `reserved` [`AbstractVector{<: AbstractString}`]: keys in use elsewhere, which must not be assigned (default none)

# Output
- `(library = ::ZettelLibrary, renamed = ::Vector{Pair{String, String}})`: the new library, and the old and new keys

# Exceptions
- [`ErrorZettelOperation`](@ref) if an option is invalid, or if a key cannot be generated
"""
function generateKeys(lib::ZettelLibrary; scope = :nonConforming, reserved::AbstractVector{<: AbstractString} = String[])
	response = _execute("generateKeys"; inputs = [(JsonFormat(), _encodeEntries(lib))], options = (scope = scope, reserved = reserved), output = _nativeOutput)
	_reportDiagnostics(response.diagnostics)

	library = ZettelLibrary(_decodeEntries(response.output::String))
	return (library = library, renamed = _decodeRenamed(response.report))
end


###################################################################################################
#                                              people                                             #
###################################################################################################


@doc """
	getPersons(entry, field)

Return the names listed in a field of an entry, as the Rust library parses them.
The field is read as a list of names, whatever it is called.
The given names are split at the first space into first and middle name, the last name includes its prefix (`"van der Berg"`), a name in braces or that of a collaboration is a last name, and a final `others` is a person with that last name.

# Input
- `entry` [`ZettelEntry`]: the entry
- `field` [`AbstractString`]: name of the field (default `"author"`)

# Output
- `Vector{PersonName}`, empty if the field is absent or empty

# Exceptions
- [`ErrorZettelOperation`](@ref) if the value is not a list of names (e.g. a name with more than two commas)

# Example
```julia
getPersons(entry, "editor")
```
"""
function getPersons(entry::ZettelEntry, field::AbstractString = "author")
	name = lowercase(field)
	hasField(entry, name) || return PersonName[]

	single = ZettelEntry(entry.key, entry.entryType, OrderedDict(name => entry.fields[name]))
	response = _execute("parse"; inputs = [(JsonFormat(), _encodeEntries([single]))], parse = (nameFields = [name], ), output = (format = "json", profile = "version1"))

	document = _readJson(response.output::String)
	people = only(document.entries).fields[Symbol(name)]::JSON3.Array
	return PersonName[_buildPerson(person) for person ∈ people]
end


@doc """
	_buildPerson(person)

Make a [`PersonName`](@ref) of one name of a version 1 JSON document: an object with `literal`, with `others`, or with the parts `family`, `prefix`, `given`, and `suffix`.
"""
function _buildPerson(person::JSON3.Object)
	haskey(person, :literal) && return PersonName("", "", String(person[:literal]), "")
	haskey(person, :others) && return PersonName("", "", "others", "")

	given = split(get(person, :given, ""); limit = 2)
	firstName = String(get(given, 1, ""))
	middleName = String(get(given, 2, ""))
	lastName = join(filter(! isempty, [get(person, :prefix, ""), get(person, :family, "")]), " ")
	return PersonName(firstName, middleName, lastName, String(get(person, :suffix, "")))
end


# ----------------------------------------------------------------------------------------------- #
