export
	AuxData,
	parseAuxFile,
	writeBblFromAux,
	parseBblKeys,
	writeBibFromBbl


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_maxInputRounds

Number of times that the files named by `\\@input` are looked for, which bounds the depth of their nesting.
"""
const _maxInputRounds = 32


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_libraryExtensions

Extensions that a name in `\\bibdata` may stand for, in the order in which they are tried.
"""
const _libraryExtensions = (".json", ".jsonl", ".yaml", ".yml", ".bib")


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	AuxData

What a LaTeX `.aux` file, with the files that it includes, says about the bibliography.

# Fields
- `citations` [`Vector{String}`]: citation keys, each once, in the order first cited
- `bibdata` [`Vector{String}`]: names of the libraries, as written in `\\bibdata{...}`
- `bibstyle` [`Maybe{String}`]: name of the style in `\\bibstyle{...}`
- `citeAll` [`Bool`]: whether `\\citation{*}`, written by `\\nocite{*}`, occurs
"""
struct AuxData
	citations::Vector{String}
	bibdata::Vector{String}
	bibstyle::Maybe{String}
	citeAll::Bool
end

AuxData(report::JSON3.Object) = AuxData(collect(String, report.citations), collect(String, report.bibdata), get(report, :bibstyle, nothing), ! isnothing(get(report, :citeAll, nothing)))


###################################################################################################
#                                          the .aux file                                          #
###################################################################################################


@doc """
	parseAuxFile(path)

Read a LaTeX `.aux` file, with the files that it includes with `\\@input`.
An included file is looked for relative to the directory of `path`, and is read only if it is inside that directory or below it, symbolic links being followed.
A warning reports the files that are missing or outside.

# Input
- `path` [`AbstractString`]: the `.aux` file

# Output
- [`AuxData`](@ref)

# Exceptions
- `ArgumentError` if there is no file `path`, if a file that is read is not UTF-8, or if the files are nested too deeply
- [`ErrorZettelOperation`](@ref) if `\\@input` names too many files

# Example
```julia
aux = parseAuxFile("paper.aux")
aux.citations # ["einstein1905a", "misner1973a"]
aux.bibdata # ["references"]
```
"""
function parseAuxFile(path::AbstractString)
	loaded = _loadAux(path)
	_reportDiagnostics(_explainRefused(loaded.diagnostics, loaded.report.missingInputs, loaded.refusedNames))
	return AuxData(loaded.report)
end


@doc """
	_loadAux(path)

Read the `.aux` file at `path` and the included files that may be read.
The Rust library reads no file: it names those that it misses, and is asked again until no new one is found.

# Output
- `NamedTuple` with the `text` of the file, the included `files` by the name written for them and their `includedPaths`, the `refusedNames` of files that exist but are outside the directory of `path`, and the `report` of the last reading with its `diagnostics`
"""
function _loadAux(path::AbstractString)
	text = _readFile(path)
	directory = realpath(dirname(abspath(path)))
	files = Dict{String, String}()
	includedPaths = String[]

	for _ ∈ 1 : _maxInputRounds
		response = _execute("parseAux"; options = (aux = text, files = files))
		report = response.report.aux
		missingNames = collect(String, report.missingInputs)
		found = _readIncluded!(includedPaths, directory, missingNames)
		if isempty(found)
			refusedNames = filter(name -> ! isnothing(_locateIncluded(directory, name)), missingNames)
			return (text = text, files = files, includedPaths = includedPaths, refusedNames = refusedNames, report = report, diagnostics = response.diagnostics)
		end
		merge!(files, found)
	end

	throw(ArgumentError("The files included by $(path) are nested $(_maxInputRounds) or more deep."))
end


@doc """
	_locateIncluded(directory, name)

Real path of the file that `\\@input{name}` means, `name` or `name.aux` relative to `directory`, or `nothing` if there is none.
"""
function _locateIncluded(directory::AbstractString, name::AbstractString)
	candidates = endswith(name, ".aux") ? (name, ) : (name, "$(name).aux")
	for candidate ∈ candidates
		path = joinpath(directory, candidate)
		_isReadableFile(path) && return realpath(path)
	end
	return nothing
end


@doc """
	_isReadableFile(path)

Whether `path` is a file; a name that the system refuses, such as one that is too long, is none.
"""
function _isReadableFile(path::AbstractString)
	try
		return isfile(path)
	catch exception
		exception isa Union{Base.IOError, ArgumentError} || rethrow()
		return false
	end
end


@doc """
	_readIncluded!(includedPaths, directory, names)

