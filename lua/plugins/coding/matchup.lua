---@diagnostic disable: undefined-global

-- vim-matchup: highlights and jumps between matching words and tags
-- (<div>/</div>, if/end, function/return) in addition to brackets. It replaces
-- the built-in matchparen; brackets keep the MatchParen colors from
-- autocmds/matchpairs.lua.
return {
  {
    "andymass/vim-matchup",
    -- Not lazy-loaded: match-up loads little at startup and its README advises
    -- against event loading.
    lazy = false,
    init = function()
      -- No statusline/popup preview of an offscreen match.
      vim.g.matchup_matchparen_offscreen = {}
      -- No "◀ try" label after the closing bracket of a matched block.
      vim.g.matchup_treesitter_disable_virtual_text = true
      -- Highlight after a short pause, not on every cursor move.
      vim.g.matchup_matchparen_deferred = 1
    end,
    config = function()
      -- Matching words and tags: bold, in their own syntax color, on the
      -- theme's `ref_bg` (themes/color_groups.lua).
      require("themes.engine.palette").apply()
    end,
  },
}
