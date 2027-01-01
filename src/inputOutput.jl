export
	parseBibliography,
	renderBibliography,
	readBibliography,
	readEntry,
	writeBibliography,
	loadLibrary,
	saveLibrary,
	convertBibliography,
	entryFromString,
	entryToString


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_acceptedLoss

Diagnostic codes of the losses that writing accepts by default, with a warning.
BibTeX trims a value and turns every run of white space in it into one space, paragraphs included, and a line break in an abstract should not prevent a library from being saved.
"""
const _acceptedLoss = ("convert.lossWhitespace", )


###################################################################################################
#                                               text                                              #
###################################################################################################


@doc """
	parseBibliography(format, text; policy, prefer, permissive)

Read a bibliography from `text`.
What a [`ZettelLibrary`](@ref) cannot hold (preambles, comments, text outside the entries) is left out, and `@string` macros are expanded.
A single warning lists what was left out and other remarks.
Lists of names are rewritten with the family name first (`"Albert Einstein"` becomes `"Einstein, Albert"`).

# Input
- `format` [`BibliographyFormat`]: format of `text`
- `text` [`AbstractString`]: the bibliography

# Keywords
- `policy` [`Symbol`]: treatment of repeated keys (default `:error`). `:error` refuses a file in which two entries have the same key, and keeps keys that differ only in case, with a warning. `:keepFirst`, `:keepLast`, `:rename`, and `:combine` resolve entries whose keys are equal ignoring case, and drop exact repetitions of an entry
- `prefer` [`Symbol`, `Nothing`]: which value `:combine` keeps where the entries differ, `:first` or `:last`; `nothing` makes a difference an error; it must be `nothing` if `policy` is `:error` (default `nothing`)
- `permissive` [`Bool`]: whether to repair or skip what is malformed, with a warning, instead of failing (default `false`)

# Output
- [`ZettelLibrary`](@ref)

# Exceptions
- `ArgumentError` if `prefer` is given although `policy` is `:error`
- [`ErrorZettelOperation`](@ref) if `text` is malformed, if a key is repeated and `policy` is `:error`, or if `policy` cannot settle the repeated keys

# Example
```julia
lib = parseBibliography(BibtexFormat(), "@misc{a, year = 1905} @misc{a, year = 1915}"; policy = :rename)
collect(keys(lib)) # ["a", "a_2"]
```
"""
function parseBibliography(format::BibliographyFormat, text::AbstractString; policy = :error, prefer = nothing, permissive::Bool = false)
	operation, options = _chooseReading(policy, prefer)
	response = _execute(operation; inputs = [(format, text)], options = options, parse = (permissive = permissive, ), output = _nativeOutput)
	_reportDiagnostics(response.diagnostics)
	return ZettelLibrary(_decodeEntries(response.output))
end


@doc """
	_chooseReading(policy, prefer)

