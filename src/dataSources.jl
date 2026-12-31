export
	DoiSource,
	CrossRefSource,
	DataCiteSource,
	doiSources,
	fetchFromDoiSource


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_requestTimeout

Longest time that one request may take, in seconds.
"""
const _requestTimeout = 30


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_bodyLimit

Largest answer that is read, in bytes.
"""
const _bodyLimit = 16 * 1024 * 1024


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	DoiSource

Abstract supertype of the providers of DOI records that [`fetchFromDoiSource`](@ref) can ask.
"""
abstract type DoiSource
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	CrossRefSource

The Crossref REST API.
"""
struct CrossRefSource <: DoiSource
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	DataCiteSource

The DataCite REST API.
"""
struct DataCiteSource <: DoiSource
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	doiSources()

Names of the providers that [`fetchFromDoiSource`](@ref) accepts.
"""
function doiSources()
	return [_getProviderName(source) for source ∈ (CrossRefSource(), DataCiteSource())]
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_getProviderName(source)

Name of the provider in the requests to the Rust library; a name given as text is passed on as it is.
"""
@inline _getProviderName(::CrossRefSource) = "crossref"
@inline _getProviderName(::DataCiteSource) = "datacite"
@inline _getProviderName(name::AbstractString) = name


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	fetchFromDoiSource(doi; source, userAgent, plusToken, fetcher)
	fetchFromDoiSource(doi, source; userAgent, plusToken, fetcher)

Ask a provider for the record of a DOI and return it as a [`ZettelEntry`](@ref).
The key is made of the first family name and the year, and is not checked against any library.
A warning reports what could not be kept, and a record that names another DOI than the one asked for.
Redirects are not followed, and no e-mail address or environment variable is sent.

# Input
- `doi` [`AbstractString`]: the DOI, possibly with a `doi:` or `https://doi.org/` prefix
- `source` [`DoiSource`, `AbstractString`]: the provider, or its name in [`doiSources`](@ref) (default `"crossref"`)

# Keywords
- `userAgent` [`AbstractString`, `Nothing`]: replaces the default `User-Agent`, which names the program only (default `nothing`)
- `plusToken` [`AbstractString`, `Nothing`]: token of Crossref Metadata Plus, sent to Crossref only (default `nothing`)
- `fetcher` [`Function`]: `fetcher(url, headers)` returns the HTTP status and the body as `Tuple{Int, String}` (default: a request over the network)

# Output
- [`ZettelEntry`](@ref)

# Exceptions
- [`ErrorZettelOperation`](@ref) with status 2 for an unknown provider, an invalid DOI, or an invalid header value; 4 if there is no answer or its HTTP status is not 200; and 1 if the answer is not a record of the provider
- `ArgumentError` if `fetcher` returns something that is not an HTTP status

# Example
```julia
entry = fetchFromDoiSource("10.1038/nphys1170")
entry = fetchFromDoiSource("10.5281/zenodo.25144429", DataCiteSource())
```
"""
function fetchFromDoiSource(doi::AbstractString, source::Union{DoiSource, AbstractString}; userAgent = nothing, plusToken = nothing, fetcher = _sendRequest)
	operation = "fetchFromDoiSource"
	request = JSON3.write((provider = _getProviderName(source), doi = doi, userAgent = userAgent, plusToken = plusToken))

	url, headers = _buildDoiRequest(operation, request)
	status, body = fetcher(url, headers)
	100 ≤ status ≤ 599 || throw(ArgumentError("The fetcher must return an HTTP status from 100 to 599, but it returned $(status)."))

	document, diagnostics = _callLibrary(operation, :zettelParseDoiResponse, request, UInt16(status), String(body))
	response = _execute("parse"; inputs = [(JsonFormat(), document)], output = _nativeOutput)
	_reportDiagnostics([diagnostics; response.diagnostics])
	return only(_decodeEntries(response.output))
end

fetchFromDoiSource(doi::AbstractString; source = CrossRefSource(), kwargs...) = fetchFromDoiSource(doi, source; kwargs...)


@doc """
	_buildDoiRequest(operation, request)

Address and headers of the HTTP request that the Rust library builds for `request`.
The headers may hold a token, so they are never shown.
"""
function _buildDoiRequest(operation::AbstractString, request::String)
	output, _ = _callLibrary(operation, :zettelBuildDoiRequest, request)
	built = _readJson(output)
	url = String(built.url)
	startswith(url, "https://") || throw(ErrorZettelLibrary("The library gave an address that does not use HTTPS: $(url)."))
	headers = Pair{String, String}[name => value for (name, value) ∈ built.headers]
	return url, headers
end


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	_sendRequest(url, headers)

Send a `GET` request and return the HTTP status and the body of the answer; the only place where the package uses the network.
Redirects are not followed, so that a token cannot reach another host.
The credentials of a `.netrc` file are not used.

# Output
- `Tuple{Int, String}`

# Exceptions
- [`ErrorZettelOperation`](@ref) with status 4 if there is no answer, if it takes longer than [`_requestTimeout`](@ref) seconds, or if its body is larger than [`_bodyLimit`](@ref)
"""
function _sendRequest(url::AbstractString, headers::AbstractVector)
	downloader = Downloads.Downloader(; grace = 0)
	downloader.easy_hook = _restrictTransfer
	body = IOBuffer()

	response = Downloads.request(url; method = "GET", headers = headers, output = body, timeout = _requestTimeout, downloader = downloader, throw = false)
	if response isa Downloads.RequestError
		diagnostic = Diagnostic("provider.transport", :error, "the request to $(url) got no answer: $(response.message)", nothing, nothing, nothing, nothing)
		throw(ErrorZettelOperation("fetchFromDoiSource", 4, [diagnostic]))
	end

	return response.status, String(take!(body))
end


@doc """
	_restrictTransfer(easy, info)

Options of the transfer that `Downloads` does not offer as keywords.
"""
function _restrictTransfer(easy, _)
	Downloads.Curl.setopt(easy, Downloads.Curl.CURLOPT_FOLLOWLOCATION, false)
	Downloads.Curl.setopt(easy, Downloads.Curl.CURLOPT_NETRC, Downloads.Curl.CURL_NETRC_IGNORED)
	Downloads.Curl.setopt(easy, Downloads.Curl.CURLOPT_MAXFILESIZE_LARGE, Int64(_bodyLimit))
	return nothing
end


# ----------------------------------------------------------------------------------------------- #
