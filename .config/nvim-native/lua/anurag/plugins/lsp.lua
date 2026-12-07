-- ── mason ──
-- Installs language servers and tools into stdpath("data")/mason and puts
-- its bin/ on PATH. The UI border comes from 'winborder'.
require("mason").setup()

-- ── mason-tool-installer ──
-- Installs anything missing in the background after startup (VimEnter).
-- Never updates on its own (auto_update is off by default); `:MasonToolsUpdate` does.
-- Mason package names, not lspconfig ones.
require("mason-tool-installer").setup({
	ensure_installed = {
		-- Language servers
		"lua-language-server", -- lua_ls
		"gopls",
		"pyright",
		"ruff",
		"jdtls",
		"clangd",
		"css-lsp", -- cssls
		"json-lsp", -- jsonls
		"marksman",
		"rust-analyzer",
		"bash-language-server",
		"tailwindcss-language-server",
		-- Formatters and linters
		"stylua",
		"shfmt",
		"goimports",
		"gofumpt",
		"golangci-lint",
		-- Debuggers and test tools
		"delve",
		"debugpy",
		"java-debug-adapter",
		"java-test",
	},
})

-- ── Language servers ──
-- Each server's defaults (cmd, filetypes, root markers) come from nvim-lspconfig's
-- lsp/<name>.lua; my overrides live in after/lsp/<name>.lua, which wins.
-- Not here: jdtls, started by nvim-jdtls from after/ftplugin/java.lua (step 9.1).
-- Capabilities: blink adds its completion capabilities to every server (step 5.5).
-- Inlay hints stay off: Neovim never turns them on by itself.
vim.lsp.enable({
	"lua_ls",
	"gopls",
	"pyright",
	"ruff",
	"clangd",
	"cssls",
	"jsonls",
	"marksman",
	"sourcekit", -- from Xcode, not Mason; see after/lsp/sourcekit.lua
	"jdtls",
	"rust_analyzer",
	"vtsls",
	"tailwindcss",
	"bashls",
})

