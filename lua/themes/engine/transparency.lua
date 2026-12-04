-- Transparency handling: the Snacks backdrop behind floats of themes whose
-- surface colors are "NONE".
local M = {}

-- True when the theme in use lets the terminal background show (its `bg` is "NONE").
function M.is_transparent_theme()
  local color_groups = require("themes.color_groups")
  return color_groups.is_active() and color_groups.active.colors.bg == "NONE"
end

-- Transparent themes keep the dim backdrop behind Snacks floats; opaque themes drop it.
function M.apply_snacks_backdrop()
  if Snacks == nil or type(Snacks.config) ~= "table" then return end

  local transparent = M.is_transparent_theme()
  local function merge_style(name, style)
    Snacks.config.styles = Snacks.config.styles or {}
    Snacks.config.styles[name] = vim.tbl_deep_extend("force", Snacks.config.styles[name] or {}, style)
  end

  for _, name in ipairs({
    "float",
    "help",
        "notification",
    "notification_history",
    "scratch",
    "snacks_image",
    "terminal",
  }) do
    merge_style(name, { backdrop = transparent and nil or false })
  end
  -- vim.ui.input prompts and lazygit never dim the editor behind them (see colorscheme.lua).
  merge_style("input", { backdrop = false })
  merge_style("lazygit", { backdrop = false })
end

return M
