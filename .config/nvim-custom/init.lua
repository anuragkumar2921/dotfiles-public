vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Transparent: let kitty's own background (and opacity) show through, so the
-- scrollback pager looks like the terminal it came from. An autocmd, because
-- changing 'background' later reloads the colorscheme and would undo it.
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("transparent_bg", { clear = true }),
	callback = function()
		for _, group in ipairs({ "Normal", "NormalNC", "EndOfBuffer", "SignColumn", "LineNr", "FoldColumn" }) do
			vim.api.nvim_set_hl(0, group, vim.tbl_extend("force", vim.api.nvim_get_hl(0, { name = group }), { bg = "NONE", ctermbg = "NONE" }))
		end
	end,
})
vim.cmd.colorscheme("catppuccin")

-- Plugins (vim.pack)
require("config.plugins")

-- Load configurations
require("config.options")
require("config.keymaps")
require("config.autocmds")
