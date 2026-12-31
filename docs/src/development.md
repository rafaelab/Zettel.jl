# Development

## Which library is used

The package looks for `libzettel` at the first call, not on `using Zettel`:
1. the file named by the environment variable `ZETTEL_LIBRARY`;
2. otherwise, the artifact `libzettel` of `Artifacts.toml`.
The library is loaded once per process.


## Building the Rust library

With a clone of [zettel](https://github.com/rafaelab/zettel) and Rust 1.89 or newer:
```sh
cargo build --release --locked -p zettel-ffi
export ZETTEL_LIBRARY="$PWD/target/release/libzettel.dylib"  # .so on Linux, zettel.dll on Windows
```
The package needs version 1 of the C interface.


## Running the tests

From the root of this repository, with `ZETTEL_LIBRARY` set (or the artifact installed):
```sh
julia --project=. --startup-file=no -e 'using Pkg; Pkg.test()'
```
No test uses the network.


## Releasing a new library

`Artifacts.toml` says where `Pkg` finds the compiled library for each platform.
It is written from the files of a release of zettel:
```sh
julia --startup-file=no tools/updateArtifacts.jl <version>
```
The script downloads the archives, checks them against `SHA256SUMS`, and replaces `Artifacts.toml` only if all platforms succeed.
The release workflow of Zettel.jl requires `Artifacts.toml` and a section for the new version in `CHANGELOG.md`.


## Building the documentation

```sh
julia --project=docs --startup-file=no -e 'using Pkg; Pkg.instantiate(); include("docs/make.jl")'
```
