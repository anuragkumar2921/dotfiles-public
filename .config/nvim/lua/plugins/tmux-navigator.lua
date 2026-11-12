return {
	"christoomey/vim-tmux-navigator",
	init = function()
		vim.g.tmux_navigator_no_mappings = 1 -- disable ALL built-in mappings
	end,
	config = function()
		dofile(vim.fn.expand("~/github/vim-herdr-navigation/editor/nvim.lua"))
	end,
	keys = {
		{ "<c-h>", "<cmd>TmuxNavigateLeft<cr>" },
		{ "<c-j>", "<cmd>TmuxNavigateDown<cr>" },
		{ "<c-k>", "<cmd>TmuxNavigateUp<cr>" },
		{ "<c-l>", "<cmd>TmuxNavigateRight<cr>" },
		{ "<c-\\>", "<cmd>TmuxNavigatePrevious<cr>" },
		{ "<c-h>", "<c-\\><c-n><cmd>TmuxNavigateLeft<cr>", mode = "t" },
		{ "<c-j>", "<c-\\><c-n><cmd>TmuxNavigateDown<cr>", mode = "t" },
		{ "<c-k>", "<c-\\><c-n><cmd>TmuxNavigateUp<cr>", mode = "t" },
		{ "<c-l>", "<c-\\><c-n><cmd>TmuxNavigateRight<cr>", mode = "t" },
		{ "<c-\\>", "<c-\\><c-n><cmd>TmuxNavigatePrevious<cr>", mode = "t" },
	},
}
