# ----------------------------------------------------------------------------------------------- #
#
_entry(key, fields...; type = "article") = ZettelEntry(key, type, OrderedDict{String, String}(fields...))


function _sampleLibrary()
	return ZettelLibrary([
		_entry("mueller2010", "author" => "Müller, Karl", "title" => "Neutrinos", "year" => "2010", "journal" => "Nature"),
		_entry("einstein1905", "author" => "Einstein, Albert", "title" => "On {X}", "year" => "1905", "doi" => "10.1/x"),
		_entry("berg2000", "author" => "van der Berg, Jan Piet and {CERN} and others", "title" => "Books", "year" => "2000"; type = "book"),
	])
end


###################################################################################################
#                                        finding one entry                                        #
###################################################################################################


@testset "findByKey returns the entry itself or nothing" begin
	lib = _sampleLibrary()
	@test (@inferred Union{Nothing, ZettelEntry} findByKey(lib, "berg2000")) === lib["berg2000"]
	@test isnothing(findByKey(lib, "Berg2000"))
	@test isnothing(findByKey(ZettelLibrary(), "a"))
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "findEntryByKey reads one entry of a file" begin
	mktempdir() do directory
		path = joinpath(directory, "library.bib")
		write(path, "@misc{a, title = {First}}\n@misc{b, title = {Second}}\n")

		entry = @inferred Union{Nothing, ZettelEntry} findEntryByKey(path, "b")
		@test getTitle(entry) == "Second"
		@test getTitle(findEntryByKey(BibtexFormat(), path, "a")) == "First"
		@test isnothing(findEntryByKey(path, "B"))
		@test isnothing(findEntryByKey(path, "c"))
		@test_throws ArgumentError findEntryByKey(joinpath(directory, "none.bib"), "a")

		write(path, "@misc{a, title = {First}}\n@misc{a, title = {Second}}\n")
		@test_throws ErrorZettelOperation findEntryByKey(path, "a")

		write(path, "@misc{a, title = ")
		@test_throws ErrorZettelOperation findEntryByKey(path, "a")
	end
end


###################################################################################################
#                                            searching                                            #
###################################################################################################


@testset "searchEntries returns the entries of the library" begin
	lib = _sampleLibrary()
	found = @inferred searchEntries(lib; text = "muller")
	@test only(found) === lib["mueller2010"]
	@test isempty(searchEntries(lib; text = "muller", caseSensitive = true))
	@test only(searchEntries(lib; text = "Albert Einstein")) === lib["einstein1905"]
	@test isempty(searchEntries(lib; text = "Neutrinos", field = "journal"))
	@test only(searchEntries(lib; entryType = "Book")) === lib["berg2000"]
	@test isempty(searchEntries(lib; text = "Neutr", exact = true))
	@test length(searchEntries(lib)) == 3
	@test all(a === b for (a, b) ∈ zip(searchEntries(lib), values(lib)))
	@test isempty(searchEntries(ZettelLibrary()))
	@test isempty(searchEntries(ZettelLibrary(); text = "a"))
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "filterByField matches only entries that have the field" begin
	lib = _sampleLibrary()
	@test only(@inferred filterByField(lib, "journal", "nat")) === lib["mueller2010"]
	@test isempty(filterByField(lib, "journal", "nat"; exact = true))
	@test only(filterByField(lib, "doi", "")) === lib["einstein1905"]
	@test isempty(filterByField(ZettelLibrary(), "doi", ""))
end


###################################################################################################
#                                             sorting                                             #
###################################################################################################


