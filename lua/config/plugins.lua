local gh = function(repo) return "https://github.com/" .. repo end

vim.pack.add({
  gh("RRethy/base16-nvim"),
  gh("nvim-tree/nvim-web-devicons"),
  gh("nvim-lua/plenary.nvim"),
  gh("ibhagwan/fzf-lua"),
  { src = gh("ThePrimeagen/harpoon"), version = "harpoon2" },
  gh("stevearc/oil.nvim"),
  gh("lewis6991/gitsigns.nvim"),
  gh("folke/which-key.nvim"),
  { src = gh("nvim-treesitter/nvim-treesitter"), version = "main" },
  gh("nvim-lualine/lualine.nvim"),
  gh("windwp/nvim-autopairs"),
  { src = gh("saghen/blink.cmp"), version = vim.version.range("1") }, -- tagged = prebuilt fuzzy binary
  gh("rafamadriz/friendly-snippets"),
  gh("neovim/nvim-lspconfig"),
  gh("mason-org/mason.nvim"),
  gh("mason-org/mason-lspconfig.nvim"),
  gh("j-hui/fidget.nvim"),
})

require("config.theme").apply()
local map = vim.keymap.set

-- Finder: fzf-lua (native fzf, fastest on big repos), same keys as your telescope setup.
local fzf = require("fzf-lua")
fzf.setup({
  "default-title",
  winopts = { height = 0.85, width = 0.85, preview = { horizontal = "right:60%" }, backdrop = 100 },
  files = { hidden = true, git_icons = false },
  fzf_colors = true,
})
fzf.register_ui_select()
map("n", "<leader>ff", fzf.files, { desc = "Files" })
map("n", "<leader>fg", fzf.live_grep, { desc = "Grep" })
map("n", "<leader>fb", fzf.buffers, { desc = "Buffers" })
map("n", "<leader>fr", fzf.oldfiles, { desc = "Recent" })
map("n", "<leader>fw", fzf.grep_cword, { desc = "Word under cursor" })
map("n", "<leader>fs", fzf.lsp_document_symbols, { desc = "Symbols" })
map("n", "<leader>fd", fzf.diagnostics_workspace, { desc = "Diagnostics" })
map("n", "<leader>fh", fzf.helptags, { desc = "Help" })
map("n", "<leader>/", fzf.blines, { desc = "Find in file" })
map("n", "<C-f>", fzf.blines, { desc = "Find in file" })

-- Harpoon: 4 pinned files, one keystroke each.
local harpoon = require("harpoon")
harpoon:setup()
map("n", "<leader>a", function() harpoon:list():add() end, { desc = "Pin file" })
map("n", "<C-e>", function() harpoon.ui:toggle_quick_menu(harpoon:list()) end, { desc = "Pinned files" })
for i = 1, 4 do
  map("n", "<leader>" .. i, function() harpoon:list():select(i) end, { desc = "Pinned " .. i })
end

-- Files: edit the directory like a buffer (rename/move/delete by editing text).
require("oil").setup({
  default_file_explorer = true,
  columns = { "icon", { "mtime", format = "%b %d %H:%M", highlight = "Comment" } },
  view_options = { show_hidden = true },
  win_options = { number = false, relativenumber = false, signcolumn = "no" },
  float = { padding = 4, max_width = 100 },
})
map("n", "-", "<cmd>Oil<CR>", { desc = "Parent directory" })
map("n", "<leader>m", "<cmd>Oil --float<CR>", { desc = "File explorer" })

-- Git: thin bars in the gutter, hunks on demand.
local gs = require("gitsigns")
gs.setup({
  current_line_blame = true,
  current_line_blame_opts = { virt_text = false, delay = 300 },
  current_line_blame_formatter = "<author>, <author_time:%R>",
  signs = { add = { text = "▎" }, change = { text = "▎" }, delete = { text = "▁" },
    topdelete = { text = "▔" }, changedelete = { text = "▎" }, untracked = { text = "┆" } },
})
map("n", "]h", function() gs.nav_hunk("next") end, { desc = "Next hunk" })
map("n", "[h", function() gs.nav_hunk("prev") end, { desc = "Prev hunk" })
map("n", "<leader>gp", gs.preview_hunk_inline, { desc = "Preview hunk" })
map("n", "<leader>gr", gs.reset_hunk, { desc = "Reset hunk" })
map("n", "<leader>gs", gs.stage_hunk, { desc = "Stage hunk" })
map("n", "<leader>gb", gs.blame_line, { desc = "Blame line" })
map("n", "<leader>gd", gs.diffthis, { desc = "Diff file" })

-- Press <leader> (or g, ], z…) and pause: a slim strip lists what comes next.
local wk = require("which-key")
wk.setup({
  preset = "classic",
  delay = 300,
  show_help = false,
  show_keys = false,
  win = { border = "none", padding = { 0, 1 }, title = false, wo = { winblend = 0 } },
  layout = { spacing = 4, width = { min = 18, max = 32 } },
  icons = { mappings = false, separator = "", group = "+", breadcrumb = "" },
  sort = { "group", "alphanum" },
})
-- Holding space (key repeat) keeps the strip open while you think, instead of
-- falling through as cursor moves. which-key has no option for this, so wrap its key check.
local wk_state = require("which-key.state")
local check = wk_state.check
wk_state.check = function(state, key)
  if key == "<Space>" and state.node and state.node.keys == "<Space>" then
    return state.node
  end
  return check(state, key)
end
wk.add({
  { "<leader>f", group = "find" },
  { "<leader>g", group = "git" },
  { "<leader>v", group = "code" },
  { "<leader>1", desc = "pinned 1–4" },
  { "<leader>2", hidden = true }, { "<leader>3", hidden = true }, { "<leader>4", hidden = true },
})

-- mason first, so its bin dir (tree-sitter CLI, servers) is on PATH.
require("mason").setup({ ui = { border = "rounded" } })

-- Treesitter (main branch): parsers need the tree-sitter CLI, installed via mason on first run.
local parsers = { "c", "cpp", "rust", "python", "java", "go", "lua", "javascript", "typescript", "tsx",
  "json", "toml", "yaml", "bash", "markdown", "markdown_inline", "vim", "vimdoc", "query", "diff", "gitcommit" }
local function install_parsers() require("nvim-treesitter").install(parsers) end
local reg = require("mason-registry")
if reg.is_installed("tree-sitter-cli") then
  install_parsers()
else
  reg.refresh(function()
    reg.get_package("tree-sitter-cli"):install({}, vim.schedule_wrap(function(ok) if ok then install_parsers() end end))
  end)
end
vim.api.nvim_create_autocmd("FileType", {
  callback = function(ev)
    if pcall(vim.treesitter.start, ev.buf) then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

-- Statusline: mode · file · git/diagnostics · position. Nothing else.
require("lualine").setup({
  options = { theme = "auto", globalstatus = true, component_separators = "", section_separators = "" },
  extensions = { "fzf", "oil", "quickfix", "man" },
  sections = {
    lualine_a = { "mode" },
    lualine_b = { "branch" },
    lualine_c = { { "filename", path = 1, symbols = { modified = " ●", readonly = " ro" } } },
    lualine_x = { "searchcount", { "diagnostics", sections = { "error" } }, "diff",
      { function() return vim.b.gitsigns_blame_line or "" end, color = "Comment" } },
    lualine_y = { "filetype" },
    lualine_z = { "location" },
  },
})

require("nvim-autopairs").setup({})
require("fidget").setup({ notification = { window = { winblend = 0 } } })