-- ── LSP progress ──
-- Neovim doesn't show server progress by itself (noice did in the old config).
-- A small float in the bottom-right corner, one right-aligned line per task, as noice had:
--   1148/1246 (92%) ⠇ Loading workspace lua_ls     (✔ when done, gone 2s later)
-- Its own window rather than ui2's message float: that one keeps the width of the
-- widest message still shown and left-aligns text, so shorter lines drifted left.
-- Fed by the LspProgress event (`:h LspProgress`). jdtls included; its own status echo
-- is silenced in after/ftplugin/java.lua.
-- A task shows only once it has run for SHOW_AFTER ms: pyright sends a quick check on
-- every file open (oil's preview included), which would otherwise flash "✔ pyright".
local SHOW_AFTER = 100
local spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" } -- noice's "dots"
local tasks = {} -- in arrival order: { key, client_id, client, title, message, percentage, done, visible }
local frame = 1
local timer = assert(vim.uv.new_timer())
local ns = vim.api.nvim_create_namespace("anurag_lsp_progress")
local buf, win

local function render()
	local shown = vim.tbl_filter(function(t)
		return t.visible
	end, tasks)
	if #shown == 0 then
		if win and vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
		win = nil
		return
	end
	if not (buf and vim.api.nvim_buf_is_valid(buf)) then
		buf = vim.api.nvim_create_buf(false, true)
	end
	-- Empty lines; each task is right-aligned virtual text, so every line hugs the right edge.
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(("\n"):rep(#shown - 1), "\n"))
	vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
	local width = 1
	for i, task in ipairs(shown) do
		local chunks = {}
		if task.message then
			table.insert(chunks, { task.message .. " " })
		end
		if task.percentage then
			table.insert(chunks, { ("(%d%%) "):format(task.percentage) })
		end
		table.insert(chunks, { (task.done and "✔" or spinner[frame]) .. " ", "Constant" })
		if task.title then
			table.insert(chunks, { task.title .. " ", "NonText" })
		end
		table.insert(chunks, { task.client, "Title" })
		local w = 0
		for _, chunk in ipairs(chunks) do
			w = w + vim.api.nvim_strwidth(chunk[1])
		end
		width = math.max(width, w)
		vim.api.nvim_buf_set_extmark(buf, ns, i - 1, 0, { virt_text = chunks, virt_text_pos = "right_align" })
	end
	-- Bottom-right with a 1-column right margin, just above the global statusline
	-- (the cmdline floats: cmdheight=0).
	-- Below ui2's message float (zindex ~200), which covers it while a message shows.
	local cfg = {
		relative = "editor",
		anchor = "SE",
		row = vim.o.lines - vim.o.cmdheight - 1,
		col = vim.o.columns - 1,
		width = math.min(width, vim.o.columns - 1),
		height = #shown,
		style = "minimal",
		border = "none",
		focusable = false,
		zindex = 150,
	}
	if win and vim.api.nvim_win_is_valid(win) then
		vim.api.nvim_win_set_config(win, cfg)
	else
		cfg.noautocmd = true
		win = vim.api.nvim_open_win(buf, false, cfg)
	end
end

local function remove(pred)
	for i = #tasks, 1, -1 do
		if pred(tasks[i]) then
			table.remove(tasks, i)
		end
	end
	render()
end

local function running()
	for _, task in ipairs(tasks) do
		if not task.done then
			return true
		end
	end
	return false
end

local function tick()
	if not running() then
		return timer:stop()
	end
	frame = frame % #spinner + 1
	render()
end

local group = vim.api.nvim_create_augroup("anurag_lsp_progress", { clear = true })
vim.api.nvim_create_autocmd("LspProgress", {
	group = group,
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		local value = ev.data.params.value
		if not client or type(value) ~= "table" then
			return
		end
		local key = client.id .. "." .. tostring(ev.data.params.token)
		local task
		for _, t in ipairs(tasks) do
			if t.key == key then
				task = t
			end
		end
		if not task then
			task = { key = key, client_id = client.id, client = client.name }
			table.insert(tasks, task)
			vim.defer_fn(function()
				if not task.done and vim.tbl_contains(tasks, task) then
					task.visible = true
					render()
				end
			end, SHOW_AFTER)
		end
		-- The title only comes with "begin"; later updates keep it.
		task.title = value.title or task.title
		task.message = value.message or task.message
		task.percentage = value.percentage or task.percentage
		if value.kind == "end" then
			task.done, task.message, task.percentage = true, nil, nil
			if not task.visible then -- finished before it was due to show: drop it quietly
				return remove(function(t)
					return t == task
				end)
			end
			vim.defer_fn(function()
				remove(function(t)
					return t == task
				end)
			end, 2000)
		elseif not timer:is_active() then
			timer:start(80, 80, vim.schedule_wrap(tick))
		end
		render()
	end,
})
-- A server that stops mid-task never sends "end": drop its lines.
vim.api.nvim_create_autocmd("LspDetach", {
	group = group,
	callback = function(ev)
		local id = ev.data.client_id
		vim.schedule(function()
			if not vim.lsp.get_client_by_id(id) then
				remove(function(t)
					return t.client_id == id
				end)
			end
		end)
	end,
})

-- ── Diagnostics look ──
-- The float's rounded border comes from 'winborder'.
local icons = require("anurag.utils.icons").diagnostics
local severity = vim.diagnostic.severity

vim.diagnostic.config({
	virtual_text = { -- off by default since Neovim 0.11
		spacing = 4,
		source = "if_many", -- name the source (e.g. "gopls") when a buffer has more than one
		prefix = "●",
	},
	severity_sort = true, -- errors first: in signs, virtual text and the float
	signs = {
		text = {
			[severity.ERROR] = icons.Error,
			[severity.WARN] = icons.Warn,
			[severity.HINT] = icons.Hint,
			[severity.INFO] = icons.Info,
		},
	},
})

-- ── Completion: blink.cmp ──
-- Its plugin/ file also adds its capabilities to every language server.
-- Menu and docs borders come from 'winborder'.
vim.g.completion = true -- flipped by <leader>uk

require("blink.cmp").setup({
	enabled = function()
		return vim.g.completion ~= false
	end,
	keymap = {
		preset = "enter", -- <CR> accepts, <Tab>/<S-Tab> move through snippet fields (as in LazyVim)
		["<C-y>"] = { "select_and_accept" }, -- as in LazyVim
		-- With the menu closed, <C-j>/<C-k> fall back to kitty navigation.
		["<C-j>"] = { "select_next", "fallback" },
		["<C-k>"] = { "select_prev", "fallback" },
	},
	completion = {
		-- Moving through the list inserts the item (blink's default auto_insert).
		documentation = { auto_show = true, auto_show_delay_ms = 200 },
	},
	cmdline = {
		-- The menu opens only on <Tab> (blink's default for the command line).
		keymap = {
			["<C-j>"] = { "select_next" },
			["<C-k>"] = { "select_prev" },
		},
		completion = { ghost_text = { enabled = false } },
	},
})

Snacks.toggle({
	name = "Completion",
	get = function()
		return vim.g.completion
	end,
	set = function(state)
		vim.g.completion = state
	end,
}):map("<leader>uk")

-- ── Formatting: conform ──
require("conform").setup({
	-- Filetypes without a formatter below use the language server's (e.g. ruff for Python).
	default_format_opts = { lsp_format = "fallback" },
	formatters_by_ft = {
		go = { "goimports", "gofumpt" }, -- imports first, then stricter gofmt
		lua = { "stylua" },
		sh = { "shfmt" },
		markdown = { lsp_format = "never" }, -- never formatted, not even by the server
	},
	format_on_save = function(buf)
		if vim.b[buf].disable_autoformat then -- :ToggleFormatter / <leader>uf
			return
		end
		return { timeout_ms = 3000 }
	end,
})

-- Global, not on LSP attach: conform also formats buffers with no server (shfmt, stylua).
vim.keymap.set({ "n", "x" }, "<leader>cf", function()
	require("conform").format()
end, { desc = "Format" })

Snacks.toggle({
	name = "Format on save (buffer)",
	get = function()
		return not vim.b.disable_autoformat
	end,
	set = function(state)
		vim.b.disable_autoformat = not state
	end,
}):map("<leader>uf")

-- ── Linting: nvim-lint ──
local lint = require("lint")
lint.linters_by_ft = {
	go = { "golangcilint" },
}
-- golangci-lint checks the saved files, so lint on open and on save (not while typing).
-- FileType rather than BufReadPost: on BufReadPost this would run before the
-- filetype is set (detection is registered after init.lua), so nothing would lint.
-- Oil's previews are skipped: they load the real file (so FileType fires), and oil
-- marks the preview window only after that, hence the check runs a moment later.
-- A previewed file that is then opened gets linted on BufWinEnter.
local go_tags_added = false
vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter", "BufWritePost" }, {
	group = vim.api.nvim_create_augroup("anurag_lint", { clear = true }),
	callback = function(ev)
		local buf, on_open = ev.buf, ev.event ~= "BufWritePost"
		if on_open and vim.b[buf].anurag_linted then
			return -- on open: once per buffer
		end
		vim.schedule(function()
			if
				buf ~= vim.api.nvim_get_current_buf() -- try_lint() lints the current buffer
				or vim.bo[buf].buftype ~= ""
				or vim.wo.previewwindow
				or (on_open and vim.b[buf].anurag_linted)
			then
				return
			end
			vim.b[buf].anurag_linted = true
			-- Same build tags as gopls (after/lsp/gopls.lua): a folder of integration
			-- tests is otherwise "no Go files" (exit code 7). Added on first use, since
			-- loading the linter runs `golangci-lint version` and `go env`.
			if vim.bo[buf].filetype == "go" and not go_tags_added then
				go_tags_added = true
				local args = lint.linters.golangcilint.args
				if type(args) == "table" then
					table.insert(args, 2, "--build-tags=integration")
				end
			end
			lint.try_lint()
		end)
	end,
})

-- ── LSP keymaps ──
-- Neovim's built-in gr* maps (grr, gra, grn, gri, grt, grx) make `gr` wait out
-- 'timeoutlen'; the ones I use are below under other keys.
for _, lhs in ipairs({ "grr", "gra", "grn", "gri", "grt", "grx" }) do
	pcall(vim.keymap.del, "n", lhs)
end
pcall(vim.keymap.del, "x", "gra")

vim.keymap.set("n", "<leader>cm", "<cmd>Mason<cr>", { desc = "Mason" })
-- Language servers (running and configured) with their settings, as in LazyVim.
vim.keymap.set("n", "<leader>cl", function()
	Snacks.picker.lsp_config()
end, { desc = "Lsp info" })

-- Set per buffer when a server attaches.
-- Insert <C-k> stays with kitty navigation (and blink's menu).
vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("anurag_lsp_keymaps", { clear = true }),
	callback = function(ev)
		local function map(mode, lhs, rhs, desc)
			vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, desc = desc })
		end
		-- Through the snacks picker, as in LazyVim: one result jumps, several open a list.
		map("n", "gd", function()
			Snacks.picker.lsp_definitions()
		end, "Goto definition")
		map("n", "gr", function()
			Snacks.picker.lsp_references()
		end, "References")
		map("n", "gI", function()
			Snacks.picker.lsp_implementations()
		end, "Goto implementation")
		map("n", "gy", function()
			Snacks.picker.lsp_type_definitions()
		end, "Goto type definition")
		map("n", "gD", function()
			Snacks.picker.lsp_declarations()
		end, "Goto declaration")
		-- Capped width: Neovim sizes these floats from the raw markdown, so a long
		-- hidden link URL (gopls adds one) would stretch them across the screen.
		-- Hover is 70×20, as noice had it in the old config (scroll inside for more).
		map("n", "K", function()
			vim.lsp.buf.hover({ max_width = 70, max_height = 20 })
		end, "Hover")
		map("n", "gK", function()
			vim.lsp.buf.signature_help({ max_width = 70 })
		end, "Signature help")
		map({ "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")
		map("n", "<leader>cr", vim.lsp.buf.rename, "Rename")
		map("n", "<leader>cR", function()
			Snacks.rename.rename_file()
		end, "Rename file")
		-- Jump between highlighted uses of the word under the cursor (snacks words).
		map("n", "]]", function()
			Snacks.words.jump(vim.v.count1)
		end, "Next reference")
		map("n", "[[", function()
			Snacks.words.jump(-vim.v.count1)
		end, "Prev reference")
		map("n", "<leader><tab>g", "<cmd>tab split | lua vim.lsp.buf.definition()<cr>", "Definition in new tab")
	end,
})
