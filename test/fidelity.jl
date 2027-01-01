# The behaviour of the whole path that 2.x gave, now obtained from the Rust library.
# Expected values are those of Zettel.jl 2.6.7, unless a comment says otherwise; `@test_broken` marks regressions.


# ----------------------------------------------------------------------------------------------- #
#
# read each TeX string as the value of one entry, so that no value influences another
function readTexValues(values)
	text = join(("@misc{k$(idx), note = {$(value)}}" for (idx, value) ∈ enumerate(values)), "\n")
	lib = parseBibliography(BibtexFormat(), text)
	return [getField(lib["k$(idx)"], "note") for idx ∈ eachindex(values)]
end


function readBibtexFields(text::AbstractString)
	return first(parseBibliography(BibtexFormat(), text)).fields
end


function renderTex(fields...)
	lib = ZettelLibrary([ZettelEntry("k", "article", OrderedDict{String, String}(fields...))])
	return renderBibliography(BibtexFormat(), lib)
end


###################################################################################################
#                                          reading of TeX                                         #
###################################################################################################


@testset "TeX: accents and letters" begin
	table = [
		"\\'a" => "á", "\\'A" => "Á", "\\'e" => "é", "\\'E" => "É", "\\'i" => "í", "\\'I" => "Í", "\\'o" => "ó", "\\'O" => "Ó", "\\'u" => "ú", "\\'U" => "Ú", "\\'y" => "ý", "\\'Y" => "Ý",
		"\\`a" => "à", "\\`A" => "À", "\\`e" => "è", "\\`E" => "È", "\\`i" => "ì", "\\`I" => "Ì", "\\`o" => "ò", "\\`O" => "Ò", "\\`u" => "ù", "\\`U" => "Ù",
		"\\^a" => "â", "\\^A" => "Â", "\\^e" => "ê", "\\^E" => "Ê", "\\^i" => "î", "\\^I" => "Î", "\\^o" => "ô", "\\^O" => "Ô", "\\^u" => "û", "\\^U" => "Û",
		"\\\"a" => "ä", "\\\"A" => "Ä", "\\\"e" => "ë", "\\\"E" => "Ë", "\\\"i" => "ï", "\\\"I" => "Ï", "\\\"o" => "ö", "\\\"O" => "Ö", "\\\"u" => "ü", "\\\"U" => "Ü", "\\\"y" => "ÿ",
		"\\~a" => "ã", "\\~A" => "Ã", "\\~n" => "ñ", "\\~N" => "Ñ", "\\~o" => "õ", "\\~O" => "Õ",
		"\\v{c}" => "č", "\\v{C}" => "Č", "\\v{s}" => "š", "\\v{S}" => "Š", "\\v{z}" => "ž", "\\v{Z}" => "Ž", "\\v{r}" => "ř", "\\v{R}" => "Ř", "\\v{l}" => "ľ", "\\v{L}" => "Ľ", "\\v{t}" => "ť", "\\v{T}" => "Ť", "\\v{n}" => "ň", "\\v{N}" => "Ň", "\\v{d}" => "ď", "\\v{D}" => "Ď",
		"\\=a" => "ā", "\\=A" => "Ā", "\\=e" => "ē", "\\=E" => "Ē", "\\=i" => "ī", "\\=I" => "Ī", "\\=o" => "ō", "\\=O" => "Ō", "\\=u" => "ū", "\\=U" => "Ū",
		"\\u{a}" => "ă", "\\u{A}" => "Ă", "\\u{g}" => "ğ", "\\u{G}" => "Ğ",
		"\\H{o}" => "ő", "\\H{O}" => "Ő", "\\H{u}" => "ű", "\\H{U}" => "Ű",
		"\\k{a}" => "ą", "\\k{A}" => "Ą", "\\k{e}" => "ę", "\\k{E}" => "Ę",
		"\\.{z}" => "ż", "\\.{Z}" => "Ż", "\\.{e}" => "ė", "\\.{E}" => "Ė",
		"\\c{c}" => "ç", "\\c{C}" => "Ç",
		"\\ae{}" => "æ", "\\AE{}" => "Æ", "\\o{}" => "ø", "\\O{}" => "Ø", "\\aa{}" => "å", "\\AA{}" => "Å", "\\l{}" => "ł", "\\L{}" => "Ł", "\\ss{}" => "ß", "\\i{}" => "ı", "\\j{}" => "ȷ",
		"\\l" => "ł", "\\ss" => "ß", "\\ae" => "æ",
		"---" => "—", "--" => "–",
	]
	@test readTexValues(first.(table)) == last.(table)
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "TeX: accents in words and groups" begin
	table = [
		"Schr\\\"odinger" => "Schrödinger",
		"Caf\\'e au lait" => "Café au lait",
		"na\\\"ive" => "naïve",
		"Zur Elektrodynamik bewegter K{\\\"o}rper" => "Zur Elektrodynamik bewegter Körper",
		"S\\v{t}astn\\'y" => "Sťastný",
		"\\v{S}ar\\v{c}evi\\'c" => "Šarčević",
		"Mu\\~noz-Gonz\\'alez" => "Muñoz-González",
		"P\\'erez-Garc\\'ia" => "Pérez-García",
		"\\k{A}nkiewicz" => "Ąnkiewicz",
		"Sahl\\'en" => "Sahlén",
		"M{\\\"{u}}ller" => "Müller",
		"{\\'a}" => "á",
		"{\\'{a}}" => "á",
		"{\\\"{o}}" => "ö",
		"x {\\'a} y" => "x á y",
		# BibTeX does not protect the case of a braced accent, so that its braces go
		"{\\v{S}}ar{\\v{c}}evi{\\'c}" => "Šarčević",
		"Sakall{\\i}, {\\.I}." => "Sakallı, İ.",
		"{\\'a}{\\'a}" => "áá",
		"{\\'a} {\\'e}" => "á é",
		# double braces protect the case, and keep one pair
		"{{\\\"o}}" => "{ö}",
		# as TeX does, a control word swallows the space that follows (2.x: "ał b")
		"a\\l b" => "ałb",
		# 2.x left the accent over a dotless letter as written
		"\\'{\\i}" => "í",
	]
	@test readTexValues(first.(table)) == last.(table)

