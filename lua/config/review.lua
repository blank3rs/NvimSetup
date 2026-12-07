-- Review comments: pin a comment to a line or selection, then hand the list to an agent.
--   ␣k  comment on this line / selection (on an existing one: edit; empty text: remove)
--   ␣K  list open comments
-- Saved per project in <git root>/.review.md as a markdown checklist (git-ignored).
-- Agents tick items `- [x]`; ticked items vanish here and are dropped on the next save.
local M = {}

local FILE = ".review.md"
local ns = vim.api.nvim_create_namespace("review")
local notes = {} ---@type {file:string, s:integer, e:integer, text:string, id?:integer, buf?:integer}[]
local loaded = { path = nil, mtime = nil }

local function root()
  local dir = vim.fs.root(0, ".git") or vim.uv.cwd()
  return vim.fs.normalize(dir)
end

local function path() return root() .. "/" .. FILE end

local function rel(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or vim.bo[buf].buftype ~= "" then return nil end
  local r = root() .. "/"
  name = vim.fs.normalize(name)
  return name:sub(1, #r) == r and name:sub(#r + 1) or name
end

local function mtime(p)
  local st = vim.uv.fs_stat(p)
  return st and st.mtime.sec .. "." .. st.mtime.nsec
end

-- Pull current line numbers from extmarks (code moves as you edit).
local function sync()
  for _, n in ipairs(notes) do
    if n.id and n.buf and vim.api.nvim_buf_is_valid(n.buf) then
      local m = vim.api.nvim_buf_get_extmark_by_id(n.buf, ns, n.id, { details = true })
      if m[1] then
        n.s = m[1] + 1
        n.e = math.max(n.s, (m[3].end_row or m[1]) + 1)
      end
    end
  end
end

local function snippet(n)
  local full = root() .. "/" .. n.file
  local buf = vim.fn.bufnr(full)
  local lines = buf ~= -1 and vim.api.nvim_buf_is_loaded(buf)
      and vim.api.nvim_buf_get_lines(buf, n.s - 1, n.e, false)
      or (vim.uv.fs_stat(full) and vim.list_slice(vim.fn.readfile(full, "", n.e), n.s, n.e) or {})
  local ft = vim.filetype.match({ filename = full }) or ""
  return ft, lines
end

local function save()
  sync()
  local p = path()
  if #notes == 0 then
    os.remove(p)
    loaded.mtime = nil
    return
  end
  local out = {
    "# Review",
    "",
    "<!-- Written by nvim (space k). Agents: work through the open items; tick each `- [x]` when done.",
    "     Paths are relative to this folder; line ranges are 1-based and inclusive. -->",
    "",
  }
  for _, n in ipairs(notes) do
    local range = n.s == n.e and tostring(n.s) or (n.s .. "-" .. n.e)
    out[#out + 1] = ("- [ ] %s:%s — %s"):format(n.file, range, n.text)
    local ft, lines = snippet(n)
    if #lines > 0 then
      out[#out + 1] = "  ```" .. ft
      for _, l in ipairs(lines) do out[#out + 1] = "  " .. l end
      out[#out + 1] = "  ```"
    end
  end
  vim.fn.writefile(out, p)
  loaded.mtime = mtime(p)

  -- keep it out of commits
  local exclude = root() .. "/.git/info/exclude"
  if vim.uv.fs_stat(root() .. "/.git/info") then
    local ex = vim.uv.fs_stat(exclude) and vim.fn.readfile(exclude) or {}
    if not vim.tbl_contains(ex, FILE) then vim.fn.writefile({ FILE }, exclude, "a") end
  end
end

-- Render one buffer: accent bar over the range, the comment on its own line underneath.
local function render(buf)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local file = rel(buf)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  if not file then return end
  local count = vim.api.nvim_buf_line_count(buf)
  for _, n in ipairs(notes) do
    if n.file == file and n.s <= count then
      local e = math.min(n.e, count)
      n.buf = buf
      n.id = vim.api.nvim_buf_set_extmark(buf, ns, n.s - 1, 0, {
        end_row = e - 1, sign_text = "┃", sign_hl_group = "ReviewSign", priority = 50,
      })
      for l = n.s + 1, e do
        vim.api.nvim_buf_set_extmark(buf, ns, l - 1, 0, { sign_text = "┃", sign_hl_group = "ReviewSign", priority = 50 })
      end
      local code = vim.api.nvim_buf_get_lines(buf, n.s - 1, n.s, false)[1] or ""
      local indent = code:match("^%s*"):gsub("\t", string.rep(" ", vim.bo[buf].tabstop))
      vim.api.nvim_buf_set_extmark(buf, ns, e - 1, 0, {
        virt_lines = { { { indent .. "╰─ ", "ReviewSign" }, { n.text, "ReviewText" } } },
        priority = 50,
      })
    end
  end
end

local function render_all()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then render(b) end
  end
end

-- (Re)read the file when it changed on disk, e.g. an agent ticked items.
local function load()
  local p = path()
  local mt = mtime(p)
  if loaded.path == p and loaded.mtime == mt then return end
  loaded.path, loaded.mtime = p, mt
  notes = {}
  if mt then
    for _, line in ipairs(vim.fn.readfile(p)) do
      local done, file, s, e, text = line:match("^%- %[([ xX])%] (.-):(%d+)%-?(%d*) — (.*)$")
      if done == " " then
        notes[#notes + 1] = { file = file, s = tonumber(s), e = tonumber(e) or tonumber(s), text = text }
      end
    end
  end
  render_all()
end

local function at(buf, s, e)
  local file = rel(buf)
  for i, n in ipairs(notes) do
    if n.file == file and n.s <= e and n.e >= s then return n, i end
  end
end

-- Small input box right under the code.
local function ask(default, title, cb)
  local ib = vim.api.nvim_create_buf(false, true)
  vim.bo[ib].bufhidden = "wipe"
  vim.api.nvim_buf_set_lines(ib, 0, -1, false, { default or "" })
  local win = vim.api.nvim_open_win(ib, true, {
    relative = "cursor", row = 1, col = 0, height = 1,
    width = math.max(40, math.min(80, vim.o.columns - 10)),
    style = "minimal", border = "rounded",
    title = { { " " .. title .. " ", "ReviewTitle" } }, title_pos = "left",
    footer = { { " hold ␣ to talk  ⏎ save  esc cancel ", "ReviewHint" } }, footer_pos = "right",
  })
  vim.wo[win].winhighlight = "NormalFloat:Normal,FloatBorder:ReviewSign"
  require("config.voice").attach(ib, win)
  local done = false
  local function finish(text)
    if done then return end
    done = true
    vim.cmd.stopinsert()
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
    if text then cb(vim.trim(text)) end
  end
  vim.keymap.set({ "i", "n" }, "<CR>", function() finish(vim.api.nvim_buf_get_lines(ib, 0, 1, false)[1]) end, { buffer = ib })
  vim.keymap.set("n", "<Esc>", function() finish(nil) end, { buffer = ib })
  vim.keymap.set("n", "q", function() finish(nil) end, { buffer = ib })
  vim.api.nvim_create_autocmd("WinLeave", { buffer = ib, once = true, callback = function() finish(nil) end })
  vim.cmd.startinsert({ bang = true })
end

function M.add(s, e)
  local buf = vim.api.nvim_get_current_buf()
  local file = rel(buf)
  if not file then return vim.notify("Comments work on files only", vim.log.levels.WARN) end
  load()
  sync()
  if s > e then s, e = e, s end
  local existing, idx = at(buf, s, e)
  local title = existing and ("comment · " .. file .. ":" .. existing.s)
      or ("comment · " .. file .. ":" .. (s == e and s or (s .. "-" .. e)))
  ask(existing and existing.text, title, function(text)
    if existing then
      if text == "" then table.remove(notes, idx) else existing.text = text end
    elseif text ~= "" then
      notes[#notes + 1] = { file = file, s = s, e = e, text = text }
    end
    save()
    render_all()
  end)
end

function M.add_here()
  local l = vim.fn.line(".")
  M.add(l, l)
end

function M.add_visual()
  local s, e = vim.fn.line("v"), vim.fn.line(".")
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  M.add(s, e)
end

function M.list()
  load()
  sync()
  if #notes == 0 then return vim.notify("No open comments") end
  local r = root()
  vim.fn.setqflist({}, " ", {
    title = "Review",
    items = vim.tbl_map(function(n)
      return { filename = r .. "/" .. n.file, lnum = n.s, end_lnum = n.e, col = 1, text = n.text }
    end, notes),
  })
  require("fzf-lua").quickfix({ prompt = "  ", winopts = { title = " Review " } })
end

function M.setup()
  local function hl()
    vim.api.nvim_set_hl(0, "ReviewSign", { link = "DiagnosticWarn", default = true })
    vim.api.nvim_set_hl(0, "ReviewText", { link = "Comment", default = true })
    vim.api.nvim_set_hl(0, "ReviewTitle", { link = "ReviewSign", default = true })
    vim.api.nvim_set_hl(0, "ReviewHint", { link = "Comment", default = true })
  end
  hl()

  vim.keymap.set("n", "<leader>k", M.add_here, { desc = "Comment" })
  vim.keymap.set("x", "<leader>k", M.add_visual, { desc = "Comment on selection" })
  vim.keymap.set("n", "<leader>K", M.list, { desc = "All comments" })

  -- Right-click menu, for mouse/trackpad use.
  vim.cmd([[
    anoremenu PopUp.Comment <Cmd>lua require("config.review").add_here()<CR>
    vnoremenu PopUp.Comment <Cmd>lua require("config.review").add_visual()<CR>
    anoremenu PopUp.All\ comments <Cmd>lua require("config.review").list()<CR>
  ]])

  local g = vim.api.nvim_create_augroup("review", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", { group = g, callback = hl })
  vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained" }, { group = g, callback = load })
  vim.api.nvim_create_autocmd("BufWinEnter", { group = g, callback = function(ev) load(); render(ev.buf) end })
  -- after saving code, write updated line numbers (only if this file has comments)
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = g,
    callback = function(ev)
      local file = rel(ev.buf)
      for _, n in ipairs(notes) do
        if n.file == file then return save() end
      end
    end,
  })
end

return M
