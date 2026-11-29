-- ── DAP ──
-- nvim-dap with dap-ui and inline values. Adapters come from Mason (delve, debugpy,
-- installed by mason-tool-installer in lsp.lua; Mason puts its bin on PATH).
-- `.vscode/launch.json` is read by nvim-dap itself, comments allowed.
-- Remote-attach configs (delve :40000, Docker Python :5678) belong in that
-- project's .nvim.lua, not here.
-- Set up on the first debug or test key, as LazyVim loaded them: this all costs
-- ~11 ms, too much to pay on every start.

-- Runs `fn` the first time only.
local function once(fn)
	local done = false
	return function()
		if not done then
			done = true
			fn()
		end
	end
end

local setup_dap = once(function()
	local dap = require("dap")
	local dapui = require("dapui")

	-- Signs as in LazyVim; the stopped line is highlighted like a selection.
	vim.api.nvim_set_hl(0, "DapStoppedLine", { default = true, link = "Visual" })
	local signs = {
		Stopped = { "\u{f0055} ", "DiagnosticWarn", "DapStoppedLine" },
		Breakpoint = { "\u{f192} " },
		BreakpointCondition = { "\u{f059} " },
		BreakpointRejected = { "\u{f06a} ", "DiagnosticError" },
		LogPoint = { ".>" },
	}
	for name, sign in pairs(signs) do
		vim.fn.sign_define("Dap" .. name, {
			text = sign[1],
			texthl = sign[2] or "DiagnosticInfo",
			linehl = sign[3],
			numhl = sign[3],
		})
	end

	-- One bottom panel: variables (scopes) 80%, REPL 20%; no control buttons.
	dapui.setup({
		expand_lines = true,
		controls = { enabled = false },
		floating = { border = "rounded" },
		render = {
			max_type_length = 60,
			max_value_lines = 200,
		},
		layouts = {
			{
				elements = {
					{ id = "scopes", size = 0.8 },
					{ id = "repl", size = 0.2 },
				},
				size = 10,
				position = "bottom",
			},
		},
	})
	-- The panel opens with a session and closes when it ends.
	dap.listeners.after.event_initialized["anurag_dapui"] = function()
		dapui.open({})
	end
	dap.listeners.before.event_terminated["anurag_dapui"] = function()
		dapui.close({})
	end
	dap.listeners.before.event_exited["anurag_dapui"] = function()
		dapui.close({})
	end

	require("nvim-dap-virtual-text").setup({}) -- variable values inline while stopped

	-- ── Languages ──
	require("dap-go").setup() -- delve (dlv); also the debug strategy for Go tests
	require("dap-python").setup("debugpy-adapter") -- Mason's debugpy, not the project's python
end)

-- Key helpers: set up first, then act.
local function dap()
	setup_dap()
	return require("dap")
end
local function dapui()
	setup_dap()
	return require("dapui")
end

-- ── DAP keys ──
-- stylua: ignore start
local keys = {
	{ "<F1>", function() dap().step_over() end, "Step over" },
	{ "<F2>", function() dap().continue() end, "Continue" },
	{ "<leader>db", function() dap().toggle_breakpoint() end, "Toggle breakpoint" },
	{ "<leader>dB", function() dap().set_breakpoint(vim.fn.input("Breakpoint condition: ")) end, "Breakpoint condition" },
	{ "<leader>di", function() dap().step_into() end, "Step into" },
	{ "<leader>do", function() dap().step_out() end, "Step out" },
	{ "<leader>dC", function() dap().run_to_cursor() end, "Run to cursor" },
	{ "<leader>dr", function() dap().repl.toggle() end, "Toggle REPL" },
	{ "<leader>dt", function() dap().terminate() end, "Terminate" },
	{ "<leader>de", function() dapui().eval() end, "Eval", { "n", "x" } },
	{ "<leader>du", function() dapui().toggle({}) end, "Dap UI" },
}
-- stylua: ignore end
for _, k in ipairs(keys) do
	vim.keymap.set(k[4] or "n", k[1], k[2], { desc = k[3] })
end

-- ── neotest ──
-- Go and Python tests; results as signs and inline text, output on each run.
local setup_neotest = once(function()
	setup_dap() -- <leader>td debugs through nvim-dap
	local neotest_ns = vim.api.nvim_create_namespace("neotest")
	vim.diagnostic.config({
		virtual_text = {
			-- Failure messages on one line: newlines and tabs become spaces.
			format = function(diagnostic)
				return diagnostic.message:gsub("\n", " "):gsub("\t", " "):gsub("%s+", " "):gsub("^%s+", "")
			end,
		},
	}, neotest_ns)

	require("neotest").setup({
		adapters = {
			require("neotest-golang")({ dap_go_enabled = true }), -- debug through nvim-dap-go
			require("neotest-python"),
		},
		status = { virtual_text = true },
		output = { open_on_run = true },
		quickfix = {
			open = function()
				require("trouble").open({ mode = "quickfix", focus = false })
			end,
		},
		-- Refresh trouble after a run, and close it when nothing failed (as in LazyVim).
		consumers = {
			trouble = function(client)
				client.listeners.results = function(adapter_id, results, partial)
					if partial then
						return
					end
					local tree = assert(client:get_position(nil, { adapter = adapter_id }))
					local failed = 0
					for pos_id, result in pairs(results) do
						if result.status == "failed" and tree:get_key(pos_id) then
							failed = failed + 1
						end
					end
					vim.schedule(function()
						local trouble = require("trouble")
						if trouble.is_open() then
							trouble.refresh()
							if failed == 0 then
								trouble.close()
							end
						end
					end)
					return {}
				end
			end,
		},
	})
end)

-- ── Test keys ──
local function neotest()
	setup_neotest()
	return require("neotest")
end
-- stylua: ignore start
local test_keys = {
	{ "<leader>tt", function() neotest().run.run(vim.fn.expand("%")) end, "Run file" },
	{ "<leader>tr", function() neotest().run.run() end, "Run nearest" },
	{ "<leader>tT", function() neotest().run.run(vim.uv.cwd()) end, "Run all test files" },
	{ "<leader>tl", function() neotest().run.run_last() end, "Run last" },
	{ "<leader>ts", function() neotest().summary.toggle() end, "Toggle summary" },
	{ "<leader>to", function() neotest().output.open({ enter = true, auto_close = true }) end, "Show output" },
	{ "<leader>tO", function() neotest().output_panel.toggle() end, "Toggle output panel" },
	{ "<leader>tS", function() neotest().run.stop() end, "Stop" },
	{ "<leader>tw", function() neotest().watch.toggle(vim.fn.expand("%")) end, "Toggle watch" },
	{ "<leader>td", function() neotest().run.run({ strategy = "dap" }) end, "Debug nearest" },
}
-- stylua: ignore end
for _, k in ipairs(test_keys) do
	vim.keymap.set("n", k[1], k[2], { desc = k[3] })
end
