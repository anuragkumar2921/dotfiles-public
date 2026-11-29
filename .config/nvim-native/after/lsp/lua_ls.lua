-- Make lua_ls know the Neovim runtime, so `vim` isn't an undefined global and
-- `vim.api.*` completes. Pattern from nvim-lspconfig's lua_ls docs.
-- Skipped in projects that bring their own .luarc.json(c).
return {
  on_init = function(client)
    if client.workspace_folders then
      local path = client.workspace_folders[1].name
      if
        path ~= vim.fn.stdpath("config")
        and (vim.uv.fs_stat(path .. "/.luarc.json") or vim.uv.fs_stat(path .. "/.luarc.jsonc"))
      then
        return
      end
    end

    client.config.settings.Lua = vim.tbl_deep_extend("force", client.config.settings.Lua, {
      runtime = {
        version = "LuaJIT", -- Neovim's Lua
        path = { "lua/?.lua", "lua/?/init.lua" }, -- find modules the way require() does
      },
      workspace = {
        checkThirdParty = false,
        library = {
          vim.env.VIMRUNTIME,
          "${3rd}/luv/library", -- types for vim.uv
        },
      },
    })
  end,
  settings = {
    Lua = {},
  },
}
