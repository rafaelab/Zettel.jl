@testset "Tibet AS gamma generated keys" begin
	for collaboration in (raw"Tibet As$\gamma$ Collaboration", raw"{{Tibet As$\gamma$ Collaboration}}", "Tibet ASγ Collaboration", "Tibet ASgamma Collaboration")
		fields = Dict("collaboration" => collaboration, "year" => "2006")
		@test first(Zettel.collaborationTokenForGeneratedKey(fields)) == "tibet"
	end

	entry = readBibtexEntry(readBibtexString(raw"@ARTICLE{2006PhLB..632...58T, author = {{Amenomori}, M. and others}, collaboration = {{Tibet As$\gamma$ Collaboration}}, year = 2006}"))
	@test Zettel.entryWithGeneratedLibraryKey(entry, Set{String}()).key == "tibet2006a"
	@test Zettel.entryWithGeneratedLibraryKey(entry, Set(["tibet2006a"])).key == "tibet2006b"
end

@testset "Fermi-LAT generated keys" begin
	for collaboration in ("Fermi-LAT Collaboration", "{Fermi-LAT Collaboration}", "FERMI-LAT", "Fermi Large Area Telescope Collaboration")
		fields = Dict("collaboration" => collaboration, "year" => "2024")
		token, displayName = Zettel.collaborationTokenForGeneratedKey(fields)
		@test token == "fermi"
		year = Zettel.yearTokenForGeneratedKey(fields)
		@test Zettel.nextAvailableGeneratedKey(token, year, Set{String}()) == "fermi2024a"
		@test Zettel.nextAvailableGeneratedKey(token, year, Set(["fermi2024a"])) == "fermi2024b"
	end
end

@testset "KASCADE-Grande generated keys" begin
	for collaboration in ("KASCADE-Grande Collaboration", "{KASCADE-Grande Collaboration}", "{{KASCADE-Grande Collaboration}}", "KASCADE-GRANDE", "KASCADE Grande Collaboration", "KG")
		fields = Dict("collaboration" => collaboration, "year" => "2024")
		token, displayName = Zettel.collaborationTokenForGeneratedKey(fields)
		@test token == "kascadegrande"
		@test Zettel.nextAvailableGeneratedKey(token, Zettel.yearTokenForGeneratedKey(fields), Set{String}()) == "kascadegrande2024a"
	end

	entry = readBibtexEntry(readBibtexString("@article{example, collaboration = {{KASCADE-Grande Collaboration}}, year = {2024}}"))
	@test first(Zettel.collaborationTokenForGeneratedKey(entry.fields)) == "kascadegrande"
end
