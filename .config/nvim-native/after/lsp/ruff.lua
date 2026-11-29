-- ruff 0.17 turned on a much bigger default rule set (pyupgrade, isort, bugbear, ...).
-- Repos with no ruff config of their own (flake8/black/isort ones like job-entry-api)
-- lit up with thousands of warnings. Keep the pre-0.17 defaults for those repos.
-- filesystemFirst: a repo's own ruff.toml / [tool.ruff] still wins over this.
return {
  init_options = {
    settings = {
      configurationPreference = "filesystemFirst",
      lint = {
        select = { "E4", "E7", "E9", "F" },
      },
    },
  },
}
