local opt = vim.opt

-- Basic options
opt.number = true
opt.relativenumber = true
opt.tabstop = 2
opt.shiftwidth = 2
opt.expandtab = true
opt.autoindent = true
opt.wrap = false
opt.ignorecase = true
opt.smartcase = true
opt.cursorline = true
opt.termguicolors = true
opt.background = "dark"
opt.signcolumn = "yes"
opt.backspace = "indent,eol,start"
opt.clipboard:append("unnamedplus")
opt.splitright = true
opt.splitbelow = true
opt.swapfile = false
opt.backup = false
opt.undofile = true

-- Custom options from your current config
opt.guicursor = "" -- Block cursor
opt.laststatus = 0 -- Hide statusbar entirely
opt.fillchars:append({ eob = " " }) -- Hide ~ on lines past end of buffer
