-- ── catppuccin ──
require("catppuccin").setup({
	flavour = "macchiato",
	transparent_background = true,
	float = { transparent = true },
	-- Squiggly underlines for diagnostics, as LazyVim set them.
	lsp_styles = {
		underlines = {
			errors = { "undercurl" },
			hints = { "undercurl" },
			warnings = { "undercurl" },
			information = { "undercurl" },
		},
	},
	-- auto_integrations (on by default) picks up plugins installed with vim.pack.
	custom_highlights = function(colors)
		return {
			NormalSB = { bg = colors.none }, -- catppuccin keeps a solid bg here even when transparent
		}
	end,
})

vim.cmd.colorscheme("catppuccin-macchiato")

-- ── mini.icons ──
require("mini.icons").setup({
	-- Extra icons LazyVim added on top of the defaults. Glyphs are written as
	-- escapes: the raw Nerd Font characters are invisible and easy to lose.
	file = {
		[".keep"] = { glyph = "\u{f02a2}", hl = "MiniIconsGrey" },
		["devcontainer.json"] = { glyph = "\u{f4b7}", hl = "MiniIconsAzure" },
	},
	filetype = {
		dotenv = { glyph = "\u{eb52}", hl = "MiniIconsYellow" },
	},
})
-- Stand in for nvim-web-devicons, so plugins that only know that one still get icons.
MiniIcons.mock_nvim_web_devicons()

-- ── tabline ──
-- Angled tabs in catppuccin colours (utils/tabline.lua). Set up after the
-- colorscheme so it can read the palette. Shown only with 2+ tabs, which is
-- Neovim's default ('showtabline' = 1).
require("anurag.utils.tabline").setup()
vim.o.tabline = "%!v:lua.require('anurag.utils.tabline').render()"

-- ── lualine ──
local icons = require("anurag.utils.icons")

require("lualine").setup({
	options = {
		theme = "auto", -- picks up catppuccin's macchiato theme
		globalstatus = true,
		-- No separator glyphs, just spaces (as in the original).
		component_separators = " ",
		section_separators = " ",
	},
	sections = {
		lualine_a = { "mode" },
		lualine_b = { "branch" },
		lualine_c = {
			{ "filetype", icon_only = true, separator = "", padding = { left = 1, right = 0 } },
			{ require("anurag.utils.lualine").pretty_path() },
		},
		lualine_x = {
			{
				"diagnostics",
				symbols = {
					error = icons.diagnostics.Error,
					warn = icons.diagnostics.Warn,
					info = icons.diagnostics.Info,
					hint = icons.diagnostics.Hint,
				},
			},
			{
				"diff",
				symbols = { added = "+", modified = "~", removed = "-" }, -- as in the original
				-- Counts from gitsigns, which already tracks them (no extra git calls).
				source = function()
					local s = vim.b.gitsigns_status_dict
					if s then
						return { added = s.added, modified = s.changed, removed = s.removed }
					end
				end,
			},
			{
				function()
					return "recording @" .. vim.fn.reg_recording()
				end,
				cond = function()
					return vim.fn.reg_recording() ~= ""
				end,
				color = "Constant",
			},
		},
		lualine_y = {
			{ "progress", separator = " ", padding = { left = 1, right = 0 } },
		},
		lualine_z = {
			{ "location", padding = { left = 1, right = 1 } },
		},
	},
})

-- lualine doesn't redraw on macro start/stop by itself. Schedule it: during
-- RecordingLeave the register is still set.
vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
	group = vim.api.nvim_create_augroup("anurag_lualine_recording", { clear = true }),
	callback = function()
		vim.schedule(function()
			require("lualine").refresh({ place = { "statusline" } })
		end)
	end,
})

-- No statusline on the start screen (`nn` with no file). It comes back as soon as
-- I open a file, a picker or oil, or start typing.
local intro = vim.api.nvim_create_augroup("anurag_intro_statusline", { clear = true })
vim.api.nvim_create_autocmd("VimEnter", {
	group = intro,
	once = true,
	callback = function()
		local buf = vim.api.nvim_get_current_buf()
		local empty = vim.fn.argc() == 0
			and vim.api.nvim_buf_get_name(buf) == ""
			and vim.api.nvim_buf_line_count(buf) == 1
			and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
		if not empty then
			return
		end
		local laststatus = vim.o.laststatus
		vim.o.laststatus = 0
		-- Registered after VimEnter, so the start buffer's own BufEnter doesn't count.
		vim.api.nvim_create_autocmd({ "BufEnter", "WinNew", "InsertEnter", "TextChanged" }, {
			group = intro,
			once = true,
			callback = function()
				vim.o.laststatus = laststatus
			end,
		})
	end,
})