end


# ----------------------------------------------------------------------------------------------- #
#
@testset "TeX: punctuation and symbols" begin
	# 2.x converted these; Rust leaves them as written
	@test_broken only(readTexValues(["``quoted''"])) == "“quoted”"
	@test_broken only(readTexValues(["a\\textasciitilde{}b"])) == "a~b"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "TeX: escapes, mathematics, and braces" begin
	table = [
		"A\\&A" => "A&A",
		"A & B" => "A & B",
		"10\\% of a\\_b \\#1" => "10% of a_b #1",  # 2.x kept the backslashes
		"\\\$5 and \\{x\\}" => "\\\$5 and \\{x\\}",
		"the \$\\gamma\$-ray sky at \$10^{15}\$ eV" => "the \$\\gamma\$-ray sky at \$10^{15}\$ eV",
		"\$a--b\$ and \$x''\$" => "\$a--b\$ and \$x''\$",  # 2.x made a dash and a quotation mark inside mathematics
		"{A} Title with {GeV}" => "{A} Title with {GeV}",
		"{{CMB} anisotropies}" => "{{CMB} anisotropies}",  # 2.x removed one pair of braces
		"\\apj \\aap" => "\\apj \\aap",
		"Figure~1" => "Figure~1",
		"\\ensuremathematics{x}" => "\\ensuremathematics{x}",
		"\\ensuremath" => "\\ensuremath",
	]
	@test readTexValues(first.(table)) == last.(table)
end


