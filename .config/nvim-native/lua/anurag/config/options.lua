local opt = vim.opt

-- ── Leader ──
-- Set before any mapping is created, so <leader> maps land on Space.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- ── Basics ──
opt.clipboard = "unnamedplus" -- use the system clipboard
opt.expandtab = true -- indent with spaces…
opt.shiftwidth = 2 -- …two of them
opt.tabstop = 2
-- Keep 2 in markdown too: Neovim's markdown ftplugin otherwise switches to 4,
-- which also halves the indent guides on nested lists (as in LazyVim).
vim.g.markdown_recommended_style = 0
opt.guicursor = "" -- block cursor in every mode
opt.timeoutlen = 1500
opt.mousemodel = "extend" -- right-click extends the selection

-- ── Look of the buffer ──
opt.number = true -- absolute line numbers…
opt.relativenumber = false -- …not relative
opt.wrap = true -- soft-wrap long lines…
opt.linebreak = true -- …at word boundaries, as LazyVim does
opt.signcolumn = "yes" -- always shown, so text never shifts sideways
opt.cursorline = true -- only in the focused window, see autocmds.lua
opt.laststatus = 3 -- one global statusline
opt.showmode = false -- lualine already shows the mode (as in LazyVim)
opt.winborder = "rounded" -- every float gets a rounded border
opt.fillchars:append({ eob = " " }) -- no `~` on rows past the end of the file (as in LazyVim)

-- ── Search, files, undo ──
opt.ignorecase = true -- search ignores case…
opt.smartcase = true -- …unless the pattern has a capital
opt.undofile = true -- undo history survives closing the file
opt.undolevels = 10000 -- as in LazyVim (default 1000)
opt.swapfile = false
opt.autoread = true -- reload files changed on disk (checked in autocmds.lua)
opt.exrc = true -- run a project's .nvim.lua (asks to trust it first)

-- ── Splits and folds ──
opt.splitright = true -- :vsplit opens to the right…
opt.splitbelow = true -- …:split opens below
opt.foldmethod = "expr" -- folds come from treesitter…
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()" -- …no folds where a filetype has no parser
opt.foldlevel = 99 -- every fold starts open
opt.foldtext = "" -- a closed fold shows its first line, highlighted (as in LazyVim)

-- ── Messages: ui2 ──
-- Built-in (experimental in 0.12) replacement for the message area and the
-- "Press ENTER" prompt. targets = "msg": messages float bottom-right and fade
-- after 4s; anything taller than half the screen opens in a pager instead.
-- `g<` reopens recent messages in the pager.
-- The message float has no border (it would otherwise take 'winborder').
-- ui2 sets filetype "msg" on it, with the window current; registered before
-- enable() so it catches the first window too.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("anurag_ui2_msg", { clear = true }),
  pattern = "msg",
  callback = function()
    vim.api.nvim_win_set_config(0, { border = "none" })
  end,
})
require("vim._core.ui2").enable({ msg = { targets = "msg" } })
opt.cmdheight = 0 -- no empty bottom row; the command line floats (tiny-cmdline, ui.lua)

-- ── Providers off ──
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0

-- ── Built-in plugins off ──
-- Each runtime plugin skips itself when its guard variable is set.
-- Kept: matchparen. netrw is off because oil replaces it.
-- tohtml needs nothing: in 0.12 it's an opt package that only loads on `:packadd nvim.tohtml`.
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.loaded_gzip = 1
vim.g.loaded_matchit = 1
vim.g.loaded_tarPlugin = 1
vim.g.loaded_zipPlugin = 1
vim.g.loaded_tutor_mode_plugin = 1
vim.g.loaded_man = 1
vim.g.loaded_spellfile_plugin = 1
vim.g.loaded_remote_plugins = 1
vim.g.loaded_nvim_net_plugin = 1 -- http(s):// remote files
