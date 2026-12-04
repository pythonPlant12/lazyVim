---@diagnostic disable: undefined-global

-- rainbow-delimiters.nvim: color-codes matching brackets/parens by nesting depth.
return {
  {
    "HiPhish/rainbow-delimiters.nvim",
    -- Not lazy-loaded: on VeryLazy it missed the FileType of the file opened at
    -- startup, so that buffer had no bracket colors.
    lazy = false,
    init = function()
      -- Muted delimiter colors help nesting without overpowering the theme.
      vim.g.rainbow_delimiters = {
        strategy = {
          [""] = "rainbow-delimiters.strategy.global",
          vim = "rainbow-delimiters.strategy.local",
        },
        query = {
          [""] = "rainbow-delimiters",
          -- Vue tags keep their tag colors (queries/vue/rainbow-script.scm); the
          -- TypeScript inside gets bracket colors.
          vue = "rainbow-script",
        },
        -- HTML templates already have dense syntax colors, so skip rainbow there.
        blacklist = { "html" },
        highlight = {
          "RainbowDelimiterBlueMuted",
          "RainbowDelimiterGoldMuted",
          "RainbowDelimiterCyanMuted",
          "RainbowDelimiterPurpleMuted",
          "RainbowDelimiterGreenMuted",
          "RainbowDelimiterAmberMuted",
        },
      }
    end,
  },
}
