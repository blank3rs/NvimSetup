local o = vim.opt

-- Calm screen: show only what changes a decision (Hick's law / Prägnanz).
o.number = true
o.relativenumber = true
o.cursorline = true
o.cursorlineopt = "number" -- highlight the line number, not a full bar
o.signcolumn = "yes"
o.laststatus = 3 -- one statusline for all splits
o.showmode = false
o.ruler = false
o.shortmess:append("S") -- search count lives in the statusline
o.fillchars = { eob = " ", fold = " ", foldopen = "▾", foldclose = "▸", foldsep = " " }
o.winborder = "rounded"
o.pumheight = 10 -- short menus (Miller's law)
o.wrap = false
o.scrolloff = 8
o.sidescrolloff = 8
o.smoothscroll = true
o.splitright = true
o.splitbelow = true
o.inccommand = "split" -- live preview of :s
o.confirm = true -- ask instead of erroring on unsaved buffers
o.mouse = "a"
o.updatetime = 200 -- snappy CursorHold / git signs (Doherty threshold)
o.timeoutlen = 400

o.expandtab = true
o.tabstop = 4
o.shiftwidth = 4
o.softtabstop = 4
o.smartindent = true

o.ignorecase = true
o.smartcase = true

o.swapfile = false
o.undofile = true -- kept in stdpath("state"), not inside the config
o.clipboard = "unnamedplus"

o.foldlevel = 99
o.foldmethod = "expr"
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldtext = ""

-- Agents edit files under you: reload buffers changed on disk.
o.autoread = true
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "TermLeave" }, {
  callback = function() if vim.fn.getcmdwintype() == "" then vim.cmd.checktime() end end,
})

vim.api.nvim_create_autocmd("TextYankPost", {
  callback = function() vim.hl.on_yank({ timeout = 150 }) end,
})

-- Reopen files where you left them.
vim.api.nvim_create_autocmd("BufReadPost", {
  callback = function(ev)
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Errors only: one signal that stands out (Von Restorff), no warning noise.
local err = { min = vim.diagnostic.severity.ERROR }
vim.diagnostic.config({
  severity_sort = true,
  virtual_text = { severity = err, prefix = "●", spacing = 2 },
  underline = { severity = err },
  signs = { severity = err, text = { [vim.diagnostic.severity.ERROR] = "✘" } },
  float = { source = true },
})
