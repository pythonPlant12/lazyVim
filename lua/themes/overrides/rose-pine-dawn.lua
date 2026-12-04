-- Rose Pine Dawn (light) is an external plugin theme; this file is its
-- companion: a balanced palette, by logical group (themes/color_groups.lua),
-- that themes/engine/palette.lua puts over the colors read from the plugin.
local M = {}

function M.is_active()
  local cs = vim.g.colors_name or ""
  return cs == "rose-pine-dawn" or (cs == "rose-pine" and vim.o.background == "light")
end

local ui = {
  bg = "#fbfbfd",
  fg = "#4f4a63",
  muted = "#6f6a7f",
  line = "#f1f2f5",
  border = "#9c96a7",
}
local syn = {
  comment = "#8e899b",
  string = "#5f7f52",
  number = "#8b5f85",
  func = "#9f5572",
  keyword = "#6f5a9b",
  operator = "#7a7486",
  type = "#71618f",
  constant = "#8b5f85",
  preproc = "#7d5fa6",
  special = "#8b5f85",
}

-- The palette handed to the rose-pine plugin for its dawn variant
-- (plugins/colorscheme.lua).
M.plugin_palette = {
  _nc = ui.bg,
  base = ui.bg,
  surface = ui.bg,
  overlay = ui.line,
  muted = ui.muted,
  subtle = syn.comment,
  text = ui.fg,
  love = "#a34655",
  gold = "#8a6b35",
  rose = syn.func,
  pine = "#68647a",
  foam = ui.muted,
  iris = syn.preproc,
  leaf = syn.string,
  highlight_low = ui.line,
  highlight_med = "#dedcf0",
  highlight_high = "#cec9d6",
}

-- Logical colors put over the ones read from the plugin's highlight groups.
M.colors = {
  bg = ui.bg,
  line_nr_bg = ui.bg,
  fg = ui.fg,
  muted = ui.muted,
  float_bg = ui.bg,
  float_fg = ui.fg,
  sidebar_bg = ui.bg,
  sidebar_fg = ui.fg,
  border = ui.border,
  directory = ui.fg,
  context_bg = ui.line,
  comment = syn.comment,
  string = syn.string,
  number = syn.number,
  boolean = syn.number,
  identifier = ui.fg,
  operator = syn.operator,
  ["function"] = syn.func,
  keyword = syn.keyword,
  type = syn.type,
  constant = syn.constant,
  preproc = syn.preproc,
  special = syn.special,
}

return M
