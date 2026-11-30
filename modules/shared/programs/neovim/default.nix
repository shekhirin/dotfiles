{
  lib,
  pkgs,
  inputs,
  ...
}:

let
  rust-glancer = pkgs.callPackage ../../rust-glancer.nix { src = inputs.rust-glancer-src; };
in
{
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;

    plugins = with pkgs.vimPlugins; [
      nvim-lspconfig
      fzf-lua
      diffview-nvim
      gitsigns-nvim
      github-nvim-theme
      (nvim-treesitter.withPlugins (
        p: with p; [
          rust
          toml
          nix
          lua
          bash
          fish
          json
          yaml
          markdown
          markdown_inline
          solidity
          go
          typescript
          python
        ]
      ))
    ];

    extraPackages = [
      rust-glancer
      pkgs.fzf
      pkgs.ripgrep
      pkgs.fd
    ];

    # Absolute server paths: rustup's proxies shadow PATH and may lack rust-analyzer.
    initLua = ''
      vim.g.rust_glancer_bin = "${lib.getExe rust-glancer}"
      vim.g.rust_analyzer_bin = "${lib.getExe pkgs.rust-analyzer}"
    ''
    + builtins.readFile ./init.lua;
  };
}
