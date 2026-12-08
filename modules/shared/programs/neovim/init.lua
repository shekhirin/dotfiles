-- Terminal-first Rust code reading: LSP navigation, pickers and PR diffs. Editing stays minimal.

vim.g.mapleader = " "
vim.g.maplocalleader = " "

local o = vim.opt
o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.cursorline = true
o.scrolloff = 5
o.ignorecase = true
o.smartcase = true
o.clipboard = "unnamedplus"
o.termguicolors = true
o.undofile = true
o.splitright = true
o.splitbelow = true
o.updatetime = 250
o.winborder = "rounded"
-- Fold by syntax tree, everything open by default; zc/zM collapse to skim a file's shape.
o.foldmethod = "expr"
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldtext = ""
o.foldlevel = 99
o.foldlevelstart = 99

vim.diagnostic.config({
  severity_sort = true,
  virtual_text = { current_line = true },
  float = { source = true },
})

-- jj descriptions read like commit messages.
vim.filetype.add({ extension = { jjdescription = "gitcommit" } })

-- Colors follow the terminal (Ghostty switches between GitHub Light and Dark).
local function apply_theme()
  vim.cmd.colorscheme(vim.o.background == "light" and "github_light_default" or "github_dark_default")
end
apply_theme()
vim.api.nvim_create_autocmd("OptionSet", { pattern = "background", callback = apply_theme })

-- Tree-sitter highlighting for every filetype with a parser.
vim.api.nvim_create_autocmd("FileType", {
  callback = function(args)
    pcall(vim.treesitter.start, args.buf)
  end,
})

require("mini.icons").setup()
MiniIcons.mock_nvim_web_devicons()

require("gitsigns").setup({})
require("diffview").setup({ enhanced_diff_hl = true })

local fzf = require("fzf-lua")
fzf.setup({ "default-title" })
-- Every vim.ui.select (runnables, testables, code action groups) goes through fzf.
fzf.register_ui_select()

-- Sticky header with the enclosing function/impl/module while scrolling through long bodies.
require("treesitter-context").setup({ max_lines = 4, multiline_threshold = 1, trim_scope = "inner" })

-- Symbol outline (LSP, falling back to tree-sitter).
require("aerial").setup({
  backends = { "lsp", "treesitter", "markdown" },
  layout = { default_direction = "prefer_right", min_width = 30 },
  show_guides = true,
  filter_kind = false,
})
-- Clickable path › symbol breadcrumbs in the winbar; <leader>; walks them like a tree.
require("dropbar").setup({})

require("flash").setup({ modes = { search = { enabled = false }, char = { enabled = false } } })
require("oil").setup({ view_options = { show_hidden = true }, keymaps = { ["q"] = "actions.close" } })
require("which-key").setup({ preset = "helix", delay = 400 })
require("nvim-treesitter-textobjects").setup({ select = { lookahead = true }, move = { set_jumps = true } })
require("octo").setup({ picker = "fzf-lua", enable_builtin = true })

---------------------------------------------------------------------------------------------------
-- LSP
---------------------------------------------------------------------------------------------------

-- rust-analyzer runs through rustaceanvim, which adds its extensions on top of the plain client.
vim.g.rustaceanvim = {
  tools = { code_actions = { ui_select_fallback = true } },
  server = {
    cmd = { vim.g.rust_analyzer_bin or "rust-analyzer" },
    default_settings = {
      ["rust-analyzer"] = {
        cargo = { targetDir = true, features = "all" },
        check = { command = "clippy", extraArgs = { "--no-deps" }, features = "all" },
        rustfmt = { extraArgs = { "+nightly" } },
        workspace = { symbol = { search = { kind = "all_symbols" } } },
        -- Reference and implementation counts above items; run/debug lenses stay off.
        lens = {
          enable = true,
          run = { enable = false },
          debug = { enable = false },
          implementations = { enable = true },
          references = {
            adt = { enable = true },
            enumVariant = { enable = true },
            method = { enable = true },
            trait = { enable = true },
          },
        },
        inlayHints = {
          closureReturnTypeHints = { enable = "with_block" },
          lifetimeElisionHints = { enable = "skip_trivial", useParameterNames = true },
        },
        hover = { actions = { references = { enable = true } } },
      },
    },
  },
}

-- Cargo.toml: versions, features and docs through an in-process LSP (hover, code actions).
require("crates").setup({ lsp = { enabled = true, actions = true, hover = true, completion = true } })

