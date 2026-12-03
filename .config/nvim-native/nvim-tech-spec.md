# Neovim config spec

A plain-English spec for my Neovim config, built from vanilla Neovim one step at a time.
It says **what** I want and **why**. The agent writes the Lua.


---

## How to use this spec

**Where things live**
- **New config (build here):** `/Users/anuragkumar/dotfiles-public.native-nvim/.config/nvim-native/`, inside the `native-nvim` git worktree of my dotfiles. All edits go in this folder only.
  - `~/.config/nvim-native` is a symlink to it, so `NVIM_APPNAME=nvim-native nvim` runs it. I use the alias `nn`; the agent uses the full command, since aliases don't exist in its shell. Plugins and data go to `~/.local/share/nvim-native`, separate from the original's.
- **Original config (reference only):** `/Users/anuragkumar/.config/nvim/`, the LazyVim setup. Never edit it. Check it when a step is unclear, something breaks, or you need the exact current behaviour, options or keymaps.
  - The LazyVim defaults it builds on are in `~/.local/share/nvim/lazy/LazyVim/lua/lazyvim/`.

**Guiding rule: close to the original, minus the dead weight**
- By default, keep behaviour, keymaps and plugin choices as close to the original as you can, so muscle memory carries over. This is a preference, not a hard rule.
- Drop or replace a plugin when it is redundant, meaning a built-in or another plugin already covers it, or when it adds little.
  - Say so in the step, give the reason in one line, and let me decide before removing anything I use daily.

**Plugin versions**
- Every plugin is installed fresh at its **latest version**. Don't copy commits or pins from the original's `lazy-lock.json`, since that file is only a record of today.
- In `vim.pack.add`, leave out `version` so each plugin tracks its default branch.
  - Pin only where it's needed, with a one-line comment saying why: blink.cmp uses the latest release range so it gets its prebuilt fuzzy binary, and the oil fork tracks branch `fix/632`.
- If a plugin's latest version changed its setup or options compared with the original config, follow the plugin's current docs, not the old config, and tell me what changed.

**Git: hands off**
- The agent **never commits, pushes, stages, stashes or rewrites history**. No `git add`, `git commit`, `git push`, `git stash`, `git reset` or `git checkout -- <file>`.
- Read-only git (`status`, `diff`, `log`, `show`) is fine.
- I review and commit every step myself.

**Workflow, per step**
1. Ask the agent to implement **one** step (e.g. "implement 2.3").
2. `:wa`, then `:restart` (or `ZR`) and try the step's **Try it** checks myself.
3. Review the diff in lazygit and commit it myself.

**Prompt for the agent**
> Read `nvim-tech-spec.md` and the current config in `~/dotfiles-public.native-nvim/.config/nvim-native/`. Implement only step `<N>` there. Add nothing the step doesn't ask for.
> Use `~/.config/nvim/` (the original LazyVim config) as read-only reference for how things behave today.
> If the spec, the new config and the original disagree, or a choice is mine to make, ask me before guessing.
> If a plugin in this step looks redundant or low-impact, say so with a one-line reason instead of silently adding or dropping it.
> Check lightly: `NVIM_APPNAME=nvim-native nvim --headless +qa` must start with no errors, and `:verbose map <key>` for any new keymap.
> Don't build test projects or drive the UI. I'll test the behaviour myself.
> Use the latest version of every plugin. Never commit, push, stage or stash anything; leave all git writes to me.

**Where the agent runs**
In a separate kitty split, not `:terminal`, because `:restart` kills Neovim's terminals. `<C-h/j/k/l>` moves between Neovim and kitty.

---

## 0. Prerequisites

- **0.1 Neovim** 0.12.6 (installed). Needed for `vim.pack`, `vim.lsp.enable`, ui2 and `:restart`.
- **0.2 CLI tools**: git, ripgrep, fd, lazygit, tree-sitter CLI plus a C compiler, curl/tar, Node + npm, Go, Python 3, a JDK, Xcode CLT (for `sourcekit-lsp`).
- **0.3 Font**: a Nerd Font in kitty.
- **0.4 Git**: I commit on the `native-nvim` branch, from the worktree; the agent never does. `nvim-pack-lock.json` gets committed so the versions installed now are recorded.
  - My `~/.gitconfig` rewrites GitHub URLs with a token, and `vim.pack` can copy that rewritten URL into the lockfile. After any step that installs plugins, check it has no token before committing.

