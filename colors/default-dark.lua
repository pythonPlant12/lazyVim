local source = vim.fn.stdpath("config") .. "/colors/islands-dark.lua"
vim.g._islands_opaque_default = true
dofile(source)
vim.g._islands_opaque_default = nil

-- Softer than islands-dark: the background a step lighter, a gray selection
-- and every color a little less strong (a milder Meteorite Gray Dimmed: 80% of
-- the saturation, bright colors pulled a tenth toward mid).
local bg_from, bg_to = "#151619", "#1B1C20"
local selection = "#363940"
-- The active line of Zed's Islands Dark (#1F2024), a little lighter.
local cursorline = "#222429"
-- Islands blue selection -> gray. Its active line color, on the active tab
-- too, stays a darker gray there.
local recolor_bg = { ["#253A63"] = selection, ["#1F2024"] = "#222428" }

package.loaded["themes.cursor"] = nil
local dim = require("themes.cursor").dim
local function soft(hex, dark)
  hex = hex:upper()
  if hex == bg_from then return bg_to end
  if dark and recolor_bg[hex] then return recolor_bg[hex] end
  local out = dim(hex, dark, 0.8, 0.1)
  -- dim() skips dark colors; text colors there still get the saturation cut.
  if out == hex and not dark then out = dim(hex, true, 0.8, 0.1) end
  return out
end

local function soften_table(t)
  for k, v in pairs(t) do
    if type(v) == "table" then
      soften_table(v)
    elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then
      -- Background keys (…bg, surface, cap, container): saturation cut only.
      local key = tostring(k)
      t[k] = soft(v, key:find("bg") ~= nil or key == "surface" or key == "cap" or key == "container")
    end
  end
end

if type(vim.g.theme_custom_hl) == "table" then
  -- The statusline panel; the treesitter-context panel shares it.
  local surface, soft_fg = "#2B2D30", "#CED0D6"
  local t = vim.tbl_extend("force", vim.g.theme_custom_hl, {
    name = "default-dark",
    snacks_match = "#FFD6A3",
    treesitter_context_bg = surface,
    -- As Zed Dark's tab bar: muted tabs on the editor background, the active
    -- tab on the statusline panel, not bold.
    tabline = { fg = "#6F737A", muted = "#6F737A", border = "#393B40", active_bg = surface, active_fg = "#BCBEC4", bg = bg_to, bold = false },
  })
  -- Opaque variant: statusline sits on a gray panel instead of transparency.
  -- Mode, branch, path and LSP servers as Zed Dark: flat text on the panel, no
  -- chips; the mode white, the branch and path a light gray.
  local function flat() return { fg = "#DFE1E5", bg = surface } end
  t.statusline = vim.tbl_deep_extend("force", t.statusline or {}, {
    surface = surface,
    mode = { normal = flat(), insert = flat(), visual = flat(), replace = flat(), command = flat() },
    git = { bg = surface, fg = soft_fg, green = "#7CA686", yellow = "#F2C55C", peach = "#CF8E6D", red = "#FA6675" },
    path = { fg = soft_fg, bg = surface },
    lsp = { bg = surface },
  })
  soften_table(t)
  t.select_bg = selection
  t.cursorline_bg = cursorline
  -- List cursor rows stay on the selection gray; the active line is too faint there.
  t.list_bg = selection
  -- A block cursor, a darker gray (the comment color) in Insert mode.
  t.cursor = { normal = "#EAF0F8", insert = "#7B7E84", replace = "#C59177", text = bg_to }
  vim.g.theme_custom_hl = t
end
vim.g.colors_name = "default-dark"

-- Same LSP group coverage as the Meteorite themes, in this theme's colors.
package.loaded["themes.semantic"] = nil
require("themes.semantic").fill_lsp()

-- The theme engine and plugins set more groups on ColorScheme; soften every
-- group after them.
local function soften_groups()
  local function hex(n) return string.format("#%06X", n) end
  for name, spec in pairs(vim.api.nvim_get_hl(0, {})) do
    if not spec.link and (spec.fg or spec.bg or spec.sp) then
      if spec.fg then spec.fg = soft(hex(spec.fg), false) end
      if spec.sp then spec.sp = soft(hex(spec.sp), false) end
      if spec.bg then spec.bg = soft(hex(spec.bg), true) end
      vim.api.nvim_set_hl(0, name, spec)
    end
  end
  -- Attributes, keys and HTML/Vue element names use the variable color
  -- (white-gray).
  local variable_fg = vim.api.nvim_get_hl(0, { name = "@variable", link = false }).fg
  -- Parameters a lighter purple, near Zed Dark's.
  local param_fg = "#C7ACE9"
  require("themes.semantic").apply(vim.api.nvim_set_hl, {
    member = { fg = variable_fg },
    parameter = { fg = param_fg },
    ["parameter.builtin"] = { fg = param_fg },
  })
  vim.api.nvim_set_hl(0, "@lsp.type.typeParameter", { fg = param_fg })
  -- Any token with the parameter modifier (basedpyright can send a type[...]
  -- parameter as a class), above the token type's priority.
  for _, lang in ipairs({ "", ".rust", ".typescript", ".javascript", ".python" }) do
    vim.api.nvim_set_hl(0, "@lsp.mod.parameter" .. lang, { fg = param_fg })
  end
  for _, g in ipairs({
    "htmlTagName", "htmlTagN", "htmlSpecialTagName",
    "@tag", "@tag.builtin", "@tag.html", "@tag.builtin.html", "@tag.vue", "@tag.builtin.vue",
    "@constructor.vue", "@lsp.type.component", "@lsp.type.component.vue",
  }) do
    vim.api.nvim_set_hl(0, g, { fg = variable_fg })
  end
  -- Classes, structs, enums, interfaces and type names take Zed Dark's type
  -- color, unsoftened.
  for _, g in ipairs({
    "Type", "@constructor",
    "@lsp.type.class", "@lsp.type.enum", "@lsp.type.interface", "@lsp.type.struct",
    "@lsp.type.type", "@lsp.type.typeAlias", "@lsp.typemod.class.callable",
  }) do
    local spec = vim.api.nvim_get_hl(0, { name = g, link = false })
    spec.fg = "#DBA39D"
    vim.api.nvim_set_hl(0, g, spec)
  end
  -- The cursor groups were softened above; set their exact colors again.
  require("features.theme_cursor").apply()
  vim.api.nvim_set_hl(0, "CursorLine", { bg = cursorline })
  for _, g in ipairs({ { "CursorLineNr", cursorline }, { "Visual", selection } }) do
    local spec = vim.api.nvim_get_hl(0, { name = g[1], link = false })
    spec.bg = g[2]
    vim.api.nvim_set_hl(0, g[1], spec)
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("DefaultDarkSoften", { clear = true }),
  callback = function()
    if vim.g.colors_name == "default-dark" then soften_groups() end
  end,
})
