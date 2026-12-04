---@diagnostic disable: undefined-global

-- vim-illuminate: highlights other occurrences of the word under the cursor.
return {
  {
    "RRethy/vim-illuminate",
    event = { "BufReadPost", "BufNewFile" },
    -- Highlight references under cursor, but delay/disable noisy filetypes to avoid movement lag.
    opts = {
      delay = 300,
      -- Large files and vue keep LSP-only highlighting: the server computes
      -- references, so no regex/treesitter scanning on every cursor move.
      large_file_cutoff = 2000,
      large_file_overrides = {
        providers = { "lsp" },
      },
      filetype_overrides = {
        html = { providers = {} },
        htmldjango = { providers = {} },
        jinja = { providers = {} },
        jinja2 = { providers = {} },
        vue = { providers = { "lsp" } },
      },
      modes_allowlist = { "n" },
    },
    config = function(_, opts)
      require("illuminate").configure(opts)

      -- The plugin defined its groups; put the theme's `ref_bg` back on them.
      require("themes.engine.palette").apply()
    end,
  },
}