Operation that reads one bibliography, with its options.
`merge` resolves repeated keys, but it also refuses keys that differ only in case, which a library may hold: without a policy, `parse` is used.
"""
function _chooseReading(policy, prefer)
	if Symbol(policy) == :error
		_checkPrefer(policy, prefer)
		return "parse", (; )
	else
		return "merge", (policy = policy, prefer = prefer)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	renderBibliography(format, lib; profile, texAccents, allowLoss)

Write a [`ZettelLibrary`](@ref) as text.
Lists of names are written with the family name first.
A name without a comma is kept whole if it is recognised as that of a collaboration: it has the word "collaboration" or "consortium" (or a plural), it ends in "team", "experiment", "project", or "group" after another word, or all of it (ignoring case, hyphens, and a leading "The") is a collaboration that the library knows, such as `"Telescope Array"`; bare `"Pierre Auger"` is the physicist.
BibTeX writes such a name in braces, and the `:zettelJl2` profile without them.
Collaborations that share a plural noun (`"ATLAS and CMS Collaborations"`) are read as one name each; a name takes the noun only if it is recognisably a collaboration.
So are collaborations separated by commas, if each says that it is one; in a series of two or more, a leading "the" is dropped.
Capitals are kept as written.
Put any other name that must not be split, such as that of an institution, in braces (`"{Max Planck Society}"`), or it is taken for that of a person, with a warning.

# Input
- `format` [`BibliographyFormat`]: format of the text
- `lib` [`ZettelLibrary`]: the library

# Keywords
- `profile` [`Symbol`]: layout of JSON, JSON Lines, and YAML: `:zettelJl2`, the list of entries that Zettel.jl 2.x wrote, or `:version1`, the document of the Rust library, with structured names (default `:zettelJl2`)
- `texAccents` [`Bool`, `Nothing`]: whether BibTeX writes accented and other special letters as TeX commands (`M{\\"u}ller`), `true`, or as the letters themselves, in UTF-8, `false`; characters without a command, and fields that are not text or names, such as `url` or unknown ones, stay as they are. With `nothing`, the Rust library chooses, and for a [`ZettelLibrary`](@ref) it writes TeX commands, **even if the file that the library was read from typed the letters in UTF-8**, since the library does not keep the spelling; use [`convertBibliography`](@ref) on the file, or `false`, to keep them (default `nothing`). JSON, JSON Lines, and YAML are always in UTF-8
- `allowLoss` [`Symbol`, `AbstractVector{<: AbstractString}`, `Tuple`]: losses of information to accept, with a warning, as `:all` or a list of diagnostic codes (default only `"convert.lossWhitespace"`: BibTeX trims values and turns each run of white space, such as an empty line between paragraphs, into one space)

# Output
- `String`

# Exceptions
- [`ErrorZettelOperation`](@ref) if `format` cannot hold the library unchanged and `allowLoss` does not accept it; the diagnostics name the codes
"""
function renderBibliography(format::BibliographyFormat, lib::ZettelLibrary; profile = :zettelJl2, texAccents::Maybe{Bool} = nothing, allowLoss = _acceptedLoss)
	output = (format = _getProtocolName(format), profile = profile, allowLoss = allowLoss)
	response = _execute("render"; inputs = [(JsonFormat(), _encodeEntries(lib))], output = _addTexAccents(output, texAccents))
	_reportDiagnostics(response.diagnostics)
	return response.output::String
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	entryFromString(text, format; kwargs...)

Read exactly one [`ZettelEntry`](@ref) from `text`.
The keywords are those of [`parseBibliography`](@ref).

# Exceptions
- `ArgumentError` if `text` does not hold exactly one entry
- [`ErrorZettelOperation`](@ref) if `text` is malformed
"""
function entryFromString(text::AbstractString, format::BibliographyFormat; kwargs...)
	lib = parseBibliography(format, text; kwargs...)
	length(lib) == 1 || throw(ArgumentError("Exactly one entry is required, but there are $(length(lib))."))
	return first(lib)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	entryToString(entry, format; kwargs...)

Write one [`ZettelEntry`](@ref) as a bibliography with a single entry: in JSON and YAML with the profile `:zettelJl2`, a list with one element.
The keywords are those of [`renderBibliography`](@ref).
"""
function entryToString(entry::ZettelEntry, format::BibliographyFormat; kwargs...)
	return renderBibliography(format, ZettelLibrary([entry]); kwargs...)
end


###################################################################################################
#                                              files                                              #
###################################################################################################


@doc """
	readBibliography(format, filename; kwargs...)

Read a bibliography file into a [`ZettelLibrary`](@ref).
The keywords are those of [`parseBibliography`](@ref).

# Exceptions
- `ArgumentError` if there is no file `filename`, or if it is not UTF-8
- [`ErrorZettelOperation`](@ref) if its content is malformed
"""
function readBibliography(format::BibliographyFormat, filename::AbstractString; kwargs...)
	return parseBibliography(format, _readFile(filename); kwargs...)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	readEntry(format, filename; kwargs...)

Read a file with exactly one bibliography entry and return a [`ZettelEntry`](@ref).
The keywords are those of [`parseBibliography`](@ref).

