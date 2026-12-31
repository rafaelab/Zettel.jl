###################################################################################################
#                                       loading the library                                       #
###################################################################################################


# a process loads the library once, so the failures before loading need a process of their own
function runChildProcess(code::AbstractString, arguments::String...)
	command = `$(Base.julia_cmd()) --startup-file=no --project=$(dirname(Base.active_project())) -e $(code) -- $(arguments)`
	return readchomp(command)
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "bindings: failures to load, and recovery" begin
	code = raw"""
		using Zettel, Libdl
		right, directory = ARGS
		notLibrary = joinpath(directory, "text." * Libdl.dlext)
		write(notLibrary, "not a library")
		otherLibrary = first(filter(path -> occursin("libjulia", basename(path)), Libdl.dllist()))

		function report()
			try
				parseBibliography(BibtexFormat(), "@misc{a}")
				println("loaded")
			catch exception
				println(typeof(exception), " | ", replace(sprint(showerror, exception), '\n' => ' '))
			end
		end

		println("using")
		if ! isfile(joinpath(pkgdir(Zettel), "Artifacts.toml"))
			delete!(ENV, "ZETTEL_LIBRARY")
			report()
		else
			println("ErrorZettelLibrary | no compiled library")
		end
		for path ∈ (joinpath(directory, "missing"), directory, notLibrary, otherLibrary, right, notLibrary)
			ENV["ZETTEL_LIBRARY"] = path
			report()
		end
	"""

	lines = mktempdir() do directory
		return split(runChildProcess(code, Zettel._findLibrary(), directory), '\n')
	end

	@test length(lines) == 8
	@test lines[1] == "using"
	@test all(line -> startswith(line, "ErrorZettelLibrary | "), lines[2 : 6])
	@test occursin("no compiled library", lines[2])
	@test occursin("is not a file", lines[3])
	@test occursin("is not a file", lines[4])
	@test occursin("cannot be loaded", lines[5])
	@test occursin("zettelAbiVersion", lines[6])
	# the right path is accepted after the failures, and the library then stays
	@test lines[7 : 8] == ["loaded", "loaded"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "bindings: a missing function" begin
	parseBibliography(BibtexFormat(), "@misc{a}")
	@test_throws ErrorZettelLibrary Zettel._callLibrary("none", :zettelNoSuchFunction, "{}")
end


###################################################################################################
#                                             calling                                             #
###################################################################################################


@testset "bindings: repeated and concurrent calls" begin
	text = "@misc{a, title = {Körper}}"

	@test all(idx -> getTitle(parseBibliography(BibtexFormat(), text)["a"]) == "Körper", 1 : 500)

	tasks = [Threads.@spawn(getTitle(parseBibliography(BibtexFormat(), "@misc{a, title = {$(idx)}}")["a"])) for idx ∈ 1 : 100]
	@test fetch.(tasks) == string.(1 : 100)
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "bindings: the seam" begin
	response = @inferred Zettel._execute("parse"; inputs = [(BibtexFormat(), "@misc{a}")], output = Zettel._nativeOutput)
	@test response.output isa String

	exception = try
		Zettel._execute("noSuchOperation")
	catch exception
		exception
	end
	@test exception isa ErrorZettelOperation
	@test exception.status == 2
	@test startswith(first(exception.diagnostics).code, "request.")
end


###################################################################################################
#                                            exceptions                                           #
###################################################################################################


@testset "showerror" begin
	@test sprint(showerror, ErrorZettelLibrary("broken")) == "ErrorZettelLibrary: broken"

	diagnostic = Diagnostic("some.code", :error, "it is wrong", "k", "year", 3, 7)
	@test sprint(show, diagnostic) == "some.code: it is wrong (entry \"k\", field \"year\", line 3, column 7)"
	@test sprint(show, Diagnostic("c", :info, "m", nothing, nothing, nothing, nothing)) == "c: m"

	diagnostics = [Diagnostic("code.$(idx)", :error, "m", nothing, nothing, nothing, nothing) for idx ∈ 1 : 25]
	push!(diagnostics, Diagnostic("code.warning", :warning, "m", nothing, nothing, nothing, nothing))
	text = sprint(showerror, ErrorZettelOperation("merge", 1, diagnostics))

	@test occursin("\"merge\" failed with status 1", text)
	@test occursin("code.20:", text)
	@test ! occursin("code.21:", text)
	@test ! occursin("code.warning", text)
	@test endswith(text, "… and 5 more")
end


# ----------------------------------------------------------------------------------------------- #
