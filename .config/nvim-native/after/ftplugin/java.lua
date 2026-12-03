local jdtls = require("jdtls")

-- Project root and name, matching nvim-lspconfig's jdtls defaults.
local root_markers = {
  "build.gradle",
  "build.gradle.kts",
  "build.xml",
  "pom.xml",
  "settings.gradle",
  "settings.gradle.kts",
}
local root_dir = vim.fs.root(vim.api.nvim_buf_get_name(0), root_markers) or vim.fn.getcwd()
local project_name = vim.fs.basename(root_dir) or "workspace"

local mason = vim.fn.stdpath("data") .. "/mason"
local lombok_jar = mason .. "/share/jdtls/lombok.jar"

-- Debug/test bundles from Mason; these enable nvim-dap and the jdtls test runner.
local bundles = {}
vim.list_extend(bundles, vim.fn.glob(mason .. "/share/java-debug-adapter/com.microsoft.java.debug.plugin-*.jar", false, true))
vim.list_extend(bundles, vim.fn.glob(mason .. "/share/java-test/*.jar", false, true))

-- jdtls command. Mason's wrapper is on PATH; add the Lombok agent if present.
local cmd = { vim.fn.exepath("jdtls") }
if vim.uv.fs_stat(lombok_jar) then
  table.insert(cmd, string.format("--jvm-arg=-javaagent:%s", lombok_jar))
end
vim.list_extend(cmd, {
  "-configuration",
  vim.fn.stdpath("cache") .. "/jdtls/" .. project_name .. "/config",
  "-data",
  vim.fn.stdpath("cache") .. "/jdtls/" .. project_name .. "/workspace",
})

local config = {
  cmd = cmd,
  root_dir = root_dir,
  capabilities = require("blink.cmp").get_lsp_capabilities(),
  init_options = {
    bundles = bundles,
  },
  -- nvim-jdtls echoes every language/status message ("Init...", "Importing Maven...")
  -- by default; progress shows in the LspProgress float instead (plugins/lsp.lua).
  -- Its ServiceReady setup still runs: it wraps this handler rather than replacing it.
  handlers = {
    ["language/status"] = function() end,
  },
}

-- Organize imports on save (5.7).
vim.api.nvim_create_autocmd("BufWritePre", {
  buffer = 0,
  callback = function()
    require("jdtls").organize_imports()
  end,
})

-- Java-specific keymaps (available once the ftplugin runs).
local function map(mode, lhs, rhs, desc)
  vim.keymap.set(mode, lhs, rhs, { buffer = 0, desc = desc })
end

map("n", "<leader>co", require("jdtls").organize_imports, "Organize imports")
map("n", "<leader>cxv", require("jdtls").extract_variable_all, "Extract variable")
map("x", "<leader>cxv", [[<ESC><CMD>lua require('jdtls').extract_variable_all(true)<CR>]], "Extract variable")
map("n", "<leader>cxc", require("jdtls").extract_constant, "Extract constant")
map("x", "<leader>cxc", [[<ESC><CMD>lua require('jdtls').extract_constant(true)<CR>]], "Extract constant")

-- DAP setup once jdtls attaches (needs the running client).
vim.api.nvim_create_autocmd("LspAttach", {
  buffer = 0,
  once = true,
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if not client or client.name ~= "jdtls" then
      return
    end
    if #bundles > 0 then
      require("jdtls").setup_dap({ hotcodereplace = "auto" })
      require("jdtls.dap").setup_dap_main_class_configs()
    end
  end,
})

jdtls.start_or_attach(config)
