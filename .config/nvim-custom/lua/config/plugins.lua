-- Plugins via Neovim's built-in vim.pack (no plugin manager).
-- :lua vim.pack.update() to update; versions are pinned in nvim-pack-lock.json.

-- Built-in runtime plugins this config never uses (lazy.nvim used to skip these).
vim.g.loaded_gzip = 1
vim.g.loaded_matchit = 1
vim.g.loaded_matchparen = 1
vim.g.loaded_tarPlugin = 1
vim.g.loaded_zipPlugin = 1
vim.g.loaded_tutor_mode_plugin = 1
vim.g.loaded_nvim_net_plugin = 1
vim.g.loaded_remote_plugins = 1
vim.g.loaded_man = 1
vim.g.loaded_spellfile_plugin = 1
vim.g.loaded_shada_plugin = 1
vim.g.termfeatures = { osc52 = false }

-- ── vim-kitty-navigator ──
-- <C-h/j/k/l> move between Neovim windows and, at the edge, into the kitty split
-- (kitty.conf's `kitten pass_keys.py` maps). Installed but not loaded at startup:
-- its plugin/ file runs `kitten @` synchronously, so it loads on the first press.
vim.pack.add({ { src = "https://github.com/knubie/vim-kitty-navigator" } }, { load = function() end })
vim.g.kitty_navigator_no_mappings = 1

local kitty_loaded = false
for key, dir in pairs({ h = "Left", j = "Down", k = "Up", l = "Right" }) do
	vim.keymap.set({ "n", "x", "i" }, "<C-" .. key .. ">", function()
		if not kitty_loaded then
			kitty_loaded = true
			vim.cmd.packadd("vim-kitty-navigator")
		end
		vim.cmd("KittyNavigate" .. dir)
	end, { desc = "Kitty navigate " .. dir:lower() })
end
