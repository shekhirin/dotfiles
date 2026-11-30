{
  rustPlatform,
  pkg-config,
  zstd,
  src,
}:

# Tempo's fork of rust-glancer, which expands the proc macros tempo uses (sol!, #[contract],
# #[rpc], paste!, ...). It never runs project code, so it is safe to open untrusted PR branches.
rustPlatform.buildRustPackage {
  pname = "rust-glancer";
  version = "0-unstable-${builtins.substring 0 7 src.rev}";

  inherit src;
  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    # rust-analyzer's vendored crates come from git.
    allowBuiltinFetchGit = true;
  };

  # The repository pins a newer toolchain than nixpkgs; it builds with nixpkgs' stable.
  postPatch = ''
    rm -f rust-toolchain.toml
  '';

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ zstd ];

  cargoBuildFlags = [
    "-p"
    "rust-glancer"
  ];
  doCheck = false;

  meta.mainProgram = "rust-glancer";
}
