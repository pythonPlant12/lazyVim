-- Colorscheme bootstrap: pick/persist the theme, sync background & transparency, then configure providers (catppuccin, rose-pine, snacks).
-- Theme selection is persisted in state so <leader>ut survives restarts.
local state_file = vim.fn.stdpath("state") .. "/theme"
local f = io.open(state_file, "r")
local cs
local catppuccin_flavour = "mocha"

local themes = require("themes")
local dawn = require("themes.overrides.rose-pine-dawn")
-- Colorschemes of the rose-pine plugin (own themes are lua/themes/<name>.lua).
local plugin_schemes = { ["rose-pine"] = true, ["rose-pine-dawn"] = true, ["rose-pine-moon"] = true }

if f then
  local saved = f:read("*l")
  f:close()
  if saved and saved ~= "" then
    saved = saved:gsub("%s+", "")
    if saved:match("^catppuccin:") then
      catppuccin_flavour = saved:sub(12)
      cs = "catppuccin"
    elseif plugin_schemes[saved] or themes.own(saved) then
      cs = saved
    end
  end
end

-- No saved theme: match the macOS light/dark appearance.
if not cs then
  local appearance = vim.fn.system("defaults read -g AppleInterfaceStyle 2>/dev/null"):gsub("%s+", "")
  cs = appearance == "Dark" and "default-dark" or "default-light"
end

-- Set the background before UI plugins derive their palettes.
local own = themes.own(cs)
local is_light = own and own.background == "light"
  or cs == "rose-pine-dawn"
  or (cs == "catppuccin" and catppuccin_flavour == "latte")
vim.o.background = is_light and "light" or "dark"
local transparent = own ~= nil and own.colors.bg == "NONE"

return {
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = function() themes.load(cs) end,
    },
  },
  {
    "folke/snacks.nvim",
    priority = 1000,
    optional = true,
    opts = function(_, opts)
      opts = opts or {}
      -- Transparent themes keep the dim backdrop behind Snacks floats.
      opts.styles = opts.styles or {}
      local function merge_style(name, style)
        opts.styles[name] = vim.tbl_deep_extend("force", opts.styles[name] or {}, style)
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
      -- vim.ui.input prompts and lazygit never dim the editor behind them.
      merge_style("input", { backdrop = false })
      merge_style("lazygit", { backdrop = false })

      opts.scroll = opts.scroll or {}
      -- Disable animated scroll to keep cursor movement smooth.
      opts.scroll.enabled = false
      return opts
    end,
  },
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = true,
    opts = {
      flavour = catppuccin_flavour,
      no_bold = true,
      no_italic = true,
    },
  },
  {
    "rose-pine/neovim",
    name = "rose-pine",
    lazy = true,
    opts = {
      palette = { dawn = dawn.plugin_palette },
      styles = {
        italic = false,
        bold = false,
      },
    },
  },
}