# Exceptions
- `ArgumentError` if there is no file `filename`, if it is not UTF-8, or if it does not hold exactly one entry
- [`ErrorZettelOperation`](@ref) if its content is malformed
"""
function readEntry(format::BibliographyFormat, filename::AbstractString; kwargs...)
	return entryFromString(_readFile(filename), format; kwargs...)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	writeBibliography(format, lib, filename; kwargs...)

Write a [`ZettelLibrary`](@ref) to `filename`, replacing its content.
The keywords are those of [`renderBibliography`](@ref).
An existing file is replaced only once the new content is complete: if anything fails, it is left unchanged.

# Output
- `nothing`

# Exceptions
- `ArgumentError` if the directory of `filename` does not exist, or if `filename` exists and is not a regular file
- [`ErrorZettelOperation`](@ref) if `format` cannot hold the library unchanged and `allowLoss` does not accept it
"""
function writeBibliography(format::BibliographyFormat, lib::ZettelLibrary, filename::AbstractString; kwargs...)
	text = renderBibliography(format, lib; kwargs...)
	_writeFile(filename, text)
	return nothing
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	loadLibrary(filename; kwargs...)

Load a [`ZettelLibrary`](@ref) from `filename`, inferring the format from the file extension.
Supported extensions: `.json`, `.jsonl`, `.yaml`, `.yml`, `.bib`, `.bibtex`.
The keywords are those of [`parseBibliography`](@ref).

# Input
- `filename` [`AbstractString`]: path to the bibliography file

# Output
- [`ZettelLibrary`](@ref)

# Exceptions
- `ArgumentError` if the extension is unknown, if there is no file `filename`, or if it is not UTF-8
- [`ErrorZettelOperation`](@ref) if its content is malformed
"""
function loadLibrary(filename::AbstractString; kwargs...)
	return readBibliography(identifyBibliographyFormat(filename), filename; kwargs...)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	saveLibrary(lib, filename; kwargs...)

Save a [`ZettelLibrary`](@ref) to `filename`, inferring the format from the file extension.
Supported extensions: `.json`, `.jsonl`, `.yaml`, `.yml`, `.bib`, `.bibtex`.
The keywords are those of [`renderBibliography`](@ref).

# Input
- `lib` [`ZettelLibrary`]: the library to save
- `filename` [`AbstractString`]: destination file path

# Output
- `nothing`

# Exceptions
- `ArgumentError` if the extension is unknown, and otherwise as for [`writeBibliography`](@ref)
- [`ErrorZettelOperation`](@ref) as for [`writeBibliography`](@ref)
"""
function saveLibrary(lib::ZettelLibrary, filename::AbstractString; kwargs...)
	return writeBibliography(identifyBibliographyFormat(filename), lib, filename; kwargs...)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	convertBibliography(inputPath, outputPath; allowLoss, permissive, profile, macros, texAccents)
	convertBibliography(inputPath, outputPath, fromFormat, toFormat; allowLoss, permissive, profile, macros, texAccents)

Convert a bibliography file to another format, or reformat it if the formats are equal.
The file is converted as it stands, without building a [`ZettelLibrary`](@ref), so that preambles, comments, and `@string` macros survive where the new format can hold them.
The input and the output may be the same file.
If the conversion fails, an existing file at `outputPath` is left unchanged.

# Input
- `inputPath` [`AbstractString`]: file to read
- `outputPath` [`AbstractString`]: file to write
- `fromFormat` [`BibliographyFormat`]: format of the input (default: according to the extension of `inputPath`)
- `toFormat` [`BibliographyFormat`]: format of the output (default: according to the extension of `outputPath`)

# Keywords
- `allowLoss` [`Symbol`, `AbstractVector{<: AbstractString}`, `Tuple`]: losses of information to accept, with a warning, as `:all` or a list of diagnostic codes (default only `"convert.lossWhitespace"`: BibTeX trims values and turns each run of white space, such as an empty line between paragraphs, into one space)
- `permissive` [`Bool`]: whether to repair or skip what is malformed, with a warning, instead of failing (default `false`)
- `profile` [`Symbol`]: layout of JSON, JSON Lines, and YAML, as in [`renderBibliography`](@ref); of these, only JSON and YAML with `:version1` hold macros, preambles, and comments (default `:zettelJl2`)
- `macros` [`Symbol`]: whether `@string` macros are replaced by their values, `:expand`, or kept, `:keep` (default: `:keep` if the output can hold them, that is, BibTeX, and JSON and YAML with the profile `:version1`, and `:expand` otherwise)
- `texAccents` [`Bool`, `Nothing`]: whether BibTeX writes accented letters as TeX commands, `true`, or in UTF-8, `false`, as in [`renderBibliography`](@ref). With `nothing`, they are TeX commands, unless the input is BibTeX that types some accented letter of a text field, a name, or an `@string` definition in UTF-8, in which case all letters are written in UTF-8 (default `nothing`). JSON, JSON Lines, and YAML are always in UTF-8