-- ── which-key ──
require("which-key").setup({
	preset = "helix", -- LazyVim's layout
	delay = 2000, -- show only when I've paused long enough to have forgotten
	-- Start hidden in visual modes; the popup appears only after another key.
	defer = function(ctx)
		return ctx.mode == "v" or ctx.mode == "V" or ctx.mode == "<C-V>"
	end,
	-- Group names, as in LazyVim (minus groups for plugins this config doesn't have).
	spec = {
		{
			mode = { "n", "x" },
			{ "<leader><tab>", group = "tabs" },
			{ "<leader>c", group = "code" },
			{ "<leader>cx", group = "extract" },
			{ "<leader>d", group = "debug" },
			{ "<leader>f", group = "file/find" },
			{ "<leader>g", group = "git" },
			{ "<leader>gh", group = "hunks" },
			{ "<leader>l", group = "leetcode" },
			{ "<leader>q", group = "quit/session" },
			{ "<leader>s", group = "search" },
			{ "<leader>t", group = "test" },
			{ "<leader>u", group = "ui" },
			{ "<leader>x", group = "diagnostics/quickfix" },
			{ "<leader>y", group = "copy" },
			{ "[", group = "prev" },
			{ "]", group = "next" },
			{ "g", group = "goto" },
			{ "gs", group = "surround" },
			{ "z", group = "fold" },
			{
				"<leader>b",
				group = "buffer",
				expand = function()
					return require("which-key.extras").expand.buf()
				end,
			},
			{
				"<leader>w",
				group = "windows",
				proxy = "<c-w>",
				expand = function()
					return require("which-key.extras").expand.win()
				end,
			},
			{ "gx", desc = "Open with system app" },
		},
	},
})

-- ── tiny-cmdline ──
-- `:` opens in a centred float, 20% from the top (needs cmdheight = 0, set in options.lua).
-- Search (`/`, `?`) stays at the bottom, the plugin's default.
require("tiny-cmdline").setup({
	position = { y = "20%" },
	width = {
		value = "50%",
	},
	-- " Cmdline " on the border for every command, as noice had it. A list option
	-- replaces the plugin's default list (Lua, Shell, Help…) rather than merging.
	title = {
		enabled = true,
		formats = {
			{ title = " Cmdline " },
		},
	},
	on_reposition = require("tiny-cmdline").adapters.blink, -- blink's menu follows the centred box
})

-- Prompt icons as noice had them. ui2 has no option for this, so its cmdline_show
-- is wrapped, the same way tiny-cmdline wraps it.
--  `/` `?`: the prompt becomes a search icon + down/up arrow, in yellow.
--  `:`: the prompt becomes " ❯ " in blue. ui2 colours a command as Vimscript only
--       when the line starts with ":", so that colouring is redone here, shifted
--       past the icon (same treesitter query ui2 uses).
local ui2 = require("vim._core.ui2")
local ui2_cmdline = require("vim._core.ui2.cmdline")
local cmdline_show = ui2_cmdline.cmdline_show
local icon_ns = vim.api.nvim_create_namespace("anurag_cmdline_icon")
local prompt_icons = {
	["/"] = { "\u{f002} \u{f103}  ", "DiagnosticSignWarn" }, -- two spaces before the text
	["?"] = { "\u{f002} \u{f102}  ", "DiagnosticSignWarn" },
	[":"] = { " \u{f054} ", "DiagnosticSignInfo" },
}

-- Vimscript highlights for the typed command, `shift` bytes into the cmdline row.
local function highlight_vim(buf, row, text, shift)
	local line = ":" .. text -- parsed as ui2 parses it
	local ok, parser = pcall(vim.treesitter.get_string_parser, line, "vim")
	if not ok then
		return
	end
	parser:parse(true)
	parser:for_each_tree(function(tstree, tree)
		local query = tstree and vim.treesitter.query.get(tree:lang(), "highlights")
		if not query then
			return
		end
		for id, node in query:iter_captures(tstree:root(), line) do
			local name = query.captures[id]
			local _, scol, _, ecol = node:range()
			if name:sub(1, 1) ~= "_" and ecol > 1 then
				vim.api.nvim_buf_set_extmark(buf, icon_ns, row, math.max(scol, 1) + shift, {
					end_col = ecol + shift,
					hl_group = ("@%s.%s"):format(name, query.lang),
					strict = false,
				})
			end
		end
	end)
end

ui2_cmdline.cmdline_show = function(content, pos, firstc, prompt, indent, level, hl_id)
	local icon = prompt == "" and prompt_icons[firstc]
	local is_cmd = firstc == ":"
	if icon then
		firstc, hl_id = icon[1], vim.api.nvim_get_hl_id_by_name(icon[2])
	end
	local r = cmdline_show(content, pos, firstc, prompt, indent, level, hl_id)
	local buf = ui2.bufs.cmd
	if buf and vim.api.nvim_buf_is_valid(buf) then
		vim.api.nvim_buf_clear_namespace(buf, icon_ns, 0, -1)
		if icon and is_cmd then
			local text = ""
			for _, chunk in ipairs(content) do
				text = text .. chunk[2]
			end
			-- pcall: if a Neovim update changes ui2's internals, lose the colours, not the cmdline.
			pcall(highlight_vim, buf, ui2_cmdline.srow, vim.fn.strtrans(text), #icon[1] - 1)
		end
	end
	return r
end

-- While searching at the bottom, the search line takes the statusline's row instead
-- of pushing the statusline up: ui2 adds a 1-row cmdline (Neovim 0.12), so hiding
-- the statusline for that time keeps every window the same height.
local search_laststatus
vim.api.nvim_create_autocmd("CmdlineEnter", {
	group = vim.api.nvim_create_augroup("anurag_search_statusline", { clear = true }),
	pattern = { "/", "\\?" },
	callback = function()
		if vim.fn.has("nvim-0.13") == 1 then
			return -- 0.13 no longer adds the row (neovim#42960); hiding the statusline would shift text
		end
		search_laststatus = vim.o.laststatus
		vim.o.laststatus = 0
	end,
})
vim.api.nvim_create_autocmd("CmdlineLeave", {
	group = "anurag_search_statusline",
	pattern = { "/", "\\?" },
	callback = function()
		if search_laststatus then
			vim.o.laststatus, search_laststatus = search_laststatus, nil
		end
	end,
})
