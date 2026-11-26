return {
	-- Using fork with fix for https://github.com/stevearc/oil.nvim/issues/632
	-- Revert to "stevearc/oil.nvim" once PR #769 is merged
	"FelipeSharkao/oil.nvim",
	branch = "fix/632",
	opts = {
		columns = {
			"icon",
			{ "permissions", highlight = "Type" },
			{ "size", highlight = "String" },
			{ "mtime", highlight = "Keyword" },
		},
		keymaps = {
			["h"] = { "actions.parent", mode = "n" },
			["q"] = { "actions.close", mode = "n" },
			["J"] = { "actions.preview_scroll_down", mode = "n" },
			["K"] = { "actions.preview_scroll_up", mode = "n" },
			["<C-l>"] = false,
			["gy"] = { "actions.yank_entry", mode = "n", desc = "Copy absolute path" },
			["gY"] = { "actions.yank_entry", opts = { modify = ":." }, mode = "n", desc = "Copy relative path" },
		},
		view_options = {
			show_hidden = true,
		},
		float = {
			border = "rounded",
			win_options = {
				winblend = 0,
			},
			max_width = 200,
		},
		preview_win = {
			update_on_cursor_moved = true,
			preview_method = "load",
		},
		lsp_file_methods = {
			enabled = true,
			timeout_ms = 1000,
			autosave_changes = true,
		},
	},
	dependencies = { "nvim-tree/nvim-web-devicons" }, -- use if you prefer nvim-web-devicons
	lazy = false,
	keys = {
		{
			"<leader>o",
			function()
				require("oil").open_float(nil, { preview = {} })
			end,
			desc = "Toggle file explorer",
		},
	},
}
