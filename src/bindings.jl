###################################################################################################
#                                       loading the library                                       #
###################################################################################################


@doc """
	_abiVersion

Version of the C interface of `libzettel` that this file is written for.
"""
const _abiVersion = UInt32(1)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_protocolVersion

Version of the JSON requests that the function `zettelExecute` reads.
"""
const _protocolVersion = 1


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	LibraryCache

Handle of `libzettel` once it is loaded, and `C_NULL` before.

# Fields
- `lock` [`ReentrantLock`]: held while the library is being loaded
- `handle` [`Ptr{Cvoid}`]: what `dlopen` returned (mutated)
"""
mutable struct LibraryCache
	const lock::ReentrantLock
	handle::Ptr{Cvoid}
end

LibraryCache() = LibraryCache(ReentrantLock(), C_NULL)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_getLibraryCache()

The [`LibraryCache`](@ref) of this process.
`OncePerProcess` empties it when an image is precompiled, so that no handle outlives its process.
It holds the cache and not the handle, because it never runs again after a failure, whereas the user may correct `ZETTEL_LIBRARY` and try again.
"""
const _getLibraryCache = OncePerProcess{LibraryCache}(LibraryCache)


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_getLibrary()

Return the handle of `libzettel`, loading the library at the first call.
After a success the library stays the same for the whole process, even if `ZETTEL_LIBRARY` changes; after a failure the next call tries again.

# Exceptions
- [`ErrorZettelLibrary`](@ref) if there is no usable library
"""
function _getLibrary()
	cache = _getLibraryCache()
	return @lock cache.lock begin
		if cache.handle == C_NULL
			cache.handle = _openLibrary(_findLibrary())
		end
		cache.handle
	end
end


@doc """
	_findLibrary()

Path of the compiled library: the file named by the environment variable `ZETTEL_LIBRARY`, otherwise that of the artifact `libzettel`.
"""
function _findLibrary()
	if haskey(ENV, "ZETTEL_LIBRARY")
		path = ENV["ZETTEL_LIBRARY"]
		isfile(path) || throw(ErrorZettelLibrary("The environment variable ZETTEL_LIBRARY must name the compiled library, but \"$(path)\" is not a file."))
		# `dlopen` would look for a bare file name in the directories of the system
		return abspath(path)
	end

	# not `artifact"libzettel"`, which needs `Artifacts.toml` when the package is precompiled
	artifactHash = artifact_hash("libzettel", joinpath(@__DIR__, "..", "Artifacts.toml"))
	isnothing(artifactHash) && throw(ErrorZettelLibrary("There is no compiled library for this platform. Build `libzettel` from the sources of zettel, and set the environment variable ZETTEL_LIBRARY to its path."))

	fileName = Sys.iswindows() ? "zettel.dll" : "libzettel.$(dlext)"
	path = joinpath(artifact_path(artifactHash), "lib", fileName)
	isfile(path) || throw(ErrorZettelLibrary("The compiled library is not installed: \"$(path)\" is missing. Run `Pkg.instantiate()`, or set the environment variable ZETTEL_LIBRARY to the path of the library."))
	return path
end


@doc """
	_openLibrary(path)

Load the library at `path` and check the version of its interface.
A library that does not pass is closed again, so that a corrected file at the same path can be loaded later.
"""
function _openLibrary(path::AbstractString)
	handle = try
		dlopen(path)
	catch exception
		throw(ErrorZettelLibrary("The file \"$(path)\" cannot be loaded as a library: $(sprint(showerror, exception))"))
	end

	try
		abiVersion = @ccall $(_findSymbol(handle, :zettelAbiVersion))()::UInt32
		abiVersion == _abiVersion || throw(ErrorZettelLibrary("The library \"$(path)\" has version $(abiVersion) of the interface, but this version of Zettel.jl needs version $(_abiVersion)."))
	catch
		dlclose(handle)
		rethrow()
	end

	return handle
end


@doc """
	_findSymbol(handle, name)

Address of the C function `name`.
"""
function _findSymbol(handle::Ptr{Cvoid}, name::Symbol)
	address = dlsym(handle, name; throw_error = false)
	isnothing(address) && throw(ErrorZettelLibrary("The library \"$(dlpath(handle))\" has no function `$(name)`: it is too old for this version of Zettel.jl, or it is not `libzettel`."))
	return address
end


###################################################################################################
#                                       calling the library                                       #
###################################################################################################


@doc """
	ZettelBuffer

Mirror of the C type of the same name: `length` bytes that belong to the library, starting at `data`.
"""
struct ZettelBuffer
	data::Ptr{UInt8}
	length::Csize_t
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	ZettelResult

Mirror of the C type of the same name: what a call returns, to be released exactly once.
"""
struct ZettelResult
	status::Int32
	output::ZettelBuffer
	diagnostics::ZettelBuffer
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_callLibrary(operation, name, request)
	_callLibrary(operation, name, request, httpStatus, body)

Call the C function `name` and return its output, copied, with its diagnostics.
There is one method for each C signature; every request to the library passes through here.
The calls are `gc_safe`: other threads may collect garbage meanwhile, which is sound because Rust never calls Julia and `@ccall` keeps the arguments alive.

# Input
- `operation` [`AbstractString`]: name of the operation, for the exception only
- `name` [`Symbol`]: name of the C function, looked up at each call, so that a function missing from an older library fails only when it is needed
- `request` [`String`]: request in JSON
- `httpStatus` [`UInt16`]: status of the HTTP answer
- `body` [`String`]: body of the HTTP answer

# Output
- `Tuple{String, Vector{Diagnostic}}`

# Exceptions
- [`ErrorZettelLibrary`](@ref) if there is no usable library, or if it has no function `name`
- [`ErrorZettelOperation`](@ref) if the function fails
"""
function _callLibrary(operation::AbstractString, name::Symbol, request::String)
	address = _findSymbol(_getLibrary(), name)
	callResult = @ccall gc_safe = true $address(request::Ptr{UInt8}, sizeof(request)::Csize_t)::ZettelResult
	return _takeResult(operation, callResult)
