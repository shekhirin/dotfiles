{
  lib,
  pkgs,
  ...
}:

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
      pkgs.fzf
      pkgs.ripgrep
      pkgs.fd
    ];

    # Absolute server path: rustup's proxies shadow PATH and may lack rust-analyzer.
    initLua = ''
      vim.g.rust_analyzer_bin = "${lib.getExe pkgs.rust-analyzer}"
    ''
    + builtins.readFile ./init.lua;
  };
}
