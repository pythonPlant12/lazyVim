-- A theme with `block_cursor` has a block in every mode but Replace, in the
-- colors of the cursor groups (themes/color_groups.lua).
-- Neovim sends the colors to the terminal with OSC 12; Herdr forwards them to
-- the outer terminal (terminal_installation herdr/patches/0008).
local M = {}

local default_guicursor = vim.o.guicursor

function M.apply()
  local color_groups = require("themes.color_groups")
  vim.o.guicursor = color_groups.is_active() and color_groups.active.block_cursor
      and "n-v-sm:block-Cursor,i-ci-ve-c:block-CursorInsert,r-cr-o:hor20-CursorReplace,a:blinkwait0-blinkon0-blinkoff0"
    or default_guicursor
end

function M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("ThemeCursor", { clear = true }),
    callback = M.apply,
  })
  M.apply()
end

return M
