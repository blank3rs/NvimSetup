-- Push-to-talk for text boxes: hold space, speak, let go; the words are typed in.
-- Terminals don't report key release, so a hold is read from key repeat
-- (Hyprland: 240 ms delay, 35/s): spaces arriving <60 ms apart can't be typed by hand.
-- Audio: pw-record (raw 16 kHz mono) → WAV → POST to the Bark dictate server
-- (OpenAI-style /v1/audio/transcriptions; socket-activated, override with $DICTATE_URL).
local M = {}

local URL = (vim.env.DICTATE_URL or "http://127.0.0.1:8765") .. "/v1/audio/transcriptions"
local RATE = 16000
local REPEAT_GAP = 60 -- ms; closer than this = key repeat
local STREAK_GAP = 400 -- ms; a pause longer than this starts a new streak
local RELEASE = 110 -- ms without a repeat = key released
local BARS = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }
local SPIN = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

local ns = vim.api.nvim_create_namespace("voice")

local function now() return vim.uv.hrtime() / 1e6 end

-- LuaJIT has no string.pack: little-endian ints by hand.
local function u16(v) return string.char(v % 256, math.floor(v / 256) % 256) end
local function u32(v) return u16(v % 65536) .. u16(math.floor(v / 65536)) end

local function wav(pcm)
  local n = #pcm
  return "RIFF" .. u32(36 + n) .. "WAVEfmt " .. u32(16) .. u16(1) .. u16(1) .. u32(RATE) .. u32(RATE * 2)
      .. u16(2) .. u16(16) .. "data" .. u32(n) .. pcm
end

-- Loudness of a raw s16le chunk in dB (sampled every 8th frame; plenty for a meter).
local function level(chunk)
  local sum, count = 0, 0
  for i = 1, #chunk - 1, 16 do
    local lo, hi = chunk:byte(i, i + 1)
    local s = lo + hi * 256
    if s >= 32768 then s = s - 65536 end
    sum, count = sum + s * s, count + 1
  end
  if count == 0 then return 0 end
  return 20 * math.log10(math.sqrt(sum / count) + 1)
end