# ----------------------------------------------------------------------------------------------- #
#
# since 2.6.5, `\ensuremath` was unwrapped into mathematics, as ADS writes it; Rust does so too, and braces it
@testset "TeX: ensuremath" begin
	table = [
		"\\ensuremath{\\beta}" => "{\$\\beta\$}",
		"The \\ensuremath{\\beta} Pictoris disk" => "The {\$\\beta\$} Pictoris disk",
		"\\ensuremath{\\gamma}-ray burst" => "{\$\\gamma\$}-ray burst",
		"\\ensuremath{\\frac{a}{b}}" => "{\$\\frac{a}{b}\$}",
		"\\ensuremath\\beta" => "{\$\\beta\$}",
		"a\\ensuremath{b\\ensuremath{c}}d" => "a{\$b{c}\$}d",
		"\$\\ensuremath{\\beta}\$" => "\${\\beta}\$",
		"{\\ensuremath{\\beta}}" => "{\$\\beta\$}",
		"{\\ensuremath{\\Lambda}}CDM" => "{\$\\Lambda\$}CDM",
	]
	@test readTexValues(first.(table)) == last.(table)

	# the text survives a round trip, so that LaTeX still compiles it
	@test occursin("{\\ensuremath{\\beta}}", renderTex("title" => "{\\ensuremath{\\beta}}"))
end


###################################################################################################
#                                          writing of TeX                                         #
###################################################################################################


@testset "TeX: characters are written as commands" begin
	commands = [
		"á" => "\\'a", "Á" => "\\'A", "é" => "\\'e", "í" => "\\'i", "ó" => "\\'o", "ú" => "\\'u", "ý" => "\\'y",
		"à" => "\\`a", "è" => "\\`e", "ì" => "\\`i", "ò" => "\\`o", "ù" => "\\`u",
		"â" => "\\^a", "ê" => "\\^e", "î" => "\\^i", "ô" => "\\^o", "û" => "\\^u",
		"ä" => "\\\"a", "ë" => "\\\"e", "ï" => "\\\"i", "ö" => "\\\"o", "ü" => "\\\"u", "Ü" => "\\\"U", "ÿ" => "\\\"y",
		"ã" => "\\~a", "ñ" => "\\~n", "õ" => "\\~o",
		"č" => "\\v{c}", "Š" => "\\v{S}", "ž" => "\\v{z}", "ř" => "\\v{r}", "ľ" => "\\v{l}", "ť" => "\\v{t}", "ň" => "\\v{n}", "ď" => "\\v{d}",
		"ā" => "\\=a", "ē" => "\\=e", "ī" => "\\=i", "ō" => "\\=o", "ū" => "\\=u",
		"ă" => "\\u{a}", "ğ" => "\\u{g}", "ő" => "\\H{o}", "ű" => "\\H{u}", "ą" => "\\k{a}", "ę" => "\\k{e}", "ż" => "\\.{z}", "ė" => "\\.{e}", "ç" => "\\c{c}", "Ç" => "\\c{C}",
		"æ" => "{\\ae}", "Æ" => "{\\AE}", "ø" => "{\\o}", "Ø" => "{\\O}", "å" => "{\\aa}", "Å" => "{\\AA}", "ł" => "{\\l}", "Ł" => "{\\L}", "ß" => "{\\ss}",
		"—" => "---", "–" => "--",
	]
	lib = ZettelLibrary([ZettelEntry("k$(idx)", "misc", OrderedDict("note" => character)) for (idx, (character, _)) ∈ enumerate(commands)])
	text = renderBibliography(BibtexFormat(), lib)

	@test isascii(text)
	@test all(command -> occursin(command, text), last.(commands))
	back = parseBibliography(BibtexFormat(), text)
	@test [getField(back["k$(idx)"], "note") for idx ∈ eachindex(commands)] == first.(commands)

	@test occursin("á", renderBibliography(BibtexFormat(), lib; texAccents = false))
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "TeX: quotation marks" begin
	@test_broken occursin("``a''", renderTex("note" => "“a”"))
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "TeX: ampersands" begin
	text = renderTex("title" => raw"Gamma rays \& neutrinos & the $\gamma$-ray sky", "journal" => "A&A")

	@test occursin(raw"title = {Gamma rays \& neutrinos \& the $\gamma$-ray sky}", text)
	@test occursin(raw"journal = {A\&A}", text)
	@test ! occursin(raw"\\&", text)

	# `\\` is a line break, after which `&` still needs its escape
	@test occursin(raw"a\\\&b", renderTex("note" => raw"a\\&b"))

	# other escapes and mathematics are left as they are, and writing twice changes nothing
	@test occursin(raw"10\% of $\nu_\mu$ in a\_b", renderTex("title" => raw"10\% of $\nu_\mu$ in a\_b"))
	back = parseBibliography(BibtexFormat(), text)
	@test renderBibliography(BibtexFormat(), back) == text
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "TeX: URLs" begin
	# a URL is written as it is (2.x wrote `\&`, which `\url` prints literally)
	@test occursin("url = {http://x.org/a?b=1&c=2}", renderTex("url" => "http://x.org/a?b=1&c=2"))

	# 2.x read `\&` in a URL as `&`
	@test_broken readBibtexFields(raw"@misc{a, url = {http://x.org/a?b=1\&c=2}}")["url"] == "http://x.org/a?b=1&c=2"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "TeX: a doubly escaped ampersand is repaired by a BibTeX round trip" begin
	mktempdir() do directory
		broken = joinpath(directory, "broken.bib")
		repaired = joinpath(directory, "repaired.bib")
		write(broken, raw"@article{a, journal = {Astronomy \\& Astrophysics}, year = {2020}}")
		convertBibliography(broken, repaired)

		# 2.6.6 wrote `\&`; Rust takes `\\` for a line break and writes `\\\&`
		@test_broken ! occursin(raw"\\", read(repaired, String))
	end
