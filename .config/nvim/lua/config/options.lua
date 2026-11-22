local opt = vim.opt

-- opt.cmdheight = 1
-- opt.showmode = true
-- opt.laststatus = 0

-- block cursor instead of line cursor(Default)
opt.guicursor = ""

-- disable animation
vim.g.snacks_animate = false

vim.g.loaded_node_provider = 0 -- Disable node.js provider
vim.g.loaded_python3_provider = 0 -- Disable if not using Python plugins
vim.g.loaded_perl_provider = 0 -- Disable Perl provider
vim.g.loaded_ruby_provider = 0 -- Disable Ruby provider

opt.number = true
opt.relativenumber = false

-- vim.o.winborder = "rounded"

opt.wrap = true
opt.mousemodel = "extend"

opt.timeoutlen = 1500

-- Custom angled tabline
require("utils.tabline").setup()
vim.o.showtabline = 1
vim.o.tabline = "%!v:lua.require('utils.tabline').render()"
