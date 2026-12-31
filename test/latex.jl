# ----------------------------------------------------------------------------------------------- #
#
const latexTestLibrary = """
@article{Einstein1905,
	author = {Einstein, Albert},
	title = {Zur Elektrodynamik bewegter K{\"o}rper},
	journal = {Annalen der Physik},
	year = {1905},
	doi = {10.1002/andp.19053221004}
}

@book{Misner1973,
	author = {Misner, Charles W. and Thorne, Kip S. and Wheeler, John A.},
	title = {Gravitation},
	publisher = {W. H. Freeman},
	year = {1973}
}
"""


# ----------------------------------------------------------------------------------------------- #
#
function writeLatexFiles(directory::AbstractString, aux::AbstractString; library = "library.bib")
	write(joinpath(directory, library), latexTestLibrary)
	auxPath = joinpath(directory, "paper.aux")
	write(auxPath, aux)
	return auxPath
end


###################################################################################################
#                                          the .aux file                                          #
###################################################################################################


@testset "parseAuxFile reads citations, libraries, and style" begin
	mktempdir() do directory
		auxPath = writeLatexFiles(directory, "\\relax\n\\citation{Misner1973,Einstein1905}\n\\citation{Misner1973}\n\\bibdata{library}\n\\bibstyle{alpha}\n")

		aux = parseAuxFile(auxPath)
		@test aux.citations == ["Misner1973", "Einstein1905"]
		@test aux.bibdata == ["library"]
		@test aux.bibstyle == "alpha"
		@test ! aux.citeAll

		write(auxPath, "\\citation{*}\n")
		aux = parseAuxFile(auxPath)
		@test aux.citeAll
		@test isnothing(aux.bibstyle)
		@test isempty(aux.citations)

		@test_throws ArgumentError parseAuxFile(joinpath(directory, "absent.aux"))
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "included files are read from the tree of the main file" begin
	mktempdir() do directory
		mkpath(joinpath(directory, "chapters"))
		write(joinpath(directory, "chapters", "one.aux"), "\\citation{one}\n\\@input{chapters/two}\n")
		write(joinpath(directory, "chapters", "two.aux"), "\\citation{two}\n\\@input{paper.aux}\n")
		auxPath = joinpath(directory, "paper.aux")
		write(auxPath, "\\@input{chapters/one.aux}\n\\citation{main}\n")

		@test parseAuxFile(auxPath).citations == ["one", "two", "main"]

		write(auxPath, "\\@input{nothing.aux}\n\\citation{main}\n")
		aux = @test_logs (:warn, r"aux\.missingInput") parseAuxFile(auxPath)
		@test aux.citations == ["main"]
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "a refused file does not hide a missing one with a longer name" begin
	mktempdir() do parent
		directory = joinpath(parent, "project")
		mkpath(directory)
		write(joinpath(parent, "outside.aux"), "")
		auxPath = joinpath(directory, "paper.aux")
		write(auxPath, "\\@input{../outside}\n\\@input{../outside_absent}\n")

		@test_logs (:warn, r"aux\.outsideDirectory.*\n.*aux\.missingInput.*outside_absent") parseAuxFile(auxPath)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "a refused name that the Rust library escapes is reported once" begin
	# Windows allows neither character in a file name
	if ! Sys.iswindows()
		mktempdir() do parent
			directory = joinpath(parent, "project")
			mkpath(directory)
			auxPath = joinpath(directory, "paper.aux")
			bblPath = joinpath(directory, "paper.bbl")
			write(joinpath(directory, "library.bib"), latexTestLibrary)

			for name ∈ ("a\"b.aux", "a\\b.aux")
				write(joinpath(parent, name), "")
				write(auxPath, "\\@input{../$(name)}\n\\citation{Einstein1905}\n\\bibdata{library}\n")
				for call ∈ (() -> parseAuxFile(auxPath), () -> writeBblFromAux(auxPath; outputPath = bblPath))
					logger = Test.TestLogger()
					Base.CoreLogging.with_logger(call, logger)
					message = only(logger.logs).message
					@test occursin("aux.outsideDirectory", message)
					@test ! occursin("aux.missingInput", message)
				end
			end
		end
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "included files outside the tree of the main file are not read" begin
	mktempdir() do parent
		directory = joinpath(parent, "project")
		mkpath(directory)
		outside = joinpath(parent, "outside.aux")
		write(outside, "\\citation{secret}\n")
		# a sibling whose name starts with that of the directory
		mkpath(joinpath(parent, "project2"))
		write(joinpath(parent, "project2", "outside.aux"), "\\citation{secret}\n")

		names = ["../outside.aux", "../outside", outside, "../project2/outside.aux"]
		if ! Sys.iswindows()
			symlink(outside, joinpath(directory, "link.aux"))
			symlink(parent, joinpath(directory, "up"))
			append!(names, ["link.aux", "up/outside.aux"])
		end

		auxPath = joinpath(directory, "paper.aux")
		for name ∈ names
			write(auxPath, "\\@input{$(name)}\n\\citation{main}\n")
			aux = @test_logs (:warn, r"aux\.outsideDirectory") parseAuxFile(auxPath)
			@test aux.citations == ["main"]
		end
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "nesting of included files is bounded" begin
	mktempdir() do directory
		for idx ∈ 1 : 40
			write(joinpath(directory, "f$(idx).aux"), "\\@input{f$(idx + 1).aux}\n")
		end
		@test_throws ArgumentError parseAuxFile(joinpath(directory, "f1.aux"))
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "an included name that the system refuses counts as missing" begin
	mktempdir() do directory
		auxPath = joinpath(directory, "paper.aux")
		write(auxPath, "\\@input{$(repeat("x", 5000))}\n\\citation{main}\n")
		aux = @test_logs (:warn, r"aux\.missingInput") parseAuxFile(auxPath)
		@test aux.citations == ["main"]
	end
