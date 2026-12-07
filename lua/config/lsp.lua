-- mason (set up in plugins.lua) installs servers;
-- mason-lspconfig enables every installed server with nvim-lspconfig's defaults.
require("mason-lspconfig").setup({
  ensure_installed = { "lua_ls", "clangd", "basedpyright", "ruff", "rust_analyzer", "ts_ls", "gopls", "jdtls" },
})
vim.lsp.config("lua_ls", { settings = { Lua = { diagnostics = { globals = { "vim" } } } } })

require("blink.cmp").setup({
  keymap = { preset = "default", ["<Tab>"] = { "select_next", "fallback" }, ["<S-Tab>"] = { "select_prev", "fallback" },
    ["<CR>"] = { "accept", "fallback" } },
  completion = { documentation = { auto_show = true } },
  signature = { enabled = true },
})

-- Neovim 0.12 already maps: K hover, grn rename, gra code action, grr references,
-- gri implementation, gO symbols, [d ]d diagnostics, <C-s> signature help.
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    local map = function(lhs, rhs, desc) vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, desc = desc }) end
    map("gd", vim.lsp.buf.definition, "Go to definition")
    map("<leader>vd", vim.diagnostic.open_float, "Show error")
    map("<leader>vs", vim.lsp.buf.workspace_symbol, "Project symbols")
  end,
})

-- Format on save with whichever attached server can format.
vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function(ev)
    if #vim.lsp.get_clients({ bufnr = ev.buf, method = "textDocument/formatting" }) > 0 then
      vim.lsp.buf.format({ bufnr = ev.buf, timeout_ms = 1000 })
    end
  end,
})
