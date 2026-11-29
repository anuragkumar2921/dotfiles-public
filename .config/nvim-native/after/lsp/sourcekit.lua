-- Xcode's sourcekit-lsp, found through xcrun (not installed by Mason).
-- Swift only: clangd handles c, cpp, objc and objcpp.
return {
  cmd = { "xcrun", "sourcekit-lsp" },
  filetypes = { "swift" },
}
