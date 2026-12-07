-- Neovim 0.12+: built-in plugin manager (vim.pack) and LSP config.
vim.loader.enable()
vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("config.options")
require("config.keymaps")
require("config.plugins")
require("config.lsp")
require("config.review").setup()
