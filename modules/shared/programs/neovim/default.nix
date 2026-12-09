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
          ron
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
          tsx
          javascript
          python
          proto
          sql
          diff
          vimdoc
        ]
      ))
      # Code reading
      nvim-treesitter-context
      nvim-treesitter-textobjects
      aerial-nvim
      dropbar-nvim
      flash-nvim
      oil-nvim
      which-key-nvim
      mini-icons
      # Cargo.toml: crate versions, features and docs
      crates-nvim
      # GitHub PR review
      octo-nvim
    ];

    extraPackages = with pkgs; [
      fzf
      ripgrep
      fd
      rust-glancer
      # Language servers for browsing non-Rust code; nixd comes from shared packages.
      gopls
      vtsls
      basedpyright
      lua-language-server
      taplo
      bash-language-server
    ];

    # Absolute server path, so nothing earlier on PATH shadows it.
    initLua = ''
      vim.g.rust_glancer_bin = "${lib.getExe rust-glancer}"
    ''
    + builtins.readFile ./init.lua;
  };
}