end


###################################################################################################
#                                              names                                              #
###################################################################################################


@testset "names" begin
	author = names -> readBibtexFields("@misc{k, author = {$(names)}}")["author"]

	@test author("Albert Einstein and John Archibald Wheeler and Misner, Charles W. and Madonna") == "Einstein, Albert and Wheeler, John Archibald and Misner, Charles W. and Madonna"
	@test author("van der Berg, Hans P. and Ludwig van Beethoven and de la Cruz, Jr., Maria and Jean de La Fontaine") == "van der Berg, Hans P. and van Beethoven, Ludwig and de la Cruz, Jr., Maria and de La Fontaine, Jean"
	@test author("Abbott, B. P. and others") == "Abbott, B. P. and others"
	@test author("Smith, J.K. and Jean-Paul Sartre") == "Smith, J.K. and Sartre, Jean-Paul"
	@test author("Doe, Jane and\n\t\tRoe, John") == "Doe, Jane and Roe, John"

	# 2.x cut these apart, as in "Noble, Barnes and and Smith, John"
	@test author("{Barnes and Noble} and Smith, John") == "{Barnes and Noble} and Smith, John"
	# recognised without braces; those of the first stay, since "The" would be dropped from a series of collaborations
	@test author("{The Pierre Auger Collaboration} and {CTA Consortium}") == "{The Pierre Auger Collaboration} and CTA Consortium"

	lists = readBibtexFields("@misc{k, collaboration = {{LIGO Scientific Collaboration} and {Virgo Collaboration}}, externalauthor = {Alan Smith and Jones, Beth}}")
	@test lists["collaboration"] == "LIGO Scientific Collaboration and Virgo Collaboration"  # 2.x kept the braces
	@test lists["externalauthor"] == "Smith, Alan and Jones, Beth"  # 2.x left "Alan Smith"
end


# ----------------------------------------------------------------------------------------------- #
#
# names as ADS exports them; 2.x removed the braces and the ties
@testset "names: braces and ties" begin
	author = names -> readBibtexFields("@misc{k, author = {$(names)}}")["author"]

	@test_broken author("{Amenomori}, M. and others") == "Amenomori, M. and others"
	@test_broken author("{M{\\\"u}ller}, Andr\\'e") == "Müller, André"
	@test_broken author("{{\\v{S}}ar{\\v{c}}evi{\\'c}}, N.") == "Šarčević, N."
	# a tie in a name is a space (2.x did the same)
	@test author("Bi, X.~J.") == "Bi, X. J."
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "names: lists in JSON" begin
	record = """[{"key":"k","type":"article","fields":{"author":["Doe, Jane","Roe, John"],"externalauthor":["Smith, Alan","Jones, Beth"],"collaboration":["ATLAS Collaboration"],"collaborationauthor":["Kim, Lee","Park, Sun"]}}]"""
	entry = entryFromString(record, JsonFormat())

	@test getAuthors(entry) == "Doe, Jane and Roe, John"
	@test getField(entry, "externalauthor") == "Smith, Alan and Jones, Beth"
	@test getField(entry, "collaboration") == "ATLAS Collaboration"
	# names of collaborations are literal: braces keep the comma from making a person of them
	@test getField(entry, "collaborationauthor") == "{Kim, Lee} and {Park, Sun}"

	written = only(JSON3.read(entryToString(entry, JsonFormat()))).fields
	@test written.author == ["Doe, Jane", "Roe, John"]
	@test written.externalauthor == ["Smith, Alan", "Jones, Beth"]
	@test written.collaborationauthor == ["{Kim, Lee}", "{Park, Sun}"]
	@test written.collaboration == ["ATLAS Collaboration"]