## 1. Foundation (no plugins)

- **1.0 Start**: `init.lua` turns on `vim.loader`, then loads my modules. Everything lives under `lua/anurag/` so module names never clash with a plugin's.
- **1.1 Layout**
  ```
  init.lua
  after/lsp/          one file per language server's settings
  lua/anurag/config/  options, keymaps, autocmds, commands
  lua/anurag/plugins/ init.lua + one file per area (ui, snacks, editor, lsp, treesitter, markdown, debug, lang)
  lua/anurag/utils/   small shared helpers (root, icons, map, tabline, lualine, session)
  ```
  - `plugins/init.lua` holds, in order:
    - the one `PackChanged` hook, with every build step;
    - one `vim.pack.add({...})` listing every plugin, grouped by area with comments, so installs run in one batch and every plugin is loaded before any setup runs;
    - loading the area files in a fixed order.
  - Each area file sets its plugins up and holds their keymaps, with a `-- ── name ──` header per plugin. It never calls `vim.pack.add` itself.
  - A plugin moves to its own file only when its section grows past ~150 lines.
- **1.2 Leader and basics**:
  - Leader is Space. Use the system clipboard. Indent with 2 spaces. Keep a block cursor everywhere.
  - Carried over from the original: `timeoutlen` 1500, `mousemodel=extend`, the node/python3/perl/ruby providers off.
  - Turn off the built-in plugins LazyVim turned off: gzip, matchit, tar, tutor, zip, man, spellfile, rplugin, and `net` (opens http/https URLs as files). Keep matchparen. tohtml needs nothing, since 0.12 only loads it on `:packadd`.
  - netrw stays on until oil replaces it in 3.5.
- **1.3 Look of the buffer**:
  - Absolute line numbers, not relative. Soft-wrap long lines.
  - Always show the sign column. Highlight the cursor line only in the focused window.
  - One global statusline. Rounded borders on all floats (`winborder`), so no plugin needs its own border setting.
- **1.4 Search, files, undo**:
  - Smart-case search. Persistent undo. No swap files.
  - Auto-reload a file when it changes on disk, because agents edit files under me.
  - `exrc` on, so a project can keep its own `.nvim.lua` (used for debug configs in step 8).
