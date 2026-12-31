export
	Diagnostic,
	ErrorZettelLibrary,
	ErrorZettelOperation


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	Diagnostic

One message of the Rust library about a bibliography.

# Fields
- `code` [`String`]: fixed name of the problem, which a program may test (e.g. `"bibtex.syntax"`)
- `severity` [`Symbol`]: `:info`, `:warning`, or `:error`
- `message` [`String`]: description of the problem
- `entry` [`Maybe{String}`]: citation key of the entry concerned
- `field` [`Maybe{String}`]: name of the field concerned
- `line` [`Maybe{Int}`]: line of the text, counted from 1
- `column` [`Maybe{Int}`]: column of the text, counted from 1
"""
struct Diagnostic
	code::String
	severity::Symbol
	message::String
	entry::Maybe{String}
	field::Maybe{String}
	line::Maybe{Int}
	column::Maybe{Int}
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	ErrorZettelLibrary

The compiled library `libzettel` cannot be used: it is missing, it is not a library, or its version does not fit this package.

# Fields
- `message` [`String`]: what is wrong, and what to do about it
"""
struct ErrorZettelLibrary <: Exception
	message::String
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	ErrorZettelOperation

The Rust library refused an operation.

# Fields
- `operation` [`String`]: name of the operation (e.g. `"merge"`)
- `status` [`Int`]: 1 for invalid data, 2 for a malformed request, 3 if writing would lose information, 4 for an HTTP answer that is not a success, and 5 for a failure of the library itself
- `diagnostics` [`Vector{Diagnostic}`]: all messages, including those that are not errors
"""
struct ErrorZettelOperation <: Exception
	operation::String
	status::Int
	diagnostics::Vector{Diagnostic}
end


###################################################################################################
#                                           base methods                                          #
###################################################################################################


Base.show(io::IO, diagnostic::Diagnostic) = print(io, _describeDiagnostic(diagnostic))


@doc """
	_describeDiagnostic(diagnostic)

Write a [`Diagnostic`](@ref) in one line: its code, its message, and the place, as far as it is known.
"""
function _describeDiagnostic(diagnostic::Diagnostic)
	place = String[]
	isnothing(diagnostic.entry) || push!(place, "entry \"$(diagnostic.entry)\"")
	isnothing(diagnostic.field) || push!(place, "field \"$(diagnostic.field)\"")
	isnothing(diagnostic.line) || push!(place, "line $(diagnostic.line)")
	isnothing(diagnostic.column) || push!(place, "column $(diagnostic.column)")

	suffix = isempty(place) ? "" : " ($(join(place, ", ")))"
	return "$(diagnostic.code): $(diagnostic.message)$(suffix)"
end


@doc """
	_maxDescribedDiagnostics

Number of messages that a single warning or exception spells out.
"""
const _maxDescribedDiagnostics = 20


@doc """
	_summariseDiagnostics(diagnostics)

Describe the first messages, one per line, and count the others.
"""
function _summariseDiagnostics(diagnostics::Vector{Diagnostic})
	lines = _describeDiagnostic.(first(diagnostics, _maxDescribedDiagnostics))
	nOmitted = length(diagnostics) - length(lines)
	nOmitted > 0 && push!(lines, "… and $(nOmitted) more")
	return lines
end


# ----------------------------------------------------------------------------------------------- #
#
Base.showerror(io::IO, exception::ErrorZettelLibrary) = print(io, "ErrorZettelLibrary: $(exception.message)")

function Base.showerror(io::IO, exception::ErrorZettelOperation)
	print(io, "ErrorZettelOperation: the operation \"$(exception.operation)\" failed with status $(exception.status).")
	errors = filter(diagnostic -> diagnostic.severity == :error, exception.diagnostics)
	for line ∈ _summariseDiagnostics(errors)
		print(io, "\n  ", line)
	end
	return nothing
end


# ----------------------------------------------------------------------------------------------- #
