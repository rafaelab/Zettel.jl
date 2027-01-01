###################################################################################################
#                                               text                                              #
###################################################################################################


const bibliographyFormats = (BibtexFormat(), JsonFormat(), JsonLinesFormat(), YamlFormat())


# ----------------------------------------------------------------------------------------------- #
#
@testset "round trip: every format and profile" begin
	lib = ZettelLibrary([buildSampleArticle(), buildSampleBook()])

	for format ∈ bibliographyFormats, profile ∈ (:zettelJl2, :version1)
		text = renderBibliography(format, lib; profile = profile)
		back = parseBibliography(format, text)

		# BibTeX may order the fields anew
		@test collect(keys(back)) == ["Einstein1905", "Misner1973"]
		@test all(entry -> entry.fields == lib[entry.key].fields, back)
		@test back["Misner1973"].entryType == "book"
	end

	# the other formats give back exactly what they were given
	for format ∈ bibliographyFormats[2 : end], profile ∈ (:zettelJl2, :version1)
		@test isSameLibrary(parseBibliography(format, renderBibliography(format, lib; profile = profile)), lib)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "layout of the two profiles" begin
	lib = ZettelLibrary([ZettelEntry("a", "misc", OrderedDict("author" => "Doe, Jane"))])

	@test first(JSON3.read(renderBibliography(JsonFormat(), lib))).fields.author == ["Doe, Jane"]
	person = only(JSON3.read(renderBibliography(JsonFormat(), lib; profile = :version1)).entries).fields.author
	@test only(person).family == "Doe"
	@test only(person).given == "Jane"
	@test length(split(strip(renderBibliography(JsonLinesFormat(), lib)), '\n')) == 1
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "empty libraries" begin
	for format ∈ bibliographyFormats
		@test length(parseBibliography(format, renderBibliography(format, ZettelLibrary()))) == 0
	end
	@test length(parseBibliography(BibtexFormat(), "")) == 0
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "repeated keys" begin
	text = "@misc{a, year = 2020} @misc{b, title = {x}} @misc{a, year = 2021} @misc{c, year = 1} @misc{c, year = 1}"
	readYears = (; kwargs...) -> [(entry.key, getYear(entry)) for entry ∈ parseBibliography(BibtexFormat(), text; kwargs...)]

	@test_throws ErrorZettelOperation readYears()
	@test_throws ErrorZettelOperation readYears(; policy = :combine)
	@test_throws ErrorZettelOperation readYears(; policy = :nonsense)
	@test_throws ArgumentError readYears(; prefer = :first)
	@test readYears(; policy = :keepFirst) == [("a", "2020"), ("b", ""), ("c", "1")]
	# the entry that is kept stays where it was written
	@test readYears(; policy = :keepLast) == [("b", ""), ("a", "2021"), ("c", "1")]
	@test readYears(; policy = :rename) == [("a", "2020"), ("b", ""), ("a_2", "2021"), ("c", "1")]
	@test readYears(; policy = :combine, prefer = :first) == [("a", "2020"), ("b", ""), ("c", "1")]
	@test readYears(; policy = :combine, prefer = :last) == [("a", "2021"), ("b", ""), ("c", "1")]

	records = """[{"key":"a","type":"misc","fields":{"year":"1"}},{"key":"a","type":"misc","fields":{"year":"2"}}]"""
	@test_throws ErrorZettelOperation parseBibliography(JsonFormat(), records)
	@test collect(keys(parseBibliography(JsonFormat(), records; policy = :rename))) == ["a", "a_2"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "keys that differ only in case survive a round trip" begin
	lib = ZettelLibrary([ZettelEntry("Foo", "misc", OrderedDict("year" => "1")), ZettelEntry("foo", "misc", OrderedDict("year" => "2"))])

	for format ∈ bibliographyFormats
		text = renderBibliography(format, lib)
		@test isSameLibrary(parseBibliography(format, text), lib)
		@test length(parseBibliography(format, text; policy = :keepFirst)) == 1
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "a file whose name is JSON text is not opened" begin
	mktempdir() do directory
		cd(directory) do
			write("[]", "not JSON")
			@test length(parseBibliography(BibtexFormat(), "")) == 0
		end
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "warnings and malformed input" begin
	@test_logs parseBibliography(BibtexFormat(), "@string{x = {y}} @misc{a, note = x}")
	@test_logs (:warn, r"name\.ambiguous") parseBibliography(JsonFormat(), """[{"key":"a","type":"misc","fields":{"author":["Max Planck Society"]}}]""")
	@test_logs parseBibliography(JsonFormat(), """[{"key":"a","type":"misc","fields":{"author":["CMS Collaboration"]}}]""")
	@test_logs (:warn, r"loss") parseBibliography(BibtexFormat(), "@preamble{\"x\"} @misc{a}")

	broken = "@article{a, title = {x} year = 2020}\n@misc{b, title = {y}}"
	@test_throws ErrorZettelOperation parseBibliography(BibtexFormat(), broken)
	lib = @test_logs (:warn, r"bibtex") match_mode = :any parseBibliography(BibtexFormat(), broken; permissive = true)
	@test haskey(lib, "b")

	@test_throws ErrorZettelOperation parseBibliography(JsonFormat(), "{")
	@test_throws ErrorZettelOperation parseBibliography(YamlFormat(), "- [")
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "one entry from a string" begin
	entry = buildSampleArticle()

	for format ∈ bibliographyFormats
		back = entryFromString(entryToString(entry, format), format)
		@test back.key == entry.key
		@test getTitle(back) == getTitle(entry)
		@test_throws ArgumentError entryFromString(renderBibliography(format, ZettelLibrary([entry, buildSampleBook()])), format)
		@test_throws ArgumentError entryFromString(renderBibliography(format, ZettelLibrary()), format)
	end

	# 2.x wrote a bare object for one entry
	@test getYear(entryFromString("""{"key":"a","type":"misc","fields":{"year":"2020"}}""", JsonFormat())) == "2020"
	@test getYear(entryFromString("key: a\ntype: misc\nfields:\n  year: '2020'\n", YamlFormat())) == "2020"
	@test (@inferred entryFromString("@misc{a}", BibtexFormat())) isa ZettelEntry
end


###################################################################################################
#                                              files                                              #
###################################################################################################


@testset "files" begin
	lib = ZettelLibrary([buildSampleArticle(), buildSampleBook()])

	mktempdir() do directory
		for extension ∈ ("json", "jsonl", "yaml", "yml", "bib", "bibtex")
			path = joinpath(directory, "library.$(extension)")
			@test isnothing(saveLibrary(lib, path))
			format = identifyBibliographyFormat(path)
			@test collect(keys(loadLibrary(path))) == ["Einstein1905", "Misner1973"]
			@test isSameLibrary(readBibliography(format, path), loadLibrary(path))
			@test read(path, String) == renderBibliography(format, lib)
			@test_throws ArgumentError readEntry(format, path)

			single = joinpath(directory, "single.$(extension)")
			writeBibliography(format, ZettelLibrary([buildSampleBook()]), single)
			@test readEntry(format, single).key == "Misner1973"
		end

		@test_throws ArgumentError loadLibrary(joinpath(directory, "none.json"))
		@test_throws ArgumentError loadLibrary(joinpath(directory, "library.txt"))
		@test_throws ArgumentError saveLibrary(lib, joinpath(directory, "library.txt"))
		@test_throws ArgumentError saveLibrary(lib, joinpath(directory, "none", "library.bib"))

		latin1 = joinpath(directory, "latin1.bib")
		write(latin1, UInt8[codeunits("@misc{a, title = {M")..., 0xfc, codeunits("ller}}")...])
		@test_throws ArgumentError loadLibrary(latin1)

		@test (@inferred loadLibrary(joinpath(directory, "library.bib"))) isa ZettelLibrary
		@test (@inferred renderBibliography(BibtexFormat(), lib)) isa String
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "a failed write leaves the file unchanged" begin
	lib = ZettelLibrary([ZettelEntry("a", "misc", OrderedDict("note" => "a}b"))])

	mktempdir() do directory
		path = joinpath(directory, "library.bib")
		write(path, "old")

		@test_throws ErrorZettelOperation saveLibrary(lib, path)
		@test read(path, String) == "old"

		@test_logs (:warn, r"convert\.lossBraces") saveLibrary(lib, path; allowLoss = :all)
		@test read(path, String) ≠ "old"
		@test readdir(directory) == ["library.bib"]

		mkdir(joinpath(directory, "folder.bib"))
		@test_throws ArgumentError saveLibrary(lib, joinpath(directory, "folder.bib"); allowLoss = :all)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "replacing a file keeps its permissions and symbolic links" begin
	lib = ZettelLibrary([buildSampleBook()])

	if ! Sys.iswindows()
		mktempdir() do directory
			path = joinpath(directory, "library.bib")
			link = joinpath(directory, "link.bib")
			write(path, "old")
			chmod(path, 0o640)
			symlink(path, link)

			saveLibrary(lib, link)
			@test islink(link)
			@test filemode(path) & 0o777 == 0o640
			@test collect(keys(loadLibrary(path))) == ["Misner1973"]
		end
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "white space at the ends is accepted with a warning" begin
	lib = ZettelLibrary([ZettelEntry("a", "misc", OrderedDict("note" => " x "))])

	@test_logs (:warn, r"convert\.lossWhitespace") renderBibliography(BibtexFormat(), lib)
	@test_throws ErrorZettelOperation renderBibliography(BibtexFormat(), lib; allowLoss = String[])
end


###################################################################################################
#                                            conversion                                           #
###################################################################################################


@testset "convertBibliography: accents follow the BibTeX input unless texAccents says otherwise" begin
	commands = raw"@misc{a, title = {K\\\"orper $\alpha$}}"
	letters = raw"@misc{a, title = {Körper $\alpha$}}"
	asCommands = raw"K{\\\"o}rper $\alpha$"
	asLetters = raw"Körper $\alpha$"

	mktempdir() do directory
		input = joinpath(directory, "input.bib")
		output = joinpath(directory, "output.bib")
		# the text of the file is compared, since reading it back would decode the commands
		function convertText(text; kwargs...)
			write(input, text)
			convertBibliography(input, output; kwargs...)
			return read(output, String)
		end

		@test occursin(asCommands, convertText(commands))
		@test occursin(asLetters, convertText(letters))
		for text ∈ (commands, letters)
			@test occursin(asCommands, convertText(text; texAccents = true))
			@test occursin(asLetters, convertText(text; texAccents = false))
		end

		# one typed letter keeps the whole file in UTF-8
		@test occursin("author = {Müller, A.}", convertText("@misc{a, author = {M\\\"uller, A.}, title = {Körper}}"))

		json = joinpath(directory, "output.json")
		for text ∈ (commands, letters)
			write(input, text)
			convertBibliography(input, json)
			@test only(JSON3.read(read(json, String))).fields.title == asLetters
		end

		# the entries that a `.bbl` file cites keep the spelling of the library, too
		bbl = joinpath(directory, "paper.bbl")
		write(bbl, "\\begin{thebibliography}{1}\n\\bibitem{a}\n\\end{thebibliography}\n")
		for (text, expected) ∈ ((commands, asCommands), (letters, asLetters))
			write(input, text)
			writeBibFromBbl(bbl, input, output)
			@test occursin(expected, read(output, String))
		end
	end

	# a library does not keep the spelling of its file
	lib = parseBibliography(BibtexFormat(), letters)
	@test occursin(asCommands, renderBibliography(BibtexFormat(), lib))
	@test occursin(asLetters, renderBibliography(BibtexFormat(), lib; texAccents = false))
end


@testset "convertBibliography" begin
	source = "@preamble{\"\\newcommand{\\x}{y}\"}\n@string{foo = {Foo Journal}}\n@article{a, author = {Doe, Jane}, journal = foo}\n"

	mktempdir() do directory
		input = joinpath(directory, "input.bib")
		output = joinpath(directory, "output.json")
		write(input, source)
		write(output, "old")

		# the layout of 2.x holds no preamble
		@test_throws ErrorZettelOperation convertBibliography(input, output)
		@test read(output, String) == "old"

		# `@test_logs` without patterns would forbid the warning about what is lost
		@test_logs (:warn, r"loss") match_mode = :any convertBibliography(input, output; allowLoss = :all)
		@test only(JSON3.read(read(output, String))).fields.journal == "Foo Journal"

		full = joinpath(directory, "full.json")
		again = joinpath(directory, "again.bib")
		@test convertBibliography(input, full; profile = :version1, macros = :keep) == full
		convertBibliography(full, again, JsonFormat(), BibtexFormat(); macros = :keep)
		text = read(again, String)
		@test occursin("@preamble", text)
		@test occursin("@string", text)
		@test occursin("journal = foo", text)

		# macros are kept by default where the output can hold them
		convertBibliography(input, again)
		@test occursin("@string", read(again, String))
		convertBibliography(input, again; macros = :expand)
		@test ! occursin("@string", read(again, String))
		convertBibliography(input, full; profile = :version1)
		@test occursin("Foo Journal", read(full, String))
		convertBibliography(full, again)
		@test occursin("journal = foo", read(again, String))

		# JSON Lines holds no macros, whatever the profile
		lines = joinpath(directory, "lines.jsonl")
		write(again, "@string{foo = {Foo Journal}}\n@article{a, journal = foo}\n")
		convertBibliography(again, lines; profile = :version1)
		@test occursin("Foo Journal", read(lines, String))
		convertBibliography(full, again)

		# in place
		convertBibliography(again, again)
		@test occursin("journal = foo", read(again, String))

		@test_throws ArgumentError convertBibliography(joinpath(directory, "none.bib"), output)
		@test_throws ArgumentError convertBibliography(input, joinpath(directory, "x.txt"))

		write(input, "@misc{a, title = {x} year = 2020}\n@misc{b}\n")
		@test_throws ErrorZettelOperation convertBibliography(input, again)
		@test_logs (:warn, ) match_mode = :any convertBibliography(input, again; permissive = true)
		@test occursin("@misc{b", read(again, String))
	end
end


# ----------------------------------------------------------------------------------------------- #
