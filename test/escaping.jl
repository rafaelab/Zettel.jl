# ----------------------------------------------------------------------------------------------- #
#
@testset "escaping: encodeTex does not escape an escaped ampersand twice" begin
	@test encodeTex("&") == raw"\&"
	@test encodeTex(raw"\&") == raw"\&"
	@test encodeTex(raw"A\&A") == raw"A\&A"
	@test encodeTex(encodeTex("A&A")) == encodeTex("A&A")
	@test encodeTex(raw"Gamma rays \& neutrinos & more") == raw"Gamma rays \& neutrinos \& more"

	# `\\&` is a TeX line break followed by a bare `&`, so that `&` still needs its escape
	@test encodeTex(raw"a\\&b") == raw"a\\\&b"
	@test encodeTex(raw"a\\\&b") == raw"a\\\&b"

	# other escapes and maths are left as they are
	@test encodeTex(raw"10\% of $\nu_\mu$ in a\_b") == raw"10\% of $\nu_\mu$ in a\_b"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "escaping: TeX-style ampersands in JSON and YAML give valid BibTeX" begin
	# JSON/YAML libraries written in TeX style, or by versions before 2.6.4, store `\&`
	entry = ZettelEntry("legacy2020a", "article", OrderedDict{String, String}(
		"author" => "Smith, J.",
		"title" => raw"Gamma rays \& neutrinos & the $\gamma$-ray sky",
		"journal" => raw"Astronomy \& Astrophysics",
		"year" => "2020",
	))

	mktempdir() do dir
		for (path, format) ∈ ((joinpath(dir, "legacy.json"), JsonFormat()), (joinpath(dir, "legacy.yml"), YamlFormat()))
			writeBibliography(format, ZettelLibrary([entry]), path)
			bibPath = path * ".bib"
			convertBibliography(path, bibPath, format, BibtexFormat())
			text = read(bibPath, String)

			@test ! occursin(raw"\\&", text)
			@test occursin(raw"title = {Gamma rays \& neutrinos \& the $\gamma$-ray sky}", text)
			@test occursin(raw"journal = {Astronomy \& Astrophysics}", text)

			back = first(values(readBibtexLibrary(bibPath)))
			@test getJournal(back) == "Astronomy & Astrophysics"
			@test getTitle(back) == raw"Gamma rays & neutrinos & the $\gamma$-ray sky"
		end
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "escaping: a doubly escaped ampersand is repaired by a BibTeX round trip" begin
	mktempdir() do dir
		brokenPath = joinpath(dir, "broken.bib")
		repairedPath = joinpath(dir, "repaired.bib")
		write(brokenPath, raw"""
			@article{broken2020a,
				author = {Smith, J.},
				journal = {Astronomy \\& Astrophysics},
				year = {2020}
			}
			"""
		)
		convertBibliography(brokenPath, repairedPath, BibtexFormat(), BibtexFormat())
		text = read(repairedPath, String)
		@test occursin(raw"journal = {Astronomy \& Astrophysics}", text)
		@test ! occursin(raw"\\&", text)
	end
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "escaping: .bbl output is TeX-encoded" begin
	entry = ZettelEntry("aa2021a", "article", OrderedDict{String, String}(
		"author" => "Müller, J.",
		"title" => raw"Gamma rays & neutrinos: the $\gamma$-ray sky",
		"journal" => "A&A",
		"year" => "2021",
	))

	mktempdir() do dir
		libPath = joinpath(dir, "library.json")
		writeJsonLibrary(ZettelLibrary([entry]), libPath)
		auxPath = joinpath(dir, "paper.aux")
		write(auxPath, "\\relax\n\\citation{aa2021a}\n\\bibdata{library}\n\\bibstyle{plain}\n")
		bblPath = joinpath(dir, "paper.bbl")

		for style ∈ ("plain", "full")
			writeBblFromAux(auxPath; outputPath = bblPath, style = style)
			text = read(bblPath, String)
			@test occursin(raw"A\&A", text)
			@test occursin(raw"Gamma rays \& neutrinos: the $\gamma$-ray sky", text)
			@test occursin("M\\\"uller", text)
			# no bare `&`, which LaTeX would read as an alignment tab
			@test ! occursin(r"(?<!\\)&", text)
		end
	end
end


# ----------------------------------------------------------------------------------------------- #
