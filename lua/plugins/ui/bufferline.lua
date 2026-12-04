-- Bufferline shows one tab per Neovim tabpage, colored to match the active theme.
return {
  {
    "akinsho/bufferline.nvim",
    opts = function(_, opts)
      opts = opts or {}
      local label = require("features.revision_label")
      local paths = require("utils.path_display")
      -- The file a tab shows: its revision diff's file, or its window's buffer.
      local function tab_file(tab)
        return label.get(tab) or vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(vim.api.nvim_tabpage_get_win(tab)))
      end
      opts.options = vim.tbl_deep_extend("force", opts.options or {}, {
        mode = "tabs",
        separator_style = { "│", "│" },
        show_buffer_close_icons = false,
        show_close_icon = false,
        indicator = { style = "none" },
        diagnostics = false,
        -- Each tab is as wide as its full name.
        tab_size = 0,
        truncate_names = false,
        -- Tabs with the same file name show their folders (name_formatter).
        show_duplicate_prefix = false,
        -- The file name, with two or more folders while another tab's file
        -- has the same name. A revision diff adds `@hash` (features/revision_label).
        name_formatter = function(b)
          local file, ref = label.get(b.tabnr)
          file = file or b.path
          if file == "" then return end
          local name = paths.unique(file, vim.tbl_map(tab_file, vim.api.nvim_list_tabpages()))
          return ref and ("%s @%s"):format(name, ref) or name
        end,
      })
      -- Bufferline acts as a tabline; each theme owns its tab colors (`tab_*`
      -- in themes/color_groups.lua).
      local color_groups = require("themes.color_groups")

      -- Map the theme's tab colors onto every bufferline tab highlight group.
      local function tab_highlights()
        local p = require("themes.engine.palette").get()
        local c = {
          bg = p.tab_bg, fg = p.tab_fg, muted = p.tab_muted, border = p.tab_border,
          active_bg = p.tab_active_bg, active_fg = p.tab_active_fg,
        }
        -- A theme may draw the active tab regular (style `tab_bold`).
        local bold = color_groups.style(color_groups.is_active() and color_groups.active.styles, "tab_bold")
        return {
          fill                    = { bg = c.bg },
          background              = { fg = c.muted, bg = c.bg },
          tab                     = { fg = c.muted, bg = c.bg },
          tab_selected            = { fg = c.active_fg, bg = c.active_bg, bold = bold },
          tab_separator           = { fg = c.border, bg = c.bg },
          tab_separator_selected  = { fg = c.active_bg, bg = c.bg },
          tab_close               = { fg = c.muted, bg = c.bg },
          buffer_selected         = { fg = c.active_fg, bg = c.active_bg, bold = bold, italic = false },
          buffer_visible          = { fg = c.fg, bg = c.bg, italic = false },
          numbers_selected        = { fg = c.active_fg, bg = c.active_bg, bold = bold },
          numbers_visible         = { fg = c.fg, bg = c.bg },
          close_button            = { fg = c.muted, bg = c.bg },
          close_button_visible    = { fg = c.muted, bg = c.bg },
          close_button_selected   = { fg = c.active_fg, bg = c.active_bg },
          indicator_selected      = { fg = c.active_bg, bg = c.active_bg },
          indicator_visible       = { fg = c.bg, bg = c.bg },
          separator               = { fg = c.border, bg = c.bg },
          separator_selected      = { fg = c.active_bg, bg = c.bg },
          separator_visible       = { fg = c.border, bg = c.bg },
          duplicate_selected      = { fg = c.active_fg, bg = c.active_bg, bold = bold, italic = false },
          duplicate               = { fg = c.muted, bg = c.bg, italic = false },
          duplicate_visible       = { fg = c.muted, bg = c.bg, italic = false },
          modified_selected       = { fg = c.active_fg, bg = c.active_bg, italic = false },
          modified                = { fg = c.muted, bg = c.bg, italic = false },
          modified_visible        = { fg = c.muted, bg = c.bg, italic = false },
        }
      end

      opts.highlights = tab_highlights()
      -- Recompute tab colors whenever the colorscheme changes.
      vim.api.nvim_create_autocmd("ColorScheme", {
        callback = function()
          local ok, bufferline = pcall(require, "bufferline")
          if ok then
            opts.highlights = tab_highlights()
            bufferline.setup(opts)
          end
        end,
      })
      return opts
    end,
  },
}
