{
  rustPlatform,
  pkg-config,
  zstd,
  src,
}:

# Upstream rust-glancer: a low-memory Rust language server. With diagnostics off it never runs
# project code (no build scripts or proc macros), so it is safe to open untrusted PR branches.
rustPlatform.buildRustPackage {
  pname = "rust-glancer";
  version = "0-unstable-${src.shortRev}";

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