Contents of the files among `names` that are inside `directory`, which must be a real path.
The paths of the files that are read are added to `includedPaths` (mutated).
"""
function _readIncluded!(includedPaths::Vector{String}, directory::AbstractString, names::Vector{String})
	files = Dict{String, String}()
	for name ∈ names
		path = _locateIncluded(directory, name)
		(isnothing(path) || ! startswith(path, joinpath(directory, ""))) && continue
		files[name] = _readFile(path)
		push!(includedPaths, path)
	end
	return files
end


@doc """
	_explainRefused(diagnostics, missingNames, refusedNames)

Replace what the Rust library says about the files `refusedNames`, that they are missing, by the reason: they exist outside the directory of the main file.
The Rust library gives one `aux.missingInput` for each of `missingNames`, in the same order, which identifies the file without reading the message, where its name is escaped.
"""
function _explainRefused(diagnostics::Vector{Diagnostic}, missingNames::AbstractVector, refusedNames::Vector{String})
	kept = Diagnostic[]
	idx = 0
	for diagnostic ∈ diagnostics
		if diagnostic.code == "aux.missingInput"
			idx += 1
			missingNames[idx] ∈ refusedNames && continue
		end
		push!(kept, diagnostic)
	end

	refused = [Diagnostic("aux.outsideDirectory", :warning, "the included file \"$(name)\" is not read: it is outside the directory of the main `.aux` file", nothing, nothing, nothing, nothing) for name ∈ refusedNames]
	return [refused; kept]
end


###################################################################################################
#                                          the .bbl file                                          #
###################################################################################################


@doc """
	writeBblFromAux(auxPath; libraryFiles, outputPath, style)

Write the `.bbl` file of a LaTeX `.aux` file, in place of BibTeX.
The libraries are read as they are on disk, so that their preambles reach the `.bbl`.
Unless `libraryFiles` is given, each name in `\\bibdata` is looked for relative to the directory of the `.aux` file: the name itself if it has a known extension, then the name with `.json`, `.jsonl`, `.yaml`, `.yml`, or `.bib`.
Files included with `\\@input` are read as by [`parseAuxFile`](@ref).
If a key is in several entries, the last one is used, with a warning.
The `.bbl` is written only after a success.

# Input
- `auxPath` [`AbstractString`]: the `.aux` file

# Keywords
- `libraryFiles` [`AbstractString`, `AbstractVector{<: AbstractString}`, `Nothing`]: libraries to use instead of those in `\\bibdata`; an element that is not a file may hold several paths separated by commas (default `nothing`)
- `outputPath` [`AbstractString`, `Nothing`]: file to write (default: `auxPath` with the extension `.bbl`)
- `style` [`AbstractString`]: name of the bibliography style; `"auto"` takes that of `\\bibstyle`, or `plain` if there is none (default `"auto"`)

# Output
- `NamedTuple` with `outputPath`, the keys without an entry in `absent` [`Vector{String}`], and the keys of the entries used in `usedKeys` [`Vector{String}`]; both lists are in citation order

# Exceptions
- `ArgumentError` if a file is missing or not UTF-8, if an extension is unknown, or if there is no library to read
- [`ErrorZettelOperation`](@ref) if a library is malformed, the style is unknown, the `.aux` file is for `biblatex`, or a cited key cannot be used in LaTeX

# Example
```julia
result = writeBblFromAux("paper.aux"; libraryFiles = ["references.bib"], style = "alpha")
result.absent # keys that no library has
```
"""
function writeBblFromAux(auxPath::AbstractString; libraryFiles = nothing, outputPath = nothing, style::AbstractString = "auto")
	loaded = _loadAux(auxPath)
	paths = _resolveLibraryFiles(auxPath, loaded, libraryFiles)
	target = isnothing(outputPath) ? string(first(splitext(auxPath)), ".bbl") : outputPath
	_checkOutput(target, [auxPath; loaded.includedPaths; paths])

	inputs = [(identifyBibliographyFormat(path), _readFile(path)) for path ∈ paths]

	response = _execute("renderBbl"; inputs = inputs, options = (aux = loaded.text, files = loaded.files, style = style))
	_reportDiagnostics(_explainRefused(response.diagnostics, loaded.report.missingInputs, loaded.refusedNames))

	_writeFile(target, response.output)
	return (outputPath = target, absent = collect(String, response.report.absent), usedKeys = collect(String, response.report.used))
end


@doc """
	_resolveLibraryFiles(auxPath, loaded, libraryFiles)