vim.lsp.config("lua_ls", {
  settings = { Lua = { workspace = { library = vim.api.nvim_get_runtime_file("lua", true) } } },
})

vim.lsp.enable({ "nixd", "gopls", "vtsls", "basedpyright", "lua_ls", "taplo", "bashls" })

---------------------------------------------------------------------------------------------------
-- Navigation
---------------------------------------------------------------------------------------------------

local map = function(lhs, rhs, desc)
  vim.keymap.set("n", lhs, rhs, { desc = desc })
end

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local buf_map = function(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = args.buf, desc = desc })
    end
    buf_map("gd", fzf.lsp_definitions, "Go to definition")
    buf_map("gD", fzf.lsp_declarations, "Go to declaration")
    buf_map("gr", fzf.lsp_references, "References")
    buf_map("gi", fzf.lsp_implementations, "Implementations")
    buf_map("gy", fzf.lsp_typedefs, "Type definition")
    buf_map("<leader>s", fzf.lsp_document_symbols, "Document symbols")
    buf_map("<leader>S", fzf.lsp_live_workspace_symbols, "Workspace symbols")
    buf_map("<leader>a", fzf.lsp_code_actions, "Code actions")
    buf_map("<leader>ci", fzf.lsp_incoming_calls, "Incoming calls")
    buf_map("<leader>co", fzf.lsp_outgoing_calls, "Outgoing calls")
    buf_map("<leader>cf", fzf.lsp_finder, "All LSP locations")

    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client.name == "rust-analyzer" then
      vim.lsp.inlay_hint.enable(true, { bufnr = args.buf })
      vim.lsp.codelens.enable(true, { bufnr = args.buf })
      local rust = function(lhs, cmd, desc)
        buf_map(lhs, "<cmd>RustLsp " .. cmd .. "<cr>", desc)
      end
      rust("K", "hover actions", "Hover with actions")
      rust("<leader>a", "codeAction", "Code actions (grouped)")
      rust("<leader>rm", "expandMacro", "Expand macro")
      rust("<leader>rp", "parentModule", "Parent module")
      rust("<leader>rc", "openCargo", "Open Cargo.toml")
      rust("<leader>rd", "openDocs", "Open docs.rs")
      rust("<leader>re", "explainError current", "Explain error")
      rust("<leader>rD", "renderDiagnostic current", "Render diagnostic as cargo does")
      rust("<leader>rr", "runnables", "Runnables")
      rust("<leader>rR", "run", "Run target under cursor")
      rust("<leader>rt", "testables", "Tests")
      rust("<leader>rT", "relatedTests", "Tests for symbol")
      rust("<leader>rs", "workspaceSymbol onlyTypes", "Workspace types")
      buf_map("<leader>rS", "<cmd>RustLsp! workspaceSymbol allSymbols<cr>", "Symbols incl. dependencies")
      rust("<leader>rf", "flyCheck", "Run cargo check")
      rust("<leader>rh", "view hir", "View HIR")
      rust("<leader>rM", "view mir", "View MIR")
    end

    -- Highlight other uses of the symbol under the cursor.
    if client and client:supports_method("textDocument/documentHighlight") then
      local group = vim.api.nvim_create_augroup("lsp_highlight_" .. args.buf, { clear = true })
      vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
        group = group,
        buffer = args.buf,
        callback = vim.lsp.buf.document_highlight,
      })
      vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufLeave" }, {
        group = group,
        buffer = args.buf,
        callback = vim.lsp.buf.clear_references,
      })
    end
    buf_map("<leader>h", function()
      vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = args.buf }), { bufnr = args.buf })
    end, "Toggle inlay hints")
  end,
})

map("<leader>f", fzf.files, "Files")
map("<leader>/", fzf.live_grep, "Grep")
map("<leader>*", fzf.grep_cword, "Grep word under cursor")
map("<leader>b", fzf.buffers, "Buffers")
map("<leader>d", fzf.diagnostics_document, "Diagnostics")
map("<leader><leader>", fzf.resume, "Resume last picker")
map("<leader>o", "<cmd>AerialToggle<cr>", "Symbol outline")
map("<leader>O", "<cmd>AerialNavToggle<cr>", "Symbol navigator")
map("<leader>;", function() require("dropbar.api").pick() end, "Pick breadcrumb")
map("<leader>j", fzf.jumps, "Jumplist")
map("<leader>R", fzf.oldfiles, "Recent files")
map("-", "<cmd>Oil<cr>", "Parent directory")
map("[x", function() require("treesitter-context").go_to_context(vim.v.count1) end, "Jump to context")
vim.keymap.set({ "n", "x", "o" }, "s", function() require("flash").jump() end, { desc = "Flash jump" })
vim.keymap.set({ "n", "x", "o" }, "S", function() require("flash").treesitter() end, { desc = "Flash tree-sitter select" })

