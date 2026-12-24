# ----------------------------------------------------------------------------------------------- #
#
@testset "forceKey: key validation" begin
	@test Zettel.checkForcedKey("myKey22026a") == "myKey22026a"
	@test Zettel.checkForcedKey("  2004A&A...424..747T ") == "2004A&A...424..747T"
	for badKey ∈ ("", "   ", "my key", "a,b", "a{b", "a}b", "a(b", "a%b", raw"a\b", "a#b", "a~b", "a=b", "a\"b")
		@test_throws ArgumentError Zettel.checkForcedKey(badKey)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "forceKey: paste" begin
	pastedBib = """
		@article{whatever2024z,
			author = {Smith, Jane},
			title = {Forced key entry},
			year = {2024}
		}
		"""
	twoEntries = pastedBib * """
		@article{other2024z,
			author = {Doe, John},
			title = {Second entry},
			year = {2024}
		}
		"""

	output = IOBuffer()
	@test zettelCLI(; args = ["paste", "--to", "json", "--forceKey", "myKey22026a"], input = IOBuffer(pastedBib), output = output) == 0
	@test JSON3.read(String(take!(output)))[:key] == "myKey22026a"

	@test_throws ArgumentError zettelCLI(; args = ["paste", "--to", "json", "--forceKey"], input = IOBuffer(pastedBib), output = IOBuffer())
	@test_throws ArgumentError zettelCLI(; args = ["paste", "--to", "json", "--forceKey", "my key"], input = IOBuffer(pastedBib), output = IOBuffer())
	@test_throws ArgumentError zettelCLI(; args = ["paste", "--to", "json", "--forceKey", "myKey22026a"], input = IOBuffer(twoEntries), output = IOBuffer())

	mktempdir() do dir
		for extension ∈ ("json", "yaml", "bib")
			libPath = joinpath(dir, "library.$(extension)")
			saveLibrary(ZettelLibrary([sampleBook()]), libPath)

			output = IOBuffer()
			@test zettelCLI(; args = ["paste", "--to", "json", "--library", libPath, "--forceKey", "myKey22026a"], input = IOBuffer(pastedBib), output = output) == 0
			@test JSON3.read(String(take!(output)))[:key] == "myKey22026a"

			lib = loadLibrary(libPath)
			@test length(lib) == 2
			@test haskey(lib, "myKey22026a")
			@test haskey(lib, "Misner1973")
			@test ! haskey(lib, "smith2024a")
			@test getTitle(lib["myKey22026a"]) == "Forced key entry"

			# the key now exists, and a forced key never overwrites an entry
			@test_throws ArgumentError zettelCLI(; args = ["paste", "--library", libPath, "--forceKey", "myKey22026a"], input = IOBuffer(pastedBib), output = IOBuffer())
			@test length(loadLibrary(libPath)) == 2
		end
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "forceKey: libupdate" begin
	mktempdir() do dir
		libPath = joinpath(dir, "refs.bib")
		write(libPath, """
			@article{smith2024a,
				author = {Smith, Jane},
				title = {Existing entry},
				year = {2024}
			}
			"""
		)

		# no year: a generated key would be impossible, a forced key is not
		withoutYear = """
			@misc{software,
				author = {Doe, John},
				title = {A code without a year}
			}
			"""
		output = IOBuffer()
		@test zettelCLI(; args = ["libupdate", "--library", libPath, "--forceKey", "myKey22026a"], input = IOBuffer(withoutYear), output = output) == 0
		@test occursin("Inserted key:    myKey22026a", String(take!(output)))
		lib = readBibtexLibrary(libPath)
		@test haskey(lib, "myKey22026a")
		@test haskey(lib, "smith2024a")
		@test getTitle(lib["myKey22026a"]) == "A code without a year"

		@test_throws ArgumentError zettelCLI(; args = ["libupdate", "--library", libPath, "--forceKey", "smith2024a"], input = IOBuffer(withoutYear), output = IOBuffer())
		@test_throws ArgumentError zettelCLI(; args = ["libupdate", "--library", libPath, "--key", "doe2024a", "--forceKey", "otherKey"], input = IOBuffer(withoutYear), output = IOBuffer())
		@test_throws ArgumentError zettelCLI(; args = ["libupdate", "--library", libPath, "--forceKey", "bad key"], input = IOBuffer(withoutYear), output = IOBuffer())
		@test length(readBibtexLibrary(libPath)) == 2
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "forceKey: doi argument checks and usage" begin
	# both are rejected while parsing the arguments, before any network request
	@test_throws ArgumentError zettelCLI(; args = ["doi", "10.1000/test", "--forceKey"])
	@test_throws ArgumentError zettelCLI(; args = ["doi", "10.1000/test", "--forceKey", "bad key"])

	output = IOBuffer()
	zettelCLI(; args = ["--help"], output = output)
	@test count("--forceKey", String(take!(output))) ≥ 3
end


# ----------------------------------------------------------------------------------------------- #