end


# ----------------------------------------------------------------------------------------------- #
#
# 2.x wrote a corporate author without braces and read it back unchanged
@testset "names: collaborations of a 2.x JSON library" begin
	record = """[{"key":"k","type":"article","fields":{"author":["CMS Collaboration"]}}]"""
	@test getAuthors(entryFromString(record, JsonFormat())) == "CMS Collaboration"

	# the name is kept whole through every format and profile, and BibTeX braces it
	lib = parseBibliography(BibtexFormat(), "@misc{k, author = {CMS Collaboration and Doe, Jane}, year = 2012}")
	@test getAuthors(lib["k"]) == "CMS Collaboration and Doe, Jane"
	@test occursin("author = {{CMS Collaboration} and Doe, Jane}", renderBibliography(BibtexFormat(), lib))
	@test getAuthors(parseBibliography(BibtexFormat(), renderBibliography(BibtexFormat(), lib))["k"]) == "CMS Collaboration and Doe, Jane"
	for format ∈ (JsonFormat(), YamlFormat(), JsonLinesFormat()), profile ∈ (:zettelJl2, :version1)
		text = renderBibliography(format, lib; profile = profile)
		@test ! occursin("{CMS", text)
		@test getAuthors(parseBibliography(format, text)["k"]) == "CMS Collaboration and Doe, Jane"
	end

	@test generateKeys(lib).renamed == ["k" => "cms2012a"]
	@test only(searchEntries(lib; text = "CMS Collaboration", field = "author")).key == "k"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "names: collaborations that share a noun" begin
	author = names -> readBibtexFields("@misc{k, author = {$(names)}}")["author"]

	@test author("ATLAS and CMS Collaborations") == "ATLAS Collaboration and CMS Collaboration"
	@test author("the ATLAS, CMS, and LHCb Collaborations") == "ATLAS Collaboration and CMS Collaboration and LHCb Collaboration"
	@test author("Pierre Auger and Telescope Array Collaborations") == "Pierre Auger Collaboration and Telescope Array Collaboration"
	@test author("Smith, John and the X Collaborations") == "Smith, John and the X Collaborations"
	@test author("John Smith and CMS Collaborations") == "Smith, John and CMS Collaborations"
	@test author("{ATLAS and CMS Collaborations}") == "{ATLAS and CMS Collaborations}"

	lib = parseBibliography(BibtexFormat(), "@misc{k, collaboration = {LIGO Scientific and Virgo Collaborations}, year = 2017}")
	@test getField(lib["k"], "collaboration") == "LIGO Scientific Collaboration and Virgo Collaboration"
	@test generateKeys(lib).renamed == ["k" => "ligo2017a"]
	for format ∈ (BibtexFormat(), JsonFormat(), YamlFormat(), JsonLinesFormat())
		@test getField(parseBibliography(format, renderBibliography(format, lib))["k"], "collaboration") == "LIGO Scientific Collaboration and Virgo Collaboration"
	end

	# an entry built by hand keeps its text until the library reads it
	entry = ZettelEntry("k", "article", OrderedDict("author" => "ATLAS and CMS Collaborations"))
	@test [name.lastName for name ∈ getPersons(entry)] == ["ATLAS Collaboration", "CMS Collaboration"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "names: LIGO, Virgo, and KAGRA" begin
	three = "LIGO Scientific Collaboration and Virgo Collaboration and KAGRA Collaboration"
	spellings = (
		"The LIGO Scientific Collaboration, the Virgo Collaboration, and the KAGRA Collaboration",
		"LIGO Scientific Collaboration, Virgo Collaboration and KAGRA Collaboration",
		"LIGO Scientific Collaboration, Virgo Collaboration, KAGRA Collaboration",
		"The LIGO Scientific Collaboration and the Virgo Collaboration and the KAGRA Collaboration",
		"LIGO Scientific, Virgo and KAGRA Collaborations",
		"the LIGO Scientific Collaboration, Virgo, and KAGRA Collaborations",
	)
	for spelling ∈ spellings, field ∈ ("author", "collaboration")
		@test readBibtexFields("@misc{k, $(field) = {$(spelling)}}")[field] == three
	end

	@test readBibtexFields("@misc{k, author = {The Virgo Collaboration}}")["author"] == "The Virgo Collaboration"
	@test readBibtexFields("@misc{k, author = {Smith, John and the Virgo Collaboration}}")["author"] == "Smith, John and the Virgo Collaboration"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "names: capitals of collaborations are kept" begin
	names = "LIGO Scientific Collaboration and VIRGO Collaboration and LHCb Collaboration and eROSITA Collaboration"
	lib = parseBibliography(BibtexFormat(), "@misc{k, author = {LIGO Scientific, VIRGO, LHCb and eROSITA Collaborations}, collaboration = {KAGRA Collaboration}, year = 2024}")
	@test getAuthors(lib["k"]) == names
	@test getAuthors(normaliseLibrary(lib)["k"]) == names
	@test getField(normaliseLibrary(lib)["k"], "collaboration") == "KAGRA Collaboration"

	for format ∈ (BibtexFormat(), JsonFormat(), YamlFormat(), JsonLinesFormat()), profile ∈ (:zettelJl2, :version1)
		entry = parseBibliography(format, renderBibliography(format, lib; profile = profile))["k"]
		@test getAuthors(entry) == names
		@test getField(entry, "collaboration") == "KAGRA Collaboration"
	end

	mktempdir() do directory
		saveLibrary(lib, joinpath(directory, "library.bib"))
		aux = joinpath(directory, "paper.aux")
		write(aux, "\\citation{k}\n\\bibstyle{alpha}\n\\bibdata{library}\n")
		writeBblFromAux(aux)
		bbl = read(joinpath(directory, "paper.bbl"), String)
		@test occursin("{LIGO Scientific Collaboration} and {VIRGO Collaboration} and {LHCb Collaboration} and {eROSITA Collaboration}", bbl)
	end

	@test generateKeys(lib).renamed == ["k" => "kagra2024a"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "names: collaborations without braces" begin
	author = names -> readBibtexFields("@misc{k, author = {$(names)}}")["author"]

	for name ∈ ("The Pierre Auger Collaboration", "for the IceCube Collaboration", "CTA Consortium", "Planck Team", "Telescope Array", "Fermi-LAT")
		@test author(name) == name
	end
	@test author("Virgo Smith and Pierre Auger and Group, Thomas") == "Smith, Virgo and Auger, Pierre and Group, Thomas"
end


###################################################################################################
#                                      libraries written by 2.x                                   #
###################################################################################################


@testset "2.x files: JSON is written byte for byte" begin
	# written by Zettel.jl 2.6.7
	text = "[\n\t{\n\t\t\"key\": \"k\",\n\t\t\"type\": \"article\",\n\t\t\"fields\": {\n\t\t\t\"author\": [\n\t\t\t\t\"Müller, A.\",\n\t\t\t\t\"others\"\n\t\t\t],\n\t\t\t\"title\": \"A & B {C} \$\\\\beta\$: \\\"q\\\" # x\\ny\",\n\t\t\t\"journal\": \"A&A\",\n\t\t\t\"year\": \"2020\",\n\t\t\t\"volume\": \"007\",\n\t\t\t\"note\": \"yes\"\n\t\t}\n\t}\n]\n"
	lib = parseBibliography(JsonFormat(), text)

	@test getAuthors(lib["k"]) == "Müller, A. and others"
	@test getTitle(lib["k"]) == "A & B {C} \$\\beta\$: \"q\" # x\ny"
	@test getVolume(lib["k"]) == "007"
	@test renderBibliography(JsonFormat(), lib) == text
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "2.x files: YAML is read" begin
	# written by Zettel.jl 2.6.7, which indented the lists further
	text = "- key: \"k\"\n  type: \"article\"\n  fields:\n    author:\n      - \"Müller, A.\"\n      - \"others\"\n    title: |-\n      A & B\n      y\n    year: \"2020\"\n    month: \"01\"\n"
	entry = entryFromString(text, YamlFormat())

	@test getAuthors(entry) == "Müller, A. and others"
	@test getTitle(entry) == "A & B\ny"
	@test getField(entry, "month") == "01"
	@test isSameEntry(entryFromString(entryToString(entry, YamlFormat()), YamlFormat()), entry)
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "example libraries" begin
	data = joinpath(pkgdir(Zettel), "examples", "data")
	libraries = [normaliseLibrary(loadLibrary(joinpath(data, name))) for name ∈ ("references.bib", "references.json", "references.yml", "referencesRaw.bib")]

	for lib ∈ libraries
		@test haskey(lib, "einstein1905a")
		@test haskey(lib, "friedmann1922a")
		@test getTitle(lib["einstein1905a"]) == "Zur Elektrodynamik bewegter Körper"
		@test getTitle(lib["friedmann1922a"]) == "Über die Krümmung des Raumes"
		@test getJournal(lib["einstein1905a"]) == "Annalen der Physik"
		@test getPages(lib["einstein1905a"]) == "891–921"
		@test getField(lib["einstein1905a"], "month") == "01"
		@test getAuthors(lib["ligo2017a"]) == "Abbott, B. P. and others"
		@test getField(lib["ligo2017a"], "collaboration") == "LIGO Scientific Collaboration and Virgo Collaboration"
	end

	mktempdir() do directory
		for extension ∈ ("json", "yaml", "jsonl", "bib")
			path = joinpath(directory, "library.$(extension)")
			saveLibrary(libraries[1], path)
			back = loadLibrary(path)
			@test collect(keys(back)) == collect(keys(libraries[1]))
			@test all(entry -> entry.fields == libraries[1][entry.key].fields, back)
		end
	end
end


###################################################################################################
#                                          real entries                                           #
###################################################################################################


@testset "journal macros and months" begin
	# 2.x did this on reading; now `normaliseLibrary` does it
	journals = [
		"\\apj" => "The Astrophysical Journal", "\\apjl" => "The Astrophysical Journal Letters", "\\apjs" => "The Astrophysical Journal, Supplement",
		"\\aap" => "Astronomy and Astrophysics", "\\mnras" => "Monthly Notices of the Royal Astronomical Society", "\\prd" => "Physical Review D", "\\prl" => "Physical Review Letters",
		"\\jcap" => "Journal of Cosmology and Astroparticle Physics", "\\nat" => "Nature", "\\araa" => "Annual Review of Astronomy and Astrophysics", "\\physrep" => "Physics Reports",
	]
	lib = parseBibliography(BibtexFormat(), join(("@article{k$(idx), journal = {$(first(pair))}, month = {jan}}" for (idx, pair) ∈ enumerate(journals)), "\n"))
	@test getJournal(lib["k1"]) == "\\apj"

	normalised = normaliseLibrary(lib)
	@test [getJournal(normalised["k$(idx)"]) for idx ∈ eachindex(journals)] == last.(journals)
	@test all(entry -> getField(entry, "month") == "01", normalised)

	months = parseBibliography(BibtexFormat(), "@misc{a, month = jan} @misc{b, month = {Dec}} @misc{c, month = {september}} @misc{d, month = {10}}")
	@test [getField(entry, "month") for entry ∈ normaliseLibrary(months)] == ["01", "12", "09", "10"]

	ordered = normaliseLibrary(parseBibliography(BibtexFormat(), "@article{a, doi = {d}, custom = {c}, title = {t}, year = {1}, author = {Doe, J.}}"))["a"]
	@test collect(keys(ordered.fields)) == ["author", "title", "year", "doi", "custom"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "an entry as ADS exports it" begin
	fields = readBibtexFields(raw"""
		@ARTICLE{2017PhRvL.119p1101A,
			AUTHOR = {Abbott, B.~P. and others},
			title = "{GW170817: Observation of Gravitational Waves}",
			journal = {\prl},
			PrimaryClass = {gr-qc},
			year = 2017,
			pages = {891--921},
			doi = {10.1103/a_b\_c},
		}
		""")

	# 2.x kept the case of the field names, so that "AUTHOR" was not found
	@test fields["author"] == "Abbott, B. P. and others"
	@test fields["primaryclass"] == "gr-qc"
	@test fields["title"] == "{GW170817: Observation of Gravitational Waves}"
	@test fields["pages"] == "891–921"
	@test fields["doi"] == "10.1103/a_b\\_c"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "errors that 2.x also raised" begin
	@test_throws ErrorZettelOperation parseBibliography(BibtexFormat(), "@article{k, journal = \\mnras}")
	@test_throws ErrorZettelOperation parseBibliography(BibtexFormat(), "@misc{k, year = 1} @misc{k, year = 2}")
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "generated keys of collaborations" begin
	table = [
		raw"Tibet As$\gamma$ Collaboration" => "tibet", raw"{{Tibet As$\gamma$ Collaboration}}" => "tibet", "Tibet ASγ Collaboration" => "tibet", "Tibet ASgamma Collaboration" => "tibet",
		"Fermi-LAT Collaboration" => "fermi", "{Fermi-LAT Collaboration}" => "fermi", "FERMI-LAT" => "fermi", "Fermi Large Area Telescope Collaboration" => "fermi",
		"KASCADE-Grande Collaboration" => "kascadegrande", "{{KASCADE-Grande Collaboration}}" => "kascadegrande", "KASCADE-GRANDE" => "kascadegrande", "KASCADE Grande Collaboration" => "kascadegrande", "KG" => "kascadegrande",
		"The Pierre Auger Collaboration" => "auger", "for the IceCube Collaboration" => "icecube",
	]
	for (collaboration, token) ∈ table
		lib = ZettelLibrary([ZettelEntry("x", "article", OrderedDict("collaboration" => collaboration, "year" => "2024"))])
		@test generateKeys(lib).renamed == ["x" => "$(token)2024a"]
	end

	ads = parseBibliography(BibtexFormat(), raw"@ARTICLE{2006PhLB..632...58T, author = {{Amenomori}, M. and others}, collaboration = {{Tibet As$\gamma$ Collaboration}}, year = 2006}")
	@test generateKeys(ads).renamed == ["2006PhLB..632...58T" => "tibet2006a"]
	@test generateKeys(ads; reserved = ["tibet2006a"]).renamed == ["2006PhLB..632...58T" => "tibet2006b"]
end


# ----------------------------------------------------------------------------------------------- #
#
@testset ".bbl from a 2.x library" begin
	lib = ZettelLibrary([
		ZettelEntry("aa2021a", "article", OrderedDict("author" => "Müller, J.", "title" => raw"Gamma rays & neutrinos: the $\gamma$-ray sky", "journal" => "A&A", "year" => "2021")),
		ZettelEntry("cms2012a", "article", OrderedDict("author" => "{CMS}", "title" => "T", "year" => "2012")),
	])

	mktempdir() do directory
		saveLibrary(lib, joinpath(directory, "library.json"))
		aux = joinpath(directory, "paper.aux")
		write(aux, "\\relax\n\\citation{*}\n\\bibdata{library}\n\\bibstyle{plain}\n")
		bbl = joinpath(directory, "paper.bbl")

		for style ∈ ("plain", "full", "alpha")
			# `\nocite{*}` failed before 2.6.6
			result = writeBblFromAux(aux; outputPath = bbl, style = style)
			text = read(bbl, String)

			@test result.usedKeys == ["aa2021a", "cms2012a"]
			@test occursin(raw"A\&A", text)
			@test occursin(raw"Gamma rays \& neutrinos: the $\gamma$-ray sky", text)
			@test occursin("M\\\"uller", text)
			@test ! occursin(r"(?<!\\)&", text)
			@test parseBblKeys(bbl) == ["aa2021a", "cms2012a"]
		end

		# the label of the last style: letters with accents, and braces, broke it before 2.6.6
		text = read(bbl, String)
		@test occursin("\\bibitem[Mül21]{aa2021a}", text)
		@test occursin("\\bibitem[CMS12]{cms2012a}", text)
	end
end


# ----------------------------------------------------------------------------------------------- #