---Attach push-to-talk to an input buffer shown in `win`.
---@param buf integer
---@param win integer
function M.attach(buf, win)
  local st = { times = {}, rec = nil, pcm = {}, levels = {}, timer = nil, anim = nil, busy = false }
  local orig = {
    title = vim.api.nvim_win_get_config(win).title,
    hl = vim.wo[win].winhighlight,
  }

  local function decorate(text, hl, border_hl, title)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    if text then
      vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, { virt_text = { { text, hl } }, virt_text_pos = "right_align" })
    end
    if vim.api.nvim_win_is_valid(win) then
      vim.wo[win].winhighlight = border_hl and ("NormalFloat:Normal,FloatBorder:" .. border_hl) or orig.hl
      vim.api.nvim_win_set_config(win, { title = title or orig.title })
    end
  end

  local function stop_anim()
    if st.anim then st.anim:stop(); st.anim:close(); st.anim = nil end
  end

  local function draw_meter()
    local out, tick = {}, math.floor(now() / 400) % 2
    for i = #st.levels - 13, #st.levels do
      local l = st.levels[i] or 0
      out[#out + 1] = BARS[math.max(1, math.min(#BARS, math.floor(l * #BARS + 0.5) + 1))]
    end
    decorate((tick == 0 and "● " or "  ") .. table.concat(out) .. " ", "VoiceLive", "VoiceLive",
      { { " listening ", "VoiceTitle" } })
  end

  local function insert(text)
    if not (vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_win_is_valid(win)) then return end
    local row, col = unpack(vim.api.nvim_win_get_cursor(win))
    local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
    if col > 0 and not line:sub(col, col):match("%s") then text = " " .. text end
    vim.api.nvim_buf_set_text(buf, row - 1, col, row - 1, col, { text })
    vim.api.nvim_win_set_cursor(win, { row, col + #text })
  end

  local function finish()
    if st.timer then st.timer:stop(); st.timer:close(); st.timer = nil end
    local rec = st.rec
    st.rec = nil
    if not rec then return end
    rec:kill("sigterm")
    local pcm = table.concat(st.pcm)
    st.pcm, st.levels = {}, {}
    stop_anim()
    if #pcm < RATE * 2 * 0.3 then return decorate(nil) end -- under 0.3 s: nothing said

    local path = vim.fn.tempname() .. ".wav"
    local f = assert(io.open(path, "wb"))
    f:write(wav(pcm))
    f:close()

    st.busy = true
    local i = 0
    st.anim = vim.uv.new_timer()
    st.anim:start(0, 80, vim.schedule_wrap(function()
      i = i % #SPIN + 1
      decorate(SPIN[i] .. " ", "VoiceBusy", "VoiceBusy", { { " transcribing ", "VoiceBusyTitle" } })
    end))
    vim.system({ "curl", "-sS", "--fail-with-body", "--max-time", "60", "-F", "file=@" .. path .. ";type=audio/wav",
      "-F", "response_format=json", URL }, { text = true },
      vim.schedule_wrap(function(res)
        os.remove(path)
        st.busy = false
        stop_anim()
        decorate(nil)
        local ok, out = pcall(vim.json.decode, res.stdout or "")
        local text = ok and type(out) == "table" and vim.trim(out.text or "") or ""
        if res.code ~= 0 then
          local why = vim.trim((res.stderr or "") .. " " .. (res.stdout or ""))
          vim.notify("Voice: " .. (why ~= "" and why or "transcription failed"), vim.log.levels.WARN)
        elseif text ~= "" then
          insert(text)
        end
      end))
  end

  local function arm_release()
    st.timer = st.timer or vim.uv.new_timer()
    st.timer:stop()
    st.timer:start(RELEASE, 0, vim.schedule_wrap(finish))
  end

  local function start()
    st.pcm, st.levels, st.floor = {}, {}, nil
    st.rec = vim.system({ "pw-record", "--rate", tostring(RATE), "--channels", "1", "--format", "s16",
      "--latency", "30ms", "--raw", "-" }, {
      stdout = function(_, chunk)
        if chunk and st.rec then
          st.pcm[#st.pcm + 1] = chunk
          -- relative to the room's noise floor, so any mic gain gives a lively meter
          local db = level(chunk)
          st.floor = math.min((st.floor or db) + 0.1, db)
          st.levels[#st.levels + 1] = math.max(0, math.min(1, (db - st.floor - 2) / 18))
        end
      end,
    })
    st.anim = vim.uv.new_timer()
    st.anim:start(0, 50, vim.schedule_wrap(draw_meter))
    arm_release()
  end

  -- Space: type it, unless the spaces are coming in as key repeat (= held).
  vim.keymap.set("i", "<Space>", function()
    if st.busy then return "" end
    if st.rec then
      arm_release()
      return ""
    end
    local t = now()
    local times = st.times
    if #times > 0 and t - times[#times] > STREAK_GAP then st.times, times = {}, {} end
    times[#times + 1] = t
    local n = #times
    if n >= 3 and t - times[n - 1] < REPEAT_GAP and times[n - 1] - times[n - 2] < STREAK_GAP then
      local typed = n - 1 -- spaces of this streak already in the buffer
      st.times = {}
      vim.schedule(function()
        -- take back the spaces the hold typed before it was recognised
        local row, col = unpack(vim.api.nvim_win_get_cursor(win))
        local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
        local from = col
        while from > 0 and col - from < typed and line:sub(from, from) == " " do from = from - 1 end
        vim.api.nvim_buf_set_text(buf, row - 1, from, row - 1, col, {})
        vim.api.nvim_win_set_cursor(win, { row, from })
        start()
      end)
      return ""
    end
    return " "
  end, { buffer = buf, expr = true, replace_keycodes = true })

  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    once = true,
    callback = function()
      if st.rec then st.rec:kill("sigterm"); st.rec = nil end
      if st.timer then st.timer:stop(); st.timer:close(); st.timer = nil end
      stop_anim()
    end,
  })
end

function M.highlights(c)
  local hl = function(g, o) vim.api.nvim_set_hl(0, g, o) end
  hl("VoiceLive", { fg = c.base08 })
  hl("VoiceTitle", { fg = c.base00, bg = c.base08, bold = true })
  hl("VoiceBusy", { fg = c.base0D })
  hl("VoiceBusyTitle", { fg = c.base00, bg = c.base0D, bold = true })
end

return M