end

function _callLibrary(operation::AbstractString, name::Symbol, request::String, httpStatus::UInt16, body::String)
	address = _findSymbol(_getLibrary(), name)
	callResult = @ccall gc_safe = true $address(request::Ptr{UInt8}, sizeof(request)::Csize_t, httpStatus::UInt16, body::Ptr{UInt8}, sizeof(body)::Csize_t)::ZettelResult
	return _takeResult(operation, callResult)
end


@doc """
	_takeResult(operation, callResult)

Copy the buffers of `callResult`, release it, and turn a failure into an [`ErrorZettelOperation`](@ref).
"""
function _takeResult(operation::AbstractString, callResult::ZettelResult)
	output, diagnosticsText = try
		_copyBuffer(callResult.output), _copyBuffer(callResult.diagnostics)
	finally
		@ccall $(_findSymbol(_getLibrary(), :zettelResultFree))(callResult::ZettelResult)::Cvoid
	end

	diagnostics = _decodeDiagnostics(diagnosticsText)
	callResult.status == 0 || throw(ErrorZettelOperation(operation, callResult.status, diagnostics))
	return output, diagnostics
end


@doc """
	_copyBuffer(buffer)

Copy the bytes of `buffer` to a `String`; the pointer of an empty buffer is null.
"""
@inline _copyBuffer(buffer::ZettelBuffer) = buffer.length == 0 ? "" : unsafe_string(buffer.data, buffer.length)


@doc """
	_decodeDiagnostics(text)

Read the JSON list of messages that comes with every result.
"""
function _decodeDiagnostics(text::String)
	diagnostics = Diagnostic[]
	for message ∈ _readJson(text)
		location = get(message, :location, nothing)
		line = isnothing(location) ? nothing : get(location, :line, nothing)
		column = isnothing(location) ? nothing : get(location, :column, nothing)
		push!(diagnostics, Diagnostic(message.code, Symbol(message.severity), message.message, get(message, :entry, nothing), get(message, :field, nothing), line, column))
	end
	return diagnostics
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_readJson(text)

Read a JSON text that the Rust library wrote.
Given a `String`, `JSON3.read` would first look for a file of that name; given bytes, it does not.
"""
@inline _readJson(text::String) = JSON3.read(codeunits(text))


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	Response

Answer of the Rust library to a request.

# Fields
- `output` [`Maybe{String}`]: bibliography or other text that was written, or `nothing` if the operation writes none
- `report` [`JSON3.Object`]: what the operation found, empty if it reports nothing
- `diagnostics` [`Vector{Diagnostic}`]: messages, none of which is an error that stopped the operation
"""
struct Response
	output::Maybe{String}
	report::JSON3.Object
	diagnostics::Vector{Diagnostic}
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_execute(operation; inputs, options, parse, output)

Do one operation of the Rust library.
The operations, their options, and their reports are listed in the documentation of the Rust crate `zettel-core`, module `operations::execute`.
The diagnostics are returned, not reported: see [`_reportDiagnostics`](@ref).

# Input
- `operation` [`AbstractString`]: name of the operation (e.g. `"sort"`)

# Keywords
- `inputs` [`Vector{<: Tuple{BibliographyFormat, AbstractString}}`]: format and text of each bibliography (default none)
- `options` [`NamedTuple`, `AbstractDict`]: options of the operation, passed on as given (default none)
- `parse` [`NamedTuple`, `AbstractDict`]: how the inputs are read (default none)
- `output` [`NamedTuple`, `AbstractDict`, `Nothing`]: how the result is written; `nothing` leaves the choice to the library (default `nothing`)

# Output
- [`Response`](@ref)

# Exceptions
- [`ErrorZettelLibrary`](@ref) if there is no usable library
- [`ErrorZettelOperation`](@ref) if the operation fails
"""
function _execute(operation::AbstractString; inputs = Tuple{BibliographyFormat, String}[], options = (; ), parse = (; ), output = nothing)
	request = Dict{String, Any}()
	request["protocolVersion"] = _protocolVersion
	request["operation"] = operation
	request["inputs"] = [Dict("format" => _getProtocolName(format), "data" => text) for (format, text) ∈ inputs]
	request["options"] = options
	request["parse"] = parse
	isnothing(output) || (request["output"] = output)

	answer, diagnostics = _callLibrary(operation, :zettelExecute, JSON3.write(request))

	response = _readJson(answer)
	return Response(get(response, :output, nothing), get(response, :report, JSON3.Object()), diagnostics)
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_reportDiagnostics(diagnostics)

Show in a single warning what the user should know after a success: the warnings, and every loss of information.
The expansion of `@string` macros is not reported, since the types of this package never hold macros.
"""
function _reportDiagnostics(diagnostics::Vector{Diagnostic})
	reported = filter(_isReported, diagnostics)
	isempty(reported) && return nothing

	@warn "The bibliography was processed with remarks:\n$(join(_summariseDiagnostics(reported), "\n"))"
	return nothing
end


@doc """
	_isReported(diagnostic)

Whether [`_reportDiagnostics`](@ref) shows `diagnostic`.
"""
function _isReported(diagnostic::Diagnostic)
	diagnostic.code == "convert.lossMacros" && return false
	return diagnostic.severity == :warning || contains(diagnostic.code, ".loss")
end


# ----------------------------------------------------------------------------------------------- #
