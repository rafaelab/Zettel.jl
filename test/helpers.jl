# ----------------------------------------------------------------------------------------------- #
#
@testset "helpers: URI component encoding" begin
	for c ∈ ('A', 'z', '0', '9', '-', '.', '_', '~')
		@test isAsciiUnreserved(UInt8(c))
	end
	for c ∈ (' ', '/', '&', '%', '(', ':')
		@test ! isAsciiUnreserved(UInt8(c))
	end
	@test isAsciiUnreserved(UInt8('a')) isa Bool

	# RFC 3986 percent-encoding: unreserved bytes are kept, every other byte is written as %XX
	@test encodeUriComponent("10.1002/andp.19053221004") == "10.1002%2Fandp.19053221004"
	@test encodeUriComponent("a b&c") == "a%20b%26c"
	@test encodeUriComponent("ü") == "%C3%BC"
end


# ----------------------------------------------------------------------------------------------- #
#
@testset "helpers: canonical file extension of a format" begin
	@test Zettel.fileExtensionFromFormat(BibtexFormat()) == "bib"
	@test Zettel.fileExtensionFromFormat(JsonFormat()) == "json"
	@test Zettel.fileExtensionFromFormat(YamlFormat()) == "yaml"
end


# ----------------------------------------------------------------------------------------------- #
