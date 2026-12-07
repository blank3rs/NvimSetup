local map = vim.keymap.set

map("n", "<Esc>", "<cmd>nohlsearch<CR>")
map("n", "<leader>u", function()
  vim.cmd.packadd("nvim.undotree") -- ships with Neovim 0.12
  require("undotree").open()
end, { desc = "Undo tree" })

-- Move selected lines, keep selection
map("v", "J", ":m '>+1<CR>gv=gv", { silent = true })
map("v", "K", ":m '<-2<CR>gv=gv", { silent = true })

-- Splits: Ctrl + hjkl
for _, k in ipairs({ "h", "j", "k", "l" }) do
  map("n", "<C-" .. k .. ">", "<C-w>" .. k)
end

-- lazygit in a floating terminal
map("n", "<leader>gg", function()
  local buf = vim.api.nvim_create_buf(false, true)
  local w, h = math.floor(vim.o.columns * 0.9), math.floor(vim.o.lines * 0.85)
  vim.api.nvim_open_win(buf, true, {
    relative = "editor", width = w, height = h, row = (vim.o.lines - h) / 2, col = (vim.o.columns - w) / 2,
  })
  vim.fn.jobstart("lazygit", { term = true, on_exit = function() vim.api.nvim_buf_delete(buf, { force = true }) end })
  vim.cmd.startinsert()
end, { desc = "Lazygit" })
