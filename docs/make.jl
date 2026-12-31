using Documenter
using Zettel

makedocs(
	sitename = "Zettel.jl",
	authors  = "Rafael Alves Batista (@rafaelab)",
	modules  = [Zettel],
	checkdocs = :exports,
	format   = Documenter.HTML(
		prettyurls = get(ENV, "CI", nothing) == "true",
	),
	pages = [
		"Home" => "index.md",
		"Examples" => "examples.md",
		"Migration from 2.x" => "migration.md",
		"Development" => "development.md",
		"API" => "api.md",
	],
)

deploydocs(
	repo   = "github.com/rafaelab/Zettel.jl.git",
	devbranch = "main",
)
