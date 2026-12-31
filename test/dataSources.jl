# ----------------------------------------------------------------------------------------------- #
#
const crossrefTestRecord = """{"status": "ok", "message": {"DOI": "10.1000/cr", "type": "journal-article", "title": ["CR Title"], "container-title": ["Journal of Testing"], "author": [{"family": "Smith", "given": "Jane"}], "published": {"date-parts": [[2024]]}}}"""


# ----------------------------------------------------------------------------------------------- #
#
const dataCiteTestRecord = """{"data": {"attributes": {"doi": "10.1000/dc", "types": {"resourceTypeGeneral": "JournalArticle"}, "creators": [{"familyName": "Jones", "givenName": "Ada"}], "titles": [{"title": "DC Title"}], "publicationYear": 2020}}}"""


# ----------------------------------------------------------------------------------------------- #
#
answerWith(status::Int, body::String) = (url, headers) -> (status, body)


# ----------------------------------------------------------------------------------------------- #
#
function captureError(call::Function)
	try
		call()
	catch exception
		return exception
	end
	return nothing
end


###################################################################################################
#                                           DOI records                                           #
###################################################################################################


@testset "DOI records of both providers become entries" begin
	@test doiSources() == ["crossref", "datacite"]

	for source ∈ ("crossref", CrossRefSource())
		entry = fetchFromDoiSource("10.1000/cr", source; fetcher = answerWith(200, crossrefTestRecord))
		@test getKey(entry) == "Smith2024"
		@test getType(entry) == "article"
		@test getField(entry, "title") == "CR Title"
		@test getField(entry, "journal") == "Journal of Testing"
	end

	for source ∈ ("datacite", DataCiteSource())
		entry = fetchFromDoiSource("10.1000/dc", source; fetcher = answerWith(200, dataCiteTestRecord))
		@test getKey(entry) == "Jones2020"
		@test getField(entry, "title") == "DC Title"
	end

	@test getField(fetchFromDoiSource("10.1000/cr"; fetcher = answerWith(200, crossrefTestRecord)), "title") == "CR Title"
	@test getField(fetchFromDoiSource("10.1000/dc"; source = "datacite", fetcher = answerWith(200, dataCiteTestRecord)), "title") == "DC Title"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "the address and the headers are passed to the fetcher" begin
	seenUrl = Ref("")
	seenHeaders = Ref(Pair{String, String}[])
	function captureRequest(url, headers)
		seenUrl[] = url
		seenHeaders[] = headers
		return (200, crossrefTestRecord)
	end

	fetchFromDoiSource("10.1000/cr"; fetcher = captureRequest, userAgent = "ZettelTest/0.1", plusToken = "abc123")
	@test startswith(seenUrl[], "https://api.crossref.org/works/10.1000")
	headers = Dict(seenHeaders[])
	@test headers["User-Agent"] == "ZettelTest/0.1"
	@test headers["Crossref-Plus-API-Token"] == "Bearer abc123"

	fetchFromDoiSource("10.1000/cr"; fetcher = captureRequest)
	@test startswith(Dict(seenHeaders[])["User-Agent"], "zettel/")
	@test ! haskey(Dict(seenHeaders[]), "Crossref-Plus-API-Token")
	@test ! occursin("mailto", seenUrl[])
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "a record with another DOI gives a warning" begin
	entry = @test_logs (:warn, r"provider\.doiMismatch") fetchFromDoiSource("10.1000/other"; fetcher = answerWith(200, crossrefTestRecord))
	@test getKey(entry) == "Smith2024"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "the answer of the fetcher is checked" begin
	body = SubString(crossrefTestRecord * " ", 1, lastindex(crossrefTestRecord))
	@test getKey(fetchFromDoiSource("10.1000/cr"; fetcher = (url, headers) -> (200, body))) == "Smith2024"
	for status ∈ (-1, 0, 99, 600, 70000)
		@test_throws ArgumentError fetchFromDoiSource("10.1000/cr"; fetcher = answerWith(status, "{}"))
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "failures have a status and do not show the token" begin
	token = "s3cretToken"
	cases = [
		(() -> fetchFromDoiSource("10.1000/cr"; fetcher = answerWith(404, "not found"), plusToken = token), 4, "provider.status"),
		(() -> fetchFromDoiSource("10.1000/dc", DataCiteSource(); fetcher = answerWith(404, "not found"), plusToken = token), 4, "provider.status"),
		(() -> fetchFromDoiSource("10.1000/cr"; fetcher = answerWith(200, "{"), plusToken = token), 1, "provider.invalidJson"),
		(() -> fetchFromDoiSource("10.1000/dc", DataCiteSource(); fetcher = answerWith(200, "{}"), plusToken = token), 1, "provider.missingObject"),
		(() -> fetchFromDoiSource("not a DOI"; fetcher = answerWith(200, "{}"), plusToken = token), 2, "provider.invalidDoi"),
		(() -> fetchFromDoiSource("10.1000/cr", "unknown"; fetcher = answerWith(200, "{}"), plusToken = token), 2, "provider.unknownProvider"),
		(() -> fetchFromDoiSource("10.1000/cr"; fetcher = answerWith(200, "{}"), plusToken = token * "\nX: y"), 2, "provider.invalidHeader"),
	]

	for (call, status, code) ∈ cases
		exception = captureError(call)
		@test exception isa ErrorZettelOperation
		@test exception.status == status
		@test any(diagnostic -> diagnostic.code == code, exception.diagnostics)
		@test ! occursin(token, sprint(showerror, exception))
		@test ! occursin(token, repr(exception))
	end
end


# ----------------------------------------------------------------------------------------------- #