-- Tree-sitter motions: ]m/[m between functions, ]]/[[ between types; ; and , repeat them.
local ts_move = require("nvim-treesitter-textobjects.move")
local ts_select = require("nvim-treesitter-textobjects.select")
local ts_repeat = require("nvim-treesitter-textobjects.repeatable_move")
for lhs, spec in pairs({
  ["]m"] = { "goto_next_start", "@function.outer", "Next function" },
  ["[m"] = { "goto_previous_start", "@function.outer", "Previous function" },
  ["]M"] = { "goto_next_end", "@function.outer", "Next function end" },
  ["[M"] = { "goto_previous_end", "@function.outer", "Previous function end" },
  ["]]"] = { "goto_next_start", "@class.outer", "Next type" },
  ["[["] = { "goto_previous_start", "@class.outer", "Previous type" },
  ["]a"] = { "goto_next_start", "@parameter.inner", "Next argument" },
  ["[a"] = { "goto_previous_start", "@parameter.inner", "Previous argument" },
}) do
  vim.keymap.set({ "n", "x", "o" }, lhs, function()
    ts_move[spec[1]](spec[2], "textobjects")
  end, { desc = spec[3] })
end
for lhs, query in pairs({ af = "@function.outer", ["if"] = "@function.inner", ac = "@class.outer", ic = "@class.inner", aa = "@parameter.outer", ia = "@parameter.inner" }) do
  vim.keymap.set({ "x", "o" }, lhs, function()
    ts_select.select_textobject(query, "textobjects")
  end, { desc = query })
end
vim.keymap.set({ "n", "x", "o" }, ";", ts_repeat.repeat_last_move_next)
vim.keymap.set({ "n", "x", "o" }, ",", ts_repeat.repeat_last_move_previous)
vim.keymap.set({ "n", "x", "o" }, "f", ts_repeat.builtin_f_expr, { expr = true })
vim.keymap.set({ "n", "x", "o" }, "F", ts_repeat.builtin_F_expr, { expr = true })
vim.keymap.set({ "n", "x", "o" }, "t", ts_repeat.builtin_t_expr, { expr = true })
vim.keymap.set({ "n", "x", "o" }, "T", ts_repeat.builtin_T_expr, { expr = true })

---------------------------------------------------------------------------------------------------
-- PR review: diff the working copy against its base, then navigate with LSP inside the diff.
---------------------------------------------------------------------------------------------------

-- The fork point with trunk: jj's view when the repo has one, else git's merge base with the
-- remote default branch.
local function review_base()
  local jj = vim.fn.systemlist({ "jj", "log", "--no-graph", "-r", "fork_point(trunk() | @)", "-T", "commit_id" })
  if vim.v.shell_error == 0 and jj[1] and jj[1] ~= "" then
    return jj[1]
  end
  local head = vim.fn.systemlist({ "git", "rev-parse", "--abbrev-ref", "origin/HEAD" })[1] or "origin/main"
  local base = vim.fn.systemlist({ "git", "merge-base", "HEAD", head })[1]
  return base
end

vim.api.nvim_create_user_command("Review", function(cmd)
  local base = cmd.args ~= "" and cmd.args or review_base()
  vim.cmd("DiffviewOpen " .. base)
end, { nargs = "?", desc = "Diff the working copy against its base (or a given revision)" })

map("<leader>gr", "<cmd>Review<cr>", "Review against base")
map("<leader>gq", "<cmd>DiffviewClose<cr>", "Close review")
map("<leader>gh", "<cmd>DiffviewFileHistory %<cr>", "File history")
map("]h", function() require("gitsigns").nav_hunk("next") end, "Next hunk")
map("[h", function() require("gitsigns").nav_hunk("prev") end, "Previous hunk")
map("<leader>gb", function() require("gitsigns").blame_line({ full = true }) end, "Blame line")
map("<leader>gp", "<cmd>Octo pr list<cr>", "GitHub PRs")
map("<leader>gP", "<cmd>Octo review<cr>", "Review the checked-out PR")
