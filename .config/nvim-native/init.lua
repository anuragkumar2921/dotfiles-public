-- Byte-compile and cache Lua modules for faster startup.
vim.loader.enable()

-- Options first: leader and core settings must exist before anything maps keys.
require("anurag.config.options")
require("anurag.config.keymaps")
require("anurag.config.autocmds")
require("anurag.config.commands")

-- Plugins last, so their keymaps can override the core ones.
require("anurag.plugins")
