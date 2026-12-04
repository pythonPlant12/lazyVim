-- The language icon groups below take the theme's `icon_*` colors
-- (themes/color_groups.lua), so file chips stay readable across themes.
local function language_icon_extension_overrides()
  -- MiniIcons defaults are adjusted for common TS/JS/Python variants.
  return {
    ts = { glyph = "󰛦", hl = "MiniIconsLanguageTypeScript" },
    tsx = { glyph = "", hl = "MiniIconsLanguageTypeScript" },
    mts = { glyph = "󰛦", hl = "MiniIconsLanguageTypeScript" },
    cts = { glyph = "󰛦", hl = "MiniIconsLanguageTypeScript" },
    js = { glyph = "󰌞", hl = "MiniIconsLanguageJavaScript" },
    jsx = { glyph = "", hl = "MiniIconsLanguageJavaScript" },
    mjs = { glyph = "󰌞", hl = "MiniIconsLanguageJavaScript" },
    cjs = { glyph = "󰌞", hl = "MiniIconsLanguageJavaScript" },
    py = { glyph = "󰌠", hl = "MiniIconsLanguagePython" },
    pyi = { glyph = "󰌠", hl = "MiniIconsLanguagePython" },
  }
end

return {
  {
    "LazyVim/LazyVim",
    opts = {
      icons = {
        -- Kind icons are shared by completion, breadcrumbs, and diagnostics UI.
        kinds = {
          Text          = "󰉿 ",
          Method        = "󰆧 ",
          Function      = "󰊕 ",
          Constructor   = "󰊓 ",
          Field         = "󰆧 ",
          Variable      = "󰆦 ",
          Class         = "󰠱 ",
          Interface     = "󰜰 ",
          Module        = "󰅩 ",
          Property      = "󰆧 ",
          Unit          = "󰑭 ",
          Value         = "󰎠 ",
          Enum          = "󰍜 ",
          Keyword       = "󰌋 ",
          Snippet       = "󰅧 ",
          Color         = "󰏘 ",
          File          = "󰈙 ",
          Reference     = "󰈇 ",
          Folder        = "󰉋 ",
          EnumMember    = "󰲣 ",
          Constant      = "󰏿 ",
          Struct        = "󰙅 ",
          Event         = "󰑧 ",
          Operator      = "󰆕 ",
          TypeParameter = "󰬛 ",
          Array         = " ",
          Boolean       = "󰨙 ",
          Key           = " ",
          Namespace     = "󰦮 ",
          Null          = " ",
          Number        = "󰎠 ",
          Object        = " ",
          Package       = " ",
          String        = " ",
        },
      },
    },
  },
  {
    "nvim-mini/mini.icons",
    opts = function(_, opts)
      opts.extension = vim.tbl_deep_extend("force", opts.extension or {}, language_icon_extension_overrides())
      return opts
    end,
  },
}
