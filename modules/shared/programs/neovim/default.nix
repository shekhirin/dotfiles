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
      # Rust: rust-analyzer extensions (macro expansion, runnables, docs.rs, error index) and Cargo.toml
      rustaceanvim
      crates-nvim
      # GitHub PR review
      octo-nvim
    ];

    extraPackages = with pkgs; [
      fzf
      ripgrep
      fd
      # Language servers for browsing non-Rust code; nixd comes from shared packages.
      gopls
      vtsls
      basedpyright
      lua-language-server
      taplo
      bash-language-server
    ];

    # Absolute server path: rustup's proxies shadow PATH and may lack rust-analyzer.
    initLua = ''
      vim.g.rust_analyzer_bin = "${lib.getExe pkgs.rust-analyzer}"
    ''
    + builtins.readFile ./init.lua;
  };
}
