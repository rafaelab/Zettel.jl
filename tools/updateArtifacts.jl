# Writes `Artifacts.toml` for one release of the Rust library `libzettel`. It uses standard libraries only.
#
#	julia --startup-file=no tools/updateArtifacts.jl <version> [baseUrl [outputPath]]
#
# `baseUrl` is the directory that holds the release files (`file://` is allowed, for rehearsals), and `outputPath` replaces the `Artifacts.toml` of the package.


using Downloads
using p7zip_jll
using SHA
using Tar

using Base.BinaryPlatforms: Platform
using Pkg.Artifacts: bind_artifact!


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	releaseTargets

Target triples of the release archives, each with the platform that selects it in `Artifacts.toml`.
"""
const releaseTargets = [
	"aarch64-apple-darwin" => Platform("aarch64", "macos"),
	"x86_64-apple-darwin" => Platform("x86_64", "macos"),
	"x86_64-unknown-linux-gnu" => Platform("x86_64", "linux"; libc = "glibc"),
	"aarch64-unknown-linux-gnu" => Platform("aarch64", "linux"; libc = "glibc"),
	"x86_64-pc-windows-msvc" => Platform("x86_64", "windows"),
]


# ----------------------------------------------------------------------------------------------- #
#
@doc """
	updateArtifacts(version, baseUrl, outputPath)

Download the archives of release `version` from `baseUrl`, check them against `SHA256SUMS`, and write one `libzettel` entry per target of `releaseTargets` to `outputPath`.
The file is replaced only if all targets succeed.
"""
function updateArtifacts(version::AbstractString, baseUrl::AbstractString, outputPath::AbstractString)
	mktempdir() do directory
		checksums = _readChecksums(Downloads.download("$baseUrl/SHA256SUMS", joinpath(directory, "SHA256SUMS")))
		draft = joinpath(directory, "Artifacts.toml")

		for (target, platform) ∈ releaseTargets
			name = "libzettel-v$version-$target.tar.gz"
			haskey(checksums, name) || error("SHA256SUMS has no line for $name.")

			url = "$baseUrl/$name"
			archive = Downloads.download(url, joinpath(directory, name))
			checksum = bytes2hex(open(sha256, archive))
			checksum == checksums[name] || error("$name has the SHA-256 $checksum, but SHA256SUMS says $(checksums[name]).")

			bind_artifact!(draft, "libzettel", _computeTreeHash(archive); platform = platform, download_info = [(url, checksum)])
		end

		mv(draft, outputPath; force = true)
	end

	return outputPath
end


@doc """
	_readChecksums(path)

Map each file name of a `sha256sum` listing to its digest.
"""
function _readChecksums(path::AbstractString)
	lines = (split(line) for line ∈ eachline(path) if ! isempty(strip(line)))
	return Dict(String(lstrip(name, '*')) => lowercase(digest) for (digest, name) ∈ lines)
end


@doc """
	_computeTreeHash(archive)

Git tree hash of the content of a `.tar.gz` file, as Pkg computes it after unpacking: empty directories do not count.
"""
function _computeTreeHash(archive::AbstractString)
	# Hashing the tar stream takes the executable bits from its headers, not from the file system of this machine (Windows has none).
	digest = open(stream -> Tar.tree_hash(stream; skip_empty = true), `$(p7zip_jll.p7zip()) x $archive -so`)
	return Base.SHA1(digest)
end


###################################################################################################
#                                              script                                             #
###################################################################################################


@doc """
	main(arguments)

Read the command line `<version> [baseUrl [outputPath]]` and call `updateArtifacts`.
"""
function main(arguments::Vector{String})
	1 ≤ length(arguments) ≤ 3 || error("Usage: julia tools/updateArtifacts.jl <version> [baseUrl [outputPath]]")

	version = String(chopprefix(arguments[1], "v"))
	baseUrl = length(arguments) ≥ 2 ? String(rstrip(arguments[2], '/')) : "https://github.com/rafaelab/zettel/releases/download/v$version"
	outputPath = length(arguments) == 3 ? arguments[3] : joinpath(dirname(@__DIR__), "Artifacts.toml")

	updateArtifacts(version, baseUrl, outputPath)
	println("Wrote $outputPath")

	return nothing
end


main(ARGS)


# ----------------------------------------------------------------------------------------------- #