- **1.5 Splits and folds**: new splits open right and below. Treesitter folds, all open by default.
- **1.6 Messages**: turn on ui2 (floating messages, long output in a pager). Only if it can't hide the noisy messages ("No information available", leetcode "Pending…/Judging…", jdtls progress) do I add noice, in step 2.
- **1.7 Autocmds**:
  - Highlight on yank. Restore the cursor position on reopen. `q` closes help, quickfix and similar windows.
  - Create missing parent folders on save. Equalise splits on resize.
  - Dropped from the original: turning off `paste` (never on, with bracketed paste) and no concealing in json/jsonc/markdown (conceallevel is already 0 without LazyVim; markdown's is set by render-markdown in 7.1).
- **1.8 Core keymaps**:
  - `J`/`K` in visual mode move the selection.
  - `j`/`k` move by screen line on wrapped text, and by real line with a count.
  - `<C-d>`/`<C-u>`/`n`/`N` keep the cursor centred.
  - `x` and `<leader>p` (visual) don't overwrite the yank register.
  - `+`/`-` increment and decrement, because `<C-a>` is my tmux prefix.
  - Arrow keys resize windows. `<C-p>` pastes on a new line. `<C-s>` saves.
  - `<Esc>` clears search highlighting. `<Esc><Esc>` leaves terminal mode.
  - `<leader>w{v,s,o,q,x}` act on windows. `<leader><tab>{n,l,h,<tab>,d,o}` act on tabs (`d` closes one, `o` closes all others). `ZR` runs `:restart`.
  - `<leader>qq` quits all (`:qa`), as in LazyVim.
  - Diagnostic jumps: `]d [d ]e [e ]w [w`.
  - `<S-h>`, `<S-l>` and `<leader>,` stay unmapped.
- **1.9 Delete buffers** (as in LazyVim):
  - `<leader>bd` deletes the current buffer. The window stays open and shows another buffer.
  - `<leader>bo` deletes every buffer except the current one.
  - Either way, an unsaved buffer asks before closing.
  - ``<leader>` `` switches to the last buffer (`:e #`).
- **Try it**: starts with no errors. `:verbose set clipboard?`. Yank, restart, then `u` still undoes.

## 2. Look & feel

- **2.1 Colorscheme**: catppuccin macchiato with a transparent background, including floats.
- **2.2 Icons**: mini.icons, also standing in for nvim-web-devicons so nothing else needs it.
- **2.3 Tabline**: port my existing `utils/tabline.lua` (angled tabs, catppuccin colours). Show it only when there are 2+ tabs.
- **2.4 Statusline**: lualine with no separators.
  - Middle: filetype icon + a short pretty path.
  - Right: diagnostics, git diff counts, a macro-recording indicator, progress, location.
  - The git diff counts come from gitsigns, so they're added in step 6.1, not here.
  - The pretty path and root detection live in `utils/` (no LazyVim helpers).
- **2.5 Key hints**: which-key with a long delay (2s), so it shows only when I've forgotten. Don't pop it up in visual mode.
- **Try it**: open 2 tabs, then the tabline appears. Record a macro and the statusline shows it.

## 3. Navigating

- **3.1 Kitty navigation**: vim-kitty-navigator. `<C-h/j/k/l>` in normal, visual and insert mode cross Neovim and kitty splits. Its build step copies the kitty kittens into my kitty config.
  - In insert mode, blink's `<C-j>`/`<C-k>` (5.5) act only while the completion menu is open; otherwise they fall back to kitty navigation.
- **3.2 Snacks**: enable only what I use: picker, terminal, lazygit, notifier, words, image, toggles. Animations and smooth scrolling are off.
- **3.3 Picker** (snacks):
  - Files and grep include hidden files.
  - The files and buffers pickers have no preview; buffers open in the ivy layout.
  - `<S-j>`/`<S-k>` scroll the preview.
  - Keys:

    | Key | Action |
    |---|---|
    | `<leader><space>` | Files in cwd |
    | `<leader>ff` | Files in the project root |
    | `<leader>/`, `<leader>sg` | Grep |
    | `<leader>sw` | Word under cursor |
    | `<leader>fb` | Buffers |
    | `<leader>fr` | Recent files |
    | `<leader>sh` | Help |
    | `<leader>sk` | Keymaps |
    | `<leader>sd` | Diagnostics |
    | `<leader>sR` | Resume |
    | `<leader>n` | Notification history |
- **3.4 Dashboard**: none (dropped). Starting with no file shows Neovim's plain start screen; `<leader>qs` restores the session.
  - Sessions are native, with no plugin (persistence.nvim is dropped because `:mksession` covers it).
    - On exit, save a session for the current folder to `stdpath("state")/sessions/`. Skip saving when no real file is open, so an empty exit doesn't overwrite a good session.
    - `<leader>qs` loads that folder's session. That's the only way to restore.
    - The save/load code lives in `utils/session.lua`.
- **3.5 File explorer**: oil (the `FelipeSharkao/oil.nvim` fork, branch `fix/632`. Upstream PR #769 for issue #632 was still open on 2026-11-28; switch back to `stevearc/oil.nvim` once it merges).
  - Turn off netrw here, now that oil replaces it.
  - `<leader>o` opens a float with preview. Hidden files are shown.
  - Columns: permissions, size, mtime.
  - Keys inside oil: `h` goes to the parent, `q` closes, `J`/`K` scroll the preview, `gy`/`gY` copy the absolute/relative path.
  - Renames update imports through the LSP.
- **3.6 Jumps**: harpoon2 (`<leader>H` add, `<leader>h` menu, `<leader>1-9` jump).
- **3.7 Terminal**: `<C-_>` toggles a snacks terminal. Use it for quick commands only, since `:restart` kills it.
- **Try it**:
  - `<C-l>` from Neovim lands in the kitty split to the right.
  - `<leader>o`, then rename a file and `:w`.
  - Open a few files, quit, reopen in the same folder, press `<leader>qs`.

## 4. Syntax

- **4.1 Treesitter**: nvim-treesitter, latest `main` branch (the rewrite, not the old `master` API).
  - Parsers: lua, vim, vimdoc, query, markdown, markdown_inline, bash, json, yaml, toml, html, css, scss, javascript, typescript, tsx, go, gomod, python, java, c, cpp, swift, diff, regex.
  - Start highlighting and indent per filetype.
  - `:TSUpdate` runs from the `PackChanged` hook.
- **4.2 Text objects**: mini.ai for `af`/`if`, `ac`/`ic`, quotes, brackets and tags. Treesitter-textobjects only if mini.ai falls short.
- **4.3 Auto-tag**: nvim-ts-autotag for html/js/ts/jsx/tsx only.
- **4.4 Comments**: the built-in `gc`/`gcc`. ts-comments from the original is dropped, because the built-in already handles most cases.
- **Try it**: `:InspectTree`. `vif` inside a Go function.

## 5. Code smarts

- **5.1 Tools**: mason with mason-tool-installer. It installs on start and never auto-updates. Tools:
  - Language servers: lua_ls, gopls, pyright, ruff, jdtls, clangd, cssls, jsonls, marksman.
  - Formatters and linters: stylua, shfmt, goimports, gofumpt, golangci-lint.
  - Debuggers and test tools: delve, debugpy, java-debug-adapter, java-test.
- **5.2 Language servers**:
  - Enable them with `vim.lsp.enable`.
  - Shared capabilities come from blink.
  - nvim-lspconfig is used only for its server defaults.
  - `sourcekit` runs via `xcrun sourcekit-lsp` (not from Mason).
  - Inlay hints are off.
- **5.3 Per-server settings** (`after/lsp/<name>.lua`):
  - gopls: build tags `wireinject,!wireinject,integration`, and ST1000 off.
  - clangd: c, cpp, objc, objcpp, cuda.
  - cssls: ignore unknown at-rules.
  - lua_ls: knows the Neovim runtime (via lazydev).
- **5.4 Diagnostics look**: virtual text with the source, sorted by severity, icon signs, rounded float.
- **5.5 Completion**: blink.cmp, latest release (`vim.version.range("*")` or the current major) for the prebuilt binary.
  - `<C-j>`/`<C-k>` select next/previous; the selection auto-inserts.
  - Docs appear after 200ms.
  - In the command line, no automatic menu and no ghost text.
  - `<leader>uk` toggles completion on and off.
  - Snippets come from friendly-snippets.
- **5.6 Pairs & surround**: mini.pairs (insert mode only). mini.surround on `gsa`/`gsd`/`gsr`.
- **5.7 Formatting**: conform.
  - Format on save, with a per-buffer `:ToggleFormatter` and `<leader>uf`.
  - Go uses goimports + gofumpt. Lua uses stylua. Shell uses shfmt. Markdown is never formatted.
  - Fall back to the LSP otherwise.
  - Java organizes imports on save.
- **5.8 Linting**: nvim-lint with golangci-lint for Go.
- **5.9 LSP keymaps** (on attach):
  - `gd` definition, `gr` references, `gI` implementation, `gy` type definition, `gD` declaration.
  - Remove Neovim's built-in `gr*` maps (`grr`, `gra`, `grn`, `gri`, `grt`, `grx`), so `gr` fires at once instead of waiting out `timeoutlen`.
  - `K` hover, `gK` signature help. Insert `<C-k>` stays with kitty navigation.
  - `<leader>ca` code action, `<leader>cr` rename, `<leader>cR` rename file, `<leader>cf` format.
  - `]]`/`[[` jump between references (snacks words).
  - `<leader><tab>g` opens the definition in a new tab.
  - `<leader>cm` opens Mason.
- **Try it**: open a `.go` file; `:checkhealth vim.lsp`; complete a stdlib call; save and watch it format.

## 6. Git

- **6.1 Signs and blame**: gitsigns. `<leader>gb` blames the line. Also add the git diff counts to the statusline (from 2.4).
  - Hunk keys, the same as LazyVim's:
    - `]h`/`[h` go to the next/previous hunk (in diff mode they act like `]c`/`[c`). `]H`/`[H` go to the last/first hunk.
    - `<leader>ghs`/`ghr` stage/reset a hunk (also on a visual selection). `<leader>ghS`/`ghR` stage/reset the whole buffer. `<leader>ghu` undoes the last stage.
    - `<leader>ghp` previews the hunk inline. `<leader>ghb` blames the line in full. `<leader>ghB` blames the whole buffer.
    - `<leader>ghd` diffs against the index. `<leader>ghD` diffs against the last commit.
- **6.2 Lazygit**: `<leader>gg` opens lazygit in a large float (90%), with its theme synced by snacks.
- **6.3 Pickers**: `<leader>gs` status, `<leader>gd` diff hunks, `<leader>gl` log, `<leader>gf` file history.
- **6.4 Links**: `<leader>gB` opens the line on GitHub.
- **Try it**: edit a line, check the sign column and statusline counts, then `<leader>gg`.

## 7. Markdown & notes

- **7.1 Rendering**: render-markdown with block-width headings and code blocks. Images show in a float (snacks image) on demand.
- **7.2 Writing**: bullets.vim (delete an empty last bullet), toggle-checkbox on `<leader>mt`, and img-clip on `<leader>ip` (relative path, no prompt).
- **7.3 Preview**: markdown-preview on `<leader>cp`. Its install runs from the `PackChanged` hook.
- **7.4 My helpers** (port from the current `keymaps.lua`):
  - `<leader>mb`/`mi`/`ms` toggle bold, italic and strikethrough.
  - `<leader>mnt` creates a tag note from the `[[wikilink]]` under the cursor.
  - `<leader>mv` runs `vault-sync` asynchronously.
- No spell-check or auto-wrap in markdown.
- **Try it**: open a note, toggle a checkbox, paste an image.

## 8. Debug & test

- **8.1 DAP**: nvim-dap, dap-ui (one bottom panel: scopes 80% / repl 20%, no controls), and virtual text.
  - `<F1>` steps over and `<F2>` continues.
  - `<leader>d*` covers breakpoint, condition, step in/out, run to cursor, REPL, terminate, eval and UI.
  - VS Code `launch.json` files load (comments allowed).
- **8.2 Languages**: Go through delve, Python through debugpy. Remote-attach configs (delve on :40000, Docker Python on :5678 with path mappings) are project-specific, so they live in that project's `.nvim.lua`, not in this config.
- **8.3 Tests**: neotest with the Go and Python adapters under `<leader>t*`: file, nearest, all, last, summary, output, stop, watch, debug nearest (`<leader>td`).
- **Try it**: set a breakpoint in a Go test, then `<leader>td`.

## 9. Language extras

- **9.1 Java**: nvim-jdtls started from `after/ftplugin/java.lua`, with organize imports, extract variable/constant, and the java debug/test bundles.
- **9.2 Python**: no venv-selector (dropped). I activate the virtualenv before opening Neovim (my kitty and worktree workflow does this), and pyright, ruff and debugpy pick it up from the environment.
- **9.3 LeetCode**: leetcode.nvim in Java, using catppuccin colours for pass/fail. `<leader>l'` runs, `<leader>l<CR>` submits, `<leader>lc` opens the console, `<leader>lh` shows hints.
- **Try it**: open a Maven project; `:Leet`.

## 10. Agentic coding

- **10.1 Copy context for agents**:
  - `<leader>yp`/`<leader>yP` copy the absolute/relative path.
  - `<leader>yl` copies the relative path with `#L<line>`.
  - `<leader>yc` (visual) copies the selection as a Markdown code block tagged with the file name and line.
- **10.2 Reviewing agent changes**: auto-reload from 1.4, lazygit for the whole diff, gitsigns for hunks. Add a side-by-side diff tool (e.g. codediff) only if lazygit isn't enough.
- **10.3 Undo safety net**: undotree on `<leader>z`.
- **Try it**: copy a path with a line number and paste it into the agent.
