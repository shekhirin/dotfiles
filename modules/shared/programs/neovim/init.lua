-- Terminal-first code reading: LSP navigation, pickers and PR diffs. Editing stays minimal.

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

require("gitsigns").setup({})
require("diffview").setup({ enhanced_diff_hl = true })

local fzf = require("fzf-lua")
fzf.setup({ "default-title" })

---------------------------------------------------------------------------------------------------
-- Rust: rust-glancer by default, rust-analyzer on demand (:RustLsp analyzer|glancer).
---------------------------------------------------------------------------------------------------

vim.lsp.config("rust_glancer", {
  cmd = { vim.g.rust_glancer_bin or "rust-glancer", "lsp" },
  filetypes = { "rust" },
  root_markers = { "Cargo.lock", "Cargo.toml", ".git" },
})

vim.lsp.config("rust_analyzer", {
  cmd = { vim.g.rust_analyzer_bin or "rust-analyzer" },
  settings = {
    ["rust-analyzer"] = {
      cargo = { targetDir = true, features = "all" },
      check = { command = "clippy", extraArgs = { "--no-deps" }, features = "all" },
      rustfmt = { extraArgs = { "+nightly" } },
      workspace = { symbol = { search = { kind = "all_symbols" } } },
    },
  },
})

local rust_servers = { glancer = "rust_glancer", analyzer = "rust_analyzer" }
local active_rust = "glancer"

local function use_rust_server(name)
  for key, server in pairs(rust_servers) do
    local enabled = key == name
    vim.lsp.enable(server, enabled)
    if not enabled then
      for _, client in ipairs(vim.lsp.get_clients({ name = server })) do
        client:stop()
      end
    end
  end
  active_rust = name
  -- Re-attach open Rust buffers to the selected server.
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "rust" then
      vim.api.nvim_exec_autocmds("FileType", { buffer = buf })
    end
  end
end

vim.api.nvim_create_user_command("RustLsp", function(cmd)
  local name = cmd.args ~= "" and cmd.args or (active_rust == "glancer" and "analyzer" or "glancer")
  if not rust_servers[name] then
    vim.notify("RustLsp: expected glancer or analyzer", vim.log.levels.ERROR)
    return
  end
  use_rust_server(name)
  vim.notify("Rust LSP: " .. name)
end, {
  nargs = "?",
  complete = function()
    return { "glancer", "analyzer" }
  end,
})

vim.lsp.enable({ "rust_glancer", "nixd" })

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