end


###################################################################################################
#                                          the .bbl file                                          #
###################################################################################################


@testset "writeBblFromAux follows the style" begin
	mktempdir() do directory
		auxPath = writeLatexFiles(directory, "\\citation{Misner1973,Einstein1905}\n\\bibdata{library}\n\\bibstyle{unsrt}\n")
		bblPath = joinpath(directory, "paper.bbl")

		result = writeBblFromAux(auxPath)
		@test result.outputPath == bblPath
		@test result.usedKeys == ["Misner1973", "Einstein1905"]
		@test result.absent == String[]
		text = read(bblPath, String)
		@test findfirst("Misner1973", text) < findfirst("Einstein1905", text)

		writeBblFromAux(auxPath; style = "plain")
		text = read(bblPath, String)
		@test findfirst("Einstein1905", text) < findfirst("Misner1973", text)

		writeBblFromAux(auxPath; style = "alpha")
		@test occursin("\\bibitem[Ein05]{Einstein1905}", read(bblPath, String))
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "writeBblFromAux reports absent keys and writes only after a success" begin
	mktempdir() do directory
		auxPath = writeLatexFiles(directory, "\\citation{Einstein1905,nobody}\n\\bibdata{library}\n")
		bblPath = joinpath(directory, "out.bbl")

		result = @test_logs (:warn, r"bbl\.absent") writeBblFromAux(auxPath; outputPath = bblPath)
		@test result.usedKeys == ["Einstein1905"]
		@test result.absent == ["nobody"]

		write(bblPath, "old")
		@test_throws ErrorZettelOperation writeBblFromAux(auxPath; outputPath = bblPath, style = "nonsense")
		write(auxPath, "\\abx@aux@cite{0}{Einstein1905}\n")
		@test_throws ErrorZettelOperation writeBblFromAux(auxPath; outputPath = bblPath, libraryFiles = [joinpath(directory, "library.bib")])
		@test_logs (:warn, r"aux\.biblatex") begin
			@test_throws ArgumentError writeBblFromAux(auxPath; outputPath = bblPath)
		end
		@test read(bblPath, String) == "old"
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "an input is never overwritten" begin
	mktempdir() do directory
		auxPath = writeLatexFiles(directory, "\\@input{one.aux}\n\\citation{Misner1973}\n\\bibdata{library}\n")
		includedPath = joinpath(directory, "one.aux")
		libraryPath = joinpath(directory, "library.bib")
		bblPath = joinpath(directory, "paper.bbl")
		write(includedPath, "\\citation{Einstein1905}\n")
		write(bblPath, "\\bibitem{Misner1973}\n")
		contents = path -> read(path, String)
		before = contents.([auxPath, includedPath, libraryPath, bblPath])

		for path ∈ (auxPath, includedPath, libraryPath)
			@test_throws ArgumentError writeBblFromAux(auxPath; outputPath = path)
		end
		@test_throws ArgumentError writeBibFromBbl(bblPath, libraryPath, libraryPath)
		@test contents.([auxPath, includedPath, libraryPath, bblPath]) == before
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "writeBblFromAux finds the libraries" begin
	mktempdir() do directory
		auxPath = writeLatexFiles(directory, "\\citation{*}\n\\bibdata{library}\n\\bibstyle{unsrt}\n")
		@test writeBblFromAux(auxPath).usedKeys == ["Einstein1905", "Misner1973"]

		# `.json` is preferred to `.bib`
		write(joinpath(directory, "library.json"), """[{"key": "fromJson", "type": "misc", "fields": {"title": "T"}}]""")
		@test writeBblFromAux(auxPath).usedKeys == ["fromJson"]

		# given files, separated by commas in one element
		write(joinpath(directory, "other.yaml"), "- key: fromYaml\n  type: misc\n  fields:\n    title: T\n")
		paths = string(joinpath(directory, "library.json"), ", ", joinpath(directory, "other.yaml"))
		@test writeBblFromAux(auxPath; libraryFiles = [paths]).usedKeys == ["fromJson", "fromYaml"]
		@test writeBblFromAux(auxPath; libraryFiles = paths).usedKeys == ["fromJson", "fromYaml"]

		# a file with a comma in its name
		withComma = joinpath(directory, "a, b.yaml")
		cp(joinpath(directory, "other.yaml"), withComma)
		@test writeBblFromAux(auxPath; libraryFiles = [withComma]).usedKeys == ["fromYaml"]

		for none ∈ (String[], [], "", " , ")
			@test_throws ArgumentError writeBblFromAux(auxPath; libraryFiles = none)
		end

		write(auxPath, "\\citation{a}\n\\bibdata{absent}\n")
		@test_throws ArgumentError writeBblFromAux(auxPath)
		write(auxPath, "\\citation{a}\n")
		@test_throws ArgumentError writeBblFromAux(auxPath)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "parseBblKeys lists each key once" begin
	mktempdir() do directory
		bblPath = joinpath(directory, "paper.bbl")
		write(bblPath, "\\begin{thebibliography}{2}\n\\bibitem[{Einstein(1905)}]{Einstein1905}\nA.\n\\bibitem{Misner1973}\nB.\n\\bibitem{Einstein1905}\n\\end{thebibliography}\n")
		@test parseBblKeys(bblPath) == ["Einstein1905", "Misner1973"]

		write(bblPath, "")
		@test parseBblKeys(bblPath) == String[]
		@test_throws ArgumentError parseBblKeys(joinpath(directory, "absent.bbl"))
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "writeBibFromBbl extracts the cited entries" begin
	mktempdir() do directory
		libraryPath = joinpath(directory, "library.bib")
		write(libraryPath, latexTestLibrary)
		bblPath = joinpath(directory, "paper.bbl")
		write(bblPath, "\\bibitem{Misner1973}\n\\bibitem{nobody}\n")

		outputPath = joinpath(directory, "used.bib")
		result = writeBibFromBbl(bblPath, libraryPath, outputPath)
		@test result.present == ["Misner1973"]
		@test result.absent == ["nobody"]
		text = read(outputPath, String)
		@test occursin("Misner1973", text)
		@test ! occursin("Einstein1905", text)
		@test (@inferred writeBibFromBbl(bblPath, libraryPath, outputPath)).absent == ["nobody"]

		macroPath = joinpath(directory, "macro.bib")
		write(macroPath, "@string{pub = {W. H. Freeman}}\n@book{Misner1973, title = {Gravitation}, publisher = pub}\n")
		writeBibFromBbl(bblPath, macroPath, outputPath)
		@test occursin("publisher = pub", read(outputPath, String))

		jsonPath = joinpath(directory, "used.json")
		writeBibFromBbl(bblPath, libraryPath, jsonPath)
		@test collect(keys(loadLibrary(jsonPath))) == ["Misner1973"]

		# JSON in the layout of 2.x cannot hold a preamble
		write(libraryPath, "@preamble{\"x\"}\n" * latexTestLibrary)
		write(jsonPath, "old")
		@test_throws ErrorZettelOperation writeBibFromBbl(bblPath, libraryPath, jsonPath)
		@test read(jsonPath, String) == "old"
		@test_logs (:warn, ) writeBibFromBbl(bblPath, libraryPath, jsonPath; allowLoss = :all)
	end
end


# ----------------------------------------------------------------------------------------------- #