# Output
- `outputPath`

# Exceptions
- `ArgumentError` if there is no file `inputPath`, if it is not UTF-8, or if an extension is unknown
- [`ErrorZettelOperation`](@ref) if the input is malformed, or if information would be lost that `allowLoss` does not accept
"""
function convertBibliography(inputPath::AbstractString, outputPath::AbstractString, fromFormat::BibliographyFormat = identifyBibliographyFormat(inputPath), toFormat::BibliographyFormat = identifyBibliographyFormat(outputPath); allowLoss = _acceptedLoss, permissive::Bool = false, profile = :zettelJl2, macros = _chooseMacros(toFormat, profile), texAccents::Maybe{Bool} = nothing)
	output = (format = _getProtocolName(toFormat), profile = profile, macros = macros, allowLoss = allowLoss)
	response = _execute("render"; inputs = [(fromFormat, _readFile(inputPath))], parse = (permissive = permissive, ), output = _addTexAccents(output, texAccents))
	_reportDiagnostics(response.diagnostics)

	_writeFile(outputPath, response.output)
	return outputPath
end


@doc """
	_chooseMacros(format, profile)

Treatment of `@string` macros that keeps them wherever the output can hold them.
"""
_chooseMacros(::BibtexFormat, _) = :keep
_chooseMacros(::JsonLinesFormat, _) = :expand
_chooseMacros(::BibliographyFormat, profile) = Symbol(profile) == :version1 ? :keep : :expand


@doc """
	_addTexAccents(output, texAccents)

Add `texAccents` to the `output` of a request, unless it is `nothing`: the Rust library chooses the accents only if the member is absent.
"""
_addTexAccents(output::NamedTuple, ::Nothing) = output
_addTexAccents(output::NamedTuple, texAccents::Bool) = merge(output, (texAccents = texAccents, ))


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_readFile(filename)

Read a whole file as text, which must be UTF-8.
"""
function _readFile(filename::AbstractString)
	isfile(filename) || throw(ArgumentError("File not found: $(filename)."))
	text = read(filename, String)
	isvalid(text) || throw(ArgumentError("The file must be encoded in UTF-8, but $(filename) is not."))
	return text
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_writeFile(filename, text)

Replace the content of a file only once the new content is complete on disk, so that an interruption or a full disk does not destroy a library.
The text goes to a temporary file in the same directory, which then takes the place of `filename`, with its permissions; a symbolic link to an existing file is followed.
"""
function _writeFile(filename::AbstractString, text::String)
	target = ispath(filename) ? realpath(filename) : abspath(filename)
	if ispath(target) && ! isfile(target)
		throw(ArgumentError("The output must be a regular file, but $(filename) is not."))
	end

	temporary = tempname(dirname(target); cleanup = false)
	try
		write(temporary, text)
		# `write` does not throw when the disk is full
		filesize(temporary) == sizeof(text) || throw(SystemError("The file $(filename) could not be written completely; is the disk full?", Base.Libc.ENOSPC))
		isfile(target) && chmod(temporary, filemode(target) & 0o777)
		Base.rename(temporary, target)
	finally
		rm(temporary; force = true)
	end
	return nothing
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_checkOutput(outputPath, inputPaths)

Refuse to write over a file that was read, where the output is not a new version of the input.
"""
function _checkOutput(outputPath::AbstractString, inputPaths)
	ispath(outputPath) || return nothing
	for path ∈ inputPaths
		samefile(outputPath, path) && throw(ArgumentError("The output would replace the input $(path): choose another output path."))
	end
	return nothing
end


# ----------------------------------------------------------------------------------------------- #
