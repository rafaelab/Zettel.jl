export
	BibliographyFormat,
	JsonFormat,
	JsonLinesFormat,
	YamlFormat,
	BibtexFormat,
	bibliographyFormat,
	identifyBibliographyFormat,
	parseBibliographyFormat,
	formatDisplayName


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	BibliographyFormat

Abstract supertype for bibliography serialisation formats.
Use the concrete singletons [`JsonFormat`](@ref), [`JsonLinesFormat`](@ref), [`YamlFormat`](@ref), and [`BibtexFormat`](@ref)
to select the desired format for dispatch.
"""
abstract type BibliographyFormat end



# ----------------------------------------------------------------------------------------------- #
#
@doc """
	BibtexFormat

Singleton type identifying the BibTeX bibliography serialisation format.
"""
struct BibtexFormat <: BibliographyFormat
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	JsonFormat

Singleton type identifying the JSON bibliography serialisation format.
"""
struct JsonFormat <: BibliographyFormat
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	JsonLinesFormat

Singleton type identifying the JSON Lines bibliography serialisation format, with one JSON entry object per line.
"""
struct JsonLinesFormat <: BibliographyFormat
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	YamlFormat

Singleton type identifying the YAML bibliography serialisation format.
"""
struct YamlFormat <: BibliographyFormat
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	identifyBibliographyFormat(path)

Infer a bibliography format from a file extension: `.json`, `.jsonl`, `.yaml`, `.yml`, `.bib`, or `.bibtex`.

# Exceptions
- `ArgumentError` for any other extension
"""
function identifyBibliographyFormat(path::AbstractString)
	ext = lowercase(last(splitext(path)))
	if ext == ".json"
		return JsonFormat()
	elseif ext == ".jsonl"
		return JsonLinesFormat()
	elseif ext ∈ (".yaml", ".yml")
		return YamlFormat()
	elseif ext ∈ (".bib", ".bibtex")
		return BibtexFormat()
	else
		throw(ArgumentError("Cannot infer format from extension: $(path)."))
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	bibliographyFormat(path)

Alias of [`identifyBibliographyFormat`](@ref).
"""
bibliographyFormat(path::AbstractString) = identifyBibliographyFormat(path)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	formatDisplayName(format)

Return a human-readable name for a bibliography format, given as a [`BibliographyFormat`](@ref) or as its type.
"""
@inline formatDisplayName(::Type{JsonFormat}) = "JSON"
@inline formatDisplayName(::Type{JsonLinesFormat}) = "JSON Lines"
@inline formatDisplayName(::Type{YamlFormat}) = "YAML"
@inline formatDisplayName(::Type{BibtexFormat}) = "BibTeX"
@inline formatDisplayName(format::BibliographyFormat) = formatDisplayName(typeof(format))


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	parseBibliographyFormat(name)

Parse a format name (`json`, `jsonl`, `yaml`/`yml`, `bib`/`bibtex`) into a
[`BibliographyFormat`](@ref) singleton.
Case and surrounding white space are ignored.

# Exceptions
- `ArgumentError` for any other name
"""
function parseBibliographyFormat(name::AbstractString)
	value = lowercase(strip(name))
	if value == "json"
		return JsonFormat()
	elseif value == "jsonl"
		return JsonLinesFormat()
	elseif value ∈ ("yaml", "yml")
		return YamlFormat()
	elseif value ∈ ("bib", "bibtex")
		return BibtexFormat()
	else
		throw(ArgumentError("Unsupported bibliography format: $(name)."))
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_getProtocolName(format)

Name of `format` in the requests to the Rust library.
"""
@inline _getProtocolName(::JsonFormat) = "json"
@inline _getProtocolName(::JsonLinesFormat) = "jsonl"
@inline _getProtocolName(::YamlFormat) = "yaml"
@inline _getProtocolName(::BibtexFormat) = "bibtex"


# ----------------------------------------------------------------------------------------------- #
