return {
  settings = {
    gopls = {
      -- Also see files behind these build tags (wire injectors, integration tests).
      buildFlags = { "-tags=wireinject,!wireinject,integration" },
      analyses = {
        ST1000 = false, -- no "at least one file in a package should have a package comment"
      },
    },
  },
}
