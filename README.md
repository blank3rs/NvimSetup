# NvimSetup

Neovim 0.12+ config. Built-in `vim.pack` and LSP, ~300 lines, ~40 ms startup.

Install: `git clone https://github.com/blank3rs/NvimSetup ~/.config/nvim && nvim` (plugins, parsers and language servers install on first launch).

Needs: `git`, `fzf`, `rg`, `fd`, a C compiler; optional `lazygit`.

## Keys (space = leader; press it and pause to see the rest)

| Key | Does |
|---|---|
| `␣f…` | find: files, grep, buffers, recent, word, symbols, errors, help |
| `␣g…` | git: lazygit, blame, preview/stage/reset change, diff |
| `␣a` / `␣1–4` / `Ctrl-e` | pin file / jump to pin / pin list |
| `-` / `␣m` | file explorer (edit the listing to rename/move/delete) |
| `/` / `Ctrl-f` | search in file / fuzzy search in file |
| `␣u` | undo tree |
| `␣k` / `␣K` | review comment on line or selection (again to edit, empty to remove) / list all |
| hold `space` in the comment box | talk; let go and the words are typed (local Bark server, `$DICTATE_URL`) |
| `gd`, `K`, `grn`, `gra`, `grr` | definition, hover, rename, code action, references |

Review comments go to `<git root>/.review.md` (a markdown checklist, git-ignored). Ask an agent to work through it and tick items `- [x]`; ticked ones disappear.

Only errors are shown. Files changed on disk (e.g. by agents) reload automatically.
Colours come from `lua/matugen.lua` if present (written by matugen from the wallpaper), else base16 tomorrow-night.
