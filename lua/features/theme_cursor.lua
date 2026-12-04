-- The theme's cursor colors (`cursor` in vim.g.theme_custom_hl): a block in
-- every mode but Replace, in the Insert color in Insert and command-line mode.
-- Neovim sends the colors to the terminal with OSC 12; Herdr forwards them to
-- the outer terminal (terminal_installation herdr/patches/0008).
local M = {}

local default_guicursor = vim.o.guicursor

function M.apply()
  local t = vim.g.theme_custom_hl
  local c = type(t) == "table" and t.name == vim.g.colors_name and t.cursor
  if type(c) ~= "table" then
    vim.o.guicursor = default_guicursor
    return
  end
  vim.api.nvim_set_hl(0, "Cursor",        { fg = c.text, bg = c.normal })
  vim.api.nvim_set_hl(0, "CursorInsert",  { fg = c.text, bg = c.insert })
  vim.api.nvim_set_hl(0, "CursorReplace", { fg = c.text, bg = c.replace })
  vim.o.guicursor = "n-v-sm:block-Cursor,i-ci-ve-c:block-CursorInsert,r-cr-o:hor20-CursorReplace,a:blinkwait0-blinkon0-blinkoff0"
end

function M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("ThemeCursor", { clear = true }),
    callback = M.apply,
  })
  M.apply()
end

return M
