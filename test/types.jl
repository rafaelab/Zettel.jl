###################################################################################################
#                                             entries                                             #
###################################################################################################


@testset "ZettelEntry: accessors" begin
	entry = buildSampleArticle()

	@test getKey(entry) == "Einstein1905"
	@test getType(entry) == "article"
	@test getTitle(entry) == "Zur Elektrodynamik bewegter Körper"
	@test getAuthors(entry) == "Einstein, A."
	@test getYear(entry) == "1905"
	@test getJournal(entry) == "Annalen der Physik"
	@test getVolume(entry) == "322"
	@test getNumber(entry) == "10"
	@test getPages(entry) == "891-921"
	@test getDOI(entry) == getDoi(entry) == "10.1002/andp.19053221004"
	@test getURL(entry) == getUrl(entry) == ""
	@test getBookTitle(entry) == getBooktitle(entry) == ""
	@test getAbstract(entry) == getPublisher(entry) == getISBN(entry) == getIsbn(entry) == ""

	@test getField(entry, "YEAR") == "1905"
	@test getField(entry, "nonexistent") == ""
	@test hasField(entry, "Author")
	@test ! hasField(entry, "abstract")
	@test collect(getAllFields(entry)) == ["author", "title", "journal", "year", "volume", "number", "pages", "doi"]
	@test (@inferred getField(entry, "title")) isa String
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "ZettelEntry: the constructor only copies and lowers the names" begin
	fields = OrderedDict("DOI" => "10.1000/x", "Journal" => "\\apj", "month" => "jan", "title" => " {T} ")
	entry = ZettelEntry("Key", "article", fields)

	# 2.x expanded journal macros, rewrote months, and reordered the fields here
	@test collect(pairs(entry.fields)) == ["doi" => "10.1000/x", "journal" => "\\apj", "month" => "jan", "title" => " {T} "]
	@test entry.key == "Key"

	fields["title"] = "changed"
	@test getTitle(entry) == " {T} "

	@test_throws ArgumentError ZettelEntry("k", "misc", OrderedDict("Year" => "1", "year" => "2"))
	@test isempty(ZettelEntry("k", "misc").fields)
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "ZettelEntry: dictionaries" begin
	entry = buildSampleArticle()
	dictionary = entryToDict(entry)

	@test dictionary["key"] == "Einstein1905"
	@test dictionary["type"] == "article"
	@test dictionary["fields"]["year"] == "1905"
	@test isSameEntry(ZettelEntry(dictionary), entry)

	fromSymbols = ZettelEntry(Dict(:key => "k", :type => "misc", :fields => Dict(:title => "T")))
	@test getTitle(fromSymbols) == "T"

	lists = Dict("key" => "k", "type" => "article", "fields" => OrderedDict("author" => ["Doe, Jane", " Roe, John ", ""], "externalauthor" => ["Smith, Alan", "Jones, Beth"]))
	listed = ZettelEntry(lists)
	@test getAuthors(listed) == "Doe, Jane and Roe, John"
	@test getField(listed, "externalauthor") == "Smith, Alan and Jones, Beth"

	@test_throws ArgumentError ZettelEntry(Dict("key" => "k", "type" => "misc"))
	@test_throws ArgumentError ZettelEntry(Dict("key" => "k", "type" => "misc", "fields" => "x"))
	@test_throws ArgumentError ZettelEntry(Dict("key" => "k", "type" => "misc", "fields" => Dict(1 => "x")))
	@test_throws ArgumentError ZettelEntry("k", "misc", Dict{Any, Any}(:year => "1", "year" => "2"))
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "ZettelEntry: union and intersect" begin
	left = ZettelEntry("leftKey", "article", OrderedDict("author" => "Einstein, A.", "title" => "Left Title", "year" => "1905", "doi" => "10.1000/left"))
	right = ZettelEntry("rightKey", "book", OrderedDict("title" => "Right Title", "year" => "1910", "url" => "https://example.org"))

	common = intersect(left, right)
	@test (common.key, common.entryType) == ("leftKey", "article")
	@test collect(pairs(common.fields)) == ["title" => "Left Title", "year" => "1905"]

	combined = union(left, right)
	@test (combined.key, combined.entryType) == ("leftKey", "article")
	@test collect(pairs(combined.fields)) == ["author" => "Einstein, A.", "title" => "Right Title", "year" => "1910", "doi" => "10.1000/left", "url" => "https://example.org"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "ZettelEntry: show" begin
	text = sprint(show, buildSampleArticle())
	@test startswith(text, "ZettelEntry [article] Einstein1905\n")
	@test occursin("title: Zur Elektrodynamik bewegter Körper", text)
	@test occursin("author: Einstein, A.", text)
	@test occursin("year: 1905", text)
end


###################################################################################################
#                                            libraries                                            #
###################################################################################################


@testset "ZettelLibrary: collection" begin
	lib = ZettelLibrary()
	@test length(lib) == 0

	push!(lib, buildSampleArticle())
	push!(lib, buildSampleBook())
	@test length(lib) == 2
	@test haskey(lib, "Einstein1905")
	@test ! haskey(lib, "notpresent")
	@test lib["Misner1973"].key == "Misner1973"
	@test_throws KeyError lib["notpresent"]
	@test collect(keys(lib)) == ["Einstein1905", "Misner1973"]
	@test [entry.key for entry ∈ lib] == [entry.key for entry ∈ values(lib)] == ["Einstein1905", "Misner1973"]
	@test occursin("2 entries", sprint(show, lib))

	replacement = ZettelEntry("Einstein1905", "misc")
	push!(lib, replacement)
	@test length(lib) == 2
	@test lib["Einstein1905"] === replacement

	@test pop!(lib, "Einstein1905") === replacement
	@test collect(keys(lib)) == ["Misner1973"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "ZettelLibrary: repeated keys" begin
	# 2.x silently kept the last entry
	@test_throws ArgumentError ZettelLibrary([buildSampleArticle(), buildSampleArticle()])
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "ZettelLibrary: sort" begin
	article = buildSampleArticle()
	book = buildSampleBook()
	lib = ZettelLibrary([book, article])

	sorted = sort(lib)
	@test collect(keys(sorted)) == ["Einstein1905", "Misner1973"]
	@test sorted["Misner1973"] === book
	@test collect(keys(lib)) == ["Misner1973", "Einstein1905"]
	@test collect(keys(sort(lib; by = "year", rev = true))) == ["Misner1973", "Einstein1905"]

	@test sort!(lib) === lib
	@test collect(keys(lib)) == ["Einstein1905", "Misner1973"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "a library collects into entries" begin
	lib = ZettelLibrary([buildSampleArticle(), buildSampleBook()])
	@test eltype(lib) == ZettelEntry
	@test collect(lib) isa Vector{ZettelEntry}
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "entries take any dictionary of text" begin
	fields = Dict{Any, Any}("title" => SubString("A title", 3))
	entry = ZettelEntry(SubString("key1", 1, 3), SubString("miscellany", 1, 4), fields)
	@test (entry.key, entry.entryType, getTitle(entry)) == ("key", "misc", "title")

	@test_throws ArgumentError ZettelEntry("a", "misc", Dict("year" => 2020))
	@test_throws ArgumentError ZettelEntry("a", "misc", Dict("title" => nothing))
end


###################################################################################################
#                                              people                                             #
###################################################################################################


@testset "PersonName" begin
	name = PersonName("Albert", "Einstein")
	@test (name.firstName, name.middleName, name.lastName, name.suffix) == ("Albert", "", "Einstein", "")
	@test PersonName("A", "B", "C").middleName == "B"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "getPersons" begin
	entry = ZettelEntry("k", "article", OrderedDict("author" => "van der Berg, Jr., Hans Peter and {The CMS Collaboration} and Albert Einstein and others", "editor" => "Knuth, Donald E."))
	parts = name -> (name.firstName, name.middleName, name.lastName, name.suffix)

	@test parts.(getPersons(entry)) == [("Hans", "Peter", "van der Berg", "Jr."), ("", "", "The CMS Collaboration", ""), ("Albert", "", "Einstein", ""), ("", "", "others", "")]
	@test parts.(getPersons(entry, "Editor")) == [("Donald", "E.", "Knuth", "")]
	@test getPersons(entry, "translator") == PersonName[]
	@test (@inferred getPersons(entry)) isa Vector{PersonName}
end


###################################################################################################
#                                             formats                                             #
###################################################################################################


@testset "formats" begin
	table = (
		(JsonFormat(), "JSON", ("x.json", "X.JSON"), ("json", )),
		(JsonLinesFormat(), "JSON Lines", ("x.jsonl", ), ("jsonl", )),
		(YamlFormat(), "YAML", ("x.yaml", "x.yml"), ("yaml", "yml")),
		(BibtexFormat(), "BibTeX", ("x.bib", "x.bibtex"), ("bib", " BibTeX ")),
	)

	for (format, displayName, paths, names) ∈ table
		@test format isa BibliographyFormat
		@test formatDisplayName(format) == formatDisplayName(typeof(format)) == displayName
		@test all(path -> identifyBibliographyFormat(path) === format && bibliographyFormat(path) === format, paths)
		@test all(name -> parseBibliographyFormat(name) === format, names)
	end

	@test_throws ArgumentError identifyBibliographyFormat("x.txt")
	@test_throws ArgumentError parseBibliographyFormat("xml")
end


# ----------------------------------------------------------------------------------------------- #