@testset "sort orders by the criteria and shares the entries" begin
	lib = _sampleLibrary()
	sorted = @inferred sort(lib)
	@test collect(keys(sorted)) == ["berg2000", "einstein1905", "mueller2010"]
	@test sorted["berg2000"] === lib["berg2000"]
	@test collect(keys(lib)) == ["mueller2010", "einstein1905", "berg2000"]
	@test collect(keys(sort(lib; by = "year", rev = true))) == ["mueller2010", "berg2000", "einstein1905"]
	@test collect(keys(sort(lib; by = ["type", "year"]))) == ["einstein1905", "mueller2010", "berg2000"]
	@test isempty(sort(ZettelLibrary()))
	@test_logs (:warn, r"sort.unusedCriterion") sort(lib; by = "nothing")
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "sort keeps a crossref parent after its children" begin
	lib = ZettelLibrary([_entry("a", "title" => "Parent"), _entry("b", "crossref" => "a")])
	@test collect(keys(sort(lib))) == ["b", "a"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "sort! mutates the library, and not if it fails" begin
	lib = _sampleLibrary()
	entry = lib["mueller2010"]
	@test (@inferred sort!(lib)) === lib
	@test collect(keys(lib)) == ["berg2000", "einstein1905", "mueller2010"]
	@test lib["mueller2010"] === entry

	invalid = ZettelLibrary([_entry("z", "title" => "a"), _entry("a b", "title" => "b")])
	@test_throws ErrorZettelOperation sort!(invalid)
	@test collect(keys(invalid)) == ["z", "a b"]
end


###################################################################################################
#                                     validation and tidying                                      #
###################################################################################################


@testset "validateLibrary returns its findings without warning" begin
	lib = ZettelLibrary([_entry("a", "crossref" => "none")])
	found = @test_logs validateLibrary(lib)
	@test ! found.valid
	@test any(diagnostic -> diagnostic.code == "validate.missingParent", found.diagnostics)
	@test validateLibrary(ZettelLibrary()).valid
	@inferred validateLibrary(lib)

	mktempdir() do directory
		path = joinpath(directory, "library.bib")
		write(path, "@misc{a, title = {First}}\n@misc{a, title = {Second}}\n")
		@test ! validateLibrary(path).valid
		@test_throws ArgumentError validateLibrary(joinpath(directory, "none.bib"))

		write(path, "@misc{a, title = ")
		@test_throws ErrorZettelOperation validateLibrary(path)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "normaliseLibrary tidies values and leaves its argument alone" begin
	lib = ZettelLibrary([_entry("a", "year" => "2000", "title" => "T", "journal" => "\\apj", "month" => "March", "note" => "")])
	tidy = @inferred normaliseLibrary(lib)
	@test getJournal(tidy["a"]) == "The Astrophysical Journal"
	@test getField(tidy["a"], "month") == "03"
	@test collect(getAllFields(tidy["a"])) == ["title", "journal", "year", "month", "note"]
	@test getField(lib["a"], "month") == "March"

	kept = normaliseLibrary(lib; journals = false, months = nothing, fieldOrder = false, dropEmpty = true)
	@test getJournal(kept["a"]) == "\\apj"
	@test getField(kept["a"], "month") == "March"
	@test ! hasField(kept["a"], "note")

	@test isempty(normaliseLibrary(ZettelLibrary()))
	@test_throws ErrorZettelOperation normaliseLibrary(lib; months = :roman)
end


###################################################################################################
#                                      merging and duplicates                                     #
###################################################################################################


@testset "mergeLibraries reports what it removed and renamed" begin
	original = ZettelLibrary([_entry("a", "title" => "One")])
	revised = ZettelLibrary([_entry("a", "title" => "Two")])

	@test_throws ErrorZettelOperation mergeLibraries(original, revised)
	@test_throws ErrorZettelOperation mergeLibraries()
	@test_throws ArgumentError mergeLibraries(original, original; prefer = :first)
	@test_throws ArgumentError mergeLibraries(original, revised; policy = "error", prefer = :last)
	@test getTitle(mergeLibraries(original, revised; policy = :combine, prefer = :last).library["a"]) == "Two"

	merged = @test_logs @inferred mergeLibraries(original, revised; policy = :rename)
	@test collect(keys(merged.library)) == ["a", "a_2"]
	@test merged.renamed == ["a" => "a_2"]
	@test isempty(merged.removed)

	kept = @test_logs mergeLibraries(original, revised; policy = :keepLast)
	@test getTitle(kept.library["a"]) == "Two"
	@test getTitle(only(kept.removed)) == "One"

	@test isempty(mergeLibraries(ZettelLibrary(), ZettelLibrary()).library)
	@test length(mergeLibraries(original, original).library) == 1
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "mergeLibraries keeps removed entries that share a key" begin
	libraries = [ZettelLibrary([_entry("a", "title" => title, "author" => "Müller, K.")]) for title ∈ ("One", "Two", "Three")]
	merged = mergeLibraries(libraries...; policy = :keepFirst)
	@test getTitle.(merged.removed) == ["Two", "Three"]
	@test getKey.(merged.removed) == ["a", "a"]
	@test getAuthors(merged.removed[1]) == "Müller, K."
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "findDuplicates and deduplicateLibrary" begin
	lib = ZettelLibrary([
		_entry("a", "title" => "T", "doi" => "10.1/x"),
		_entry("b", "title" => "T", "doi" => "10.1/x", "note" => "n"),
	])

	groups = @inferred findDuplicates(lib)
	@test only(groups).keys == ["a", "b"]
	@test :doi ∈ only(groups).reasons
	@test length(findDuplicates(lib; threshold = 1)) == 1
	@test isempty(findDuplicates(ZettelLibrary()))
	@test_throws ErrorZettelOperation findDuplicates(lib; threshold = 2)

	@test_throws ErrorZettelOperation deduplicateLibrary(lib)
	@test_throws ArgumentError deduplicateLibrary(lib; prefer = :first)
	@test_throws ArgumentError deduplicateLibrary(ZettelLibrary(); policy = "error", prefer = :last)
	resolved = @test_logs @inferred deduplicateLibrary(lib; policy = :keepFirst)
	@test collect(keys(resolved.library)) == ["a"]
	@test getKey(only(resolved.removed)) == "b"
	@test resolved.renamed == ["b" => "a"]
	@test getField(deduplicateLibrary(lib; policy = :combine, threshold = 0.9).library["a"], "note") == "n"
	@test isempty(deduplicateLibrary(ZettelLibrary()).library)
end


###################################################################################################
#                                               keys                                              #
###################################################################################################


@testset "generateKeys renames entries and their references" begin
	lib = ZettelLibrary([
		_entry("x", "author" => "Einstein, Albert", "year" => "1905"),
		_entry("y", "crossref" => "x", "author" => "Bohr, Niels", "year" => "1913"),
	])

	generated = @inferred generateKeys(lib)
	@test collect(keys(generated.library)) == ["einstein1905a", "bohr1913a"]
	@test generated.renamed == ["x" => "einstein1905a", "y" => "bohr1913a"]
	@test getField(generated.library["bohr1913a"], "crossref") == "einstein1905a"
	@test collect(keys(lib)) == ["x", "y"]
	@test first(generateKeys(lib; reserved = ["einstein1905a"]).renamed) == ("x" => "einstein1905b")
	@test isempty(generateKeys(ZettelLibrary()).library)
	@test_logs (:warn, r"key.notGenerated") generateKeys(ZettelLibrary([_entry("x", "title" => "T")]))
	@test_throws ErrorZettelOperation generateKeys(lib; scope = :some)
end


###################################################################################################
#                                              people                                             #
###################################################################################################


@testset "getPersons parses a list of names" begin
	entry = _sampleLibrary()["berg2000"]
	people = @inferred getPersons(entry)
	@test [(p.firstName, p.middleName, p.lastName, p.suffix) for p ∈ people] == [("Jan", "Piet", "van der Berg", ""), ("", "", "CERN", ""), ("", "", "others", "")]
	@test isempty(getPersons(entry, "editor"))

	other = _entry("a", "advisor" => "King, Jr., Martin", "author" => "")
	@test only(getPersons(other, "Advisor")).suffix == "Jr."
	@test isempty(getPersons(other))
	@test_throws ErrorZettelOperation getPersons(_entry("a", "author" => "a, b, c, d"))
end


# ----------------------------------------------------------------------------------------------- #