Paths of the libraries of a `.bbl`: those given, split at commas, or else those that `\\bibdata` names.
`loaded` is what [`_loadAux`](@ref) returns: without any name, its warnings (e.g. about `biblatex`) say why.
"""
function _resolveLibraryFiles(auxPath::AbstractString, loaded::NamedTuple, ::Nothing)
	names = collect(String, loaded.report.bibdata)
	if isempty(names)
		_reportDiagnostics(_explainRefused(loaded.diagnostics, loaded.report.missingInputs, loaded.refusedNames))
		throw(ArgumentError("$(auxPath) names no library in \\bibdata: give `libraryFiles`."))
	end
	return [_findBibdataLibrary(dirname(auxPath), name) for name ∈ names]
end

_resolveLibraryFiles(auxPath::AbstractString, loaded::NamedTuple, libraryFile::AbstractString) = _resolveLibraryFiles(auxPath, loaded, [libraryFile])

function _resolveLibraryFiles(::AbstractString, ::NamedTuple, libraryFiles::AbstractVector)
	paths = reduce(vcat, _splitPaths.(libraryFiles); init = String[])
	isempty(paths) && throw(ArgumentError("There is no library to read: `libraryFiles` names none."))
	return paths
end


@doc """
	_splitPaths(item)

Paths in one element of `libraryFiles`: the element itself if it is a file, whose name may hold a comma, or else its parts between commas.
"""
function _splitPaths(item::AbstractString)
	_isReadableFile(item) && return [String(item)]
	return String[strip(path) for path ∈ split(item, ',') if ! isempty(strip(path))]
end


@doc """
	_findBibdataLibrary(directory, name)

Path of the library that `\\bibdata{name}` names, relative to `directory`.
"""
function _findBibdataLibrary(directory::AbstractString, name::AbstractString)
	candidates = [string(name, extension) for extension ∈ _libraryExtensions]
	lowercase(last(splitext(name))) ∈ (_libraryExtensions..., ".bibtex") && pushfirst!(candidates, name)

	for candidate ∈ candidates
		path = normpath(joinpath(directory, candidate))
		isfile(path) && return path
	end

	throw(ArgumentError("No library for \\bibdata{$(name)}: none of $(join(candidates, ", ")) is a file relative to the directory of the `.aux` file."))
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	parseBblKeys(path)

Citation keys of the `\\bibitem` commands of a `.bbl` file.

# Input
- `path` [`AbstractString`]: the `.bbl` file

# Output
- `Vector{String}`: the keys, each once, in the order of their first appearance

# Exceptions
- `ArgumentError` if there is no file `path`, or if it is not UTF-8
- [`ErrorZettelOperation`](@ref) if the file was written by `biblatex`
"""
function parseBblKeys(path::AbstractString)
	response = _execute("parseBbl"; options = (bbl = _readFile(path), ))
	_reportDiagnostics(response.diagnostics)
	return collect(String, response.report.keys)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	writeBibFromBbl(bblPath, inputLibrary, outputPath; allowLoss)

Write the entries of a library that a `.bbl` file cites to a new library, in citation order.
The formats follow from the extensions, and the library is converted as by [`convertBibliography`](@ref) with its default keywords: `@string` macros are kept in BibTeX and expanded in other formats, accented letters are TeX commands in BibTeX unless a BibTeX `inputLibrary` types them in UTF-8, and information that the format of `outputPath` cannot hold is an error unless `allowLoss` accepts it.
For example, a preamble of a BibTeX library cannot be written to JSON.
If a key is in several entries, the last one is taken.
The file at `outputPath` is written only after a success.

# Input
- `bblPath` [`AbstractString`]: the `.bbl` file with the citation keys
- `inputLibrary` [`AbstractString`]: library to take the entries from
- `outputPath` [`AbstractString`]: file to write

# Keywords
- `allowLoss` [`Symbol`, `AbstractVector{<: AbstractString}`, `Tuple`]: losses of information to accept, as in [`convertBibliography`](@ref)

# Output
- `NamedTuple` with the keys found in `present` [`Vector{String}`] and those that the library does not have in `absent` [`Vector{String}`]

# Exceptions
- `ArgumentError` if a file is missing or not UTF-8, or if an extension is unknown
- [`ErrorZettelOperation`](@ref) if an input is malformed, or if information would be lost that `allowLoss` does not accept
"""
function writeBibFromBbl(bblPath::AbstractString, inputLibrary::AbstractString, outputPath::AbstractString; allowLoss = _acceptedLoss)
	_checkOutput(outputPath, (bblPath, inputLibrary))

	inputs = [(identifyBibliographyFormat(inputLibrary), _readFile(inputLibrary))]
	outputFormat = identifyBibliographyFormat(outputPath)
	output = (format = _getProtocolName(outputFormat), profile = :zettelJl2, macros = _chooseMacros(outputFormat, :zettelJl2), allowLoss = allowLoss)

	response = _execute("extractCited"; inputs = inputs, options = (bbl = _readFile(bblPath), ), output = output)
	_reportDiagnostics(response.diagnostics)

	_writeFile(outputPath, response.output)
	present = String[match.key for match ∈ response.report.matches::JSON3.Array]
	return (present = present, absent = collect(String, response.report.absent))
end


# ----------------------------------------------------------------------------------------------- #
