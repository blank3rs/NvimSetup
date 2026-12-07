-- Colours follow the wallpaper: matugen writes lua/matugen.lua (a base16 palette)
-- and sends SIGUSR1, so every open nvim recolours live.
local M = {}

function M.apply()
  package.loaded.matugen = nil
  local ok, palette = pcall(require, "matugen")
  if ok and type(palette) == "table" then
    require("base16-colorscheme").setup(palette)
  else
    vim.cmd.colorscheme("base16-tomorrow-night")
  end

  local c = require("base16-colorscheme").colors or {}
  local hl = function(g, o) vim.api.nvim_set_hl(0, g, o) end
  -- Transparent so the terminal (also matugen-themed) shows through.
  for _, g in ipairs({ "Normal", "NormalNC", "SignColumn", "LineNr", "EndOfBuffer", "FoldColumn",
    "StatusLine", "StatusLineNC", "WinSeparator", "NormalFloat", "FloatBorder" }) do
    hl(g, vim.tbl_extend("force", vim.api.nvim_get_hl(0, { name = g, link = false }), { bg = "none" }))
  end
  hl("CursorLineNr", { fg = c.base0D, bold = true })
  hl("LineNr", { fg = c.base03 })
  hl("FloatBorder", { fg = c.base03 })
  hl("WinSeparator", { fg = c.base02 })
  hl("DiagnosticError", { fg = c.base08 })
  hl("DiagnosticVirtualTextError", { fg = c.base08, italic = true })
  hl("ReviewSign", { fg = c.base0A })
  hl("ReviewText", { fg = c.base05, italic = true })
  hl("ReviewTitle", { fg = c.base00, bg = c.base0A, bold = true })
  hl("ReviewHint", { fg = c.base03 })
  require("config.voice").highlights(c)
end

local sig = vim.uv.new_signal()
sig:start("sigusr1", vim.schedule_wrap(M.apply))

return M
