-- Theme loader. An own theme is lua/themes/<name>.lua: a table of colors by
-- logical group (themes/color_groups.lua). Any other name is the colorscheme
-- of a plugin (catppuccin, rose-pine).
local M = {}

-- The table of an own theme, read from its file; nil for any other name.
function M.own(name)
  local chunk = loadfile(("%s/lua/themes/%s.lua"):format(vim.fn.stdpath("config"), name))
  local theme = chunk and chunk()
  return type(theme) == "table" and theme.colors and theme or nil
end

-- Names of the own themes, sorted.
function M.names()
  local names = {}
  for _, path in ipairs(vim.fn.globpath(vim.fn.stdpath("config") .. "/lua/themes", "*.lua", false, true)) do
    local name = vim.fn.fnamemodify(path, ":t:r")
    if M.own(name) then names[#names + 1] = name end
  end
  return names
end

-- Apply a theme by name, with the events of `:colorscheme`.
function M.load(name)
  local theme = M.own(name)
  if not theme then return vim.cmd.colorscheme(name) end
  theme.name = name
  vim.api.nvim_exec_autocmds("ColorSchemePre", { pattern = name })
  require("themes.color_groups").load(theme)
  vim.api.nvim_exec_autocmds("ColorScheme", { pattern = name })
end

return M
