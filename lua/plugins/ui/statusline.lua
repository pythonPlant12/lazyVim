-- Lualine statusline: mode chip, git branch chip, diagnostics pill, LSP/tool chips,
-- and path breadcrumbs. All colors come from the theme in use, by logical group
-- (themes/color_groups.lua, "Status line").
local palette = require("themes.engine.palette")
local color_groups = require("themes.color_groups")

-- Server name -> its `server_*` color group.
local server_group = {}
for key, names in pairs(color_groups.servers) do
  for _, name in ipairs(names) do server_group[name] = key end
end

-- Ghostty renders colored cell backgrounds translucent (background-opacity-cells)
-- but glyphs stay opaque. Pill cap glyphs must be pre-blended toward the terminal
-- background by the opacity, or they look more saturated than the pill bodies.
local ghostty_cache
local function ghostty_info()
  if ghostty_cache then return ghostty_cache end
  ghostty_cache = { alpha = 1 }
  local dir = vim.fn.expand("~/Library/Application Support/com.mitchellh.ghostty")
  if vim.fn.isdirectory(dir) == 0 then dir = vim.fn.expand("~/.config/ghostty") end
  local theme
  local ok, lines = pcall(vim.fn.readfile, dir .. "/config")
  if ok then
    for _, l in ipairs(lines) do
      local a = l:match("^%s*background%-opacity%s*=%s*([%d%.]+)")
      if a then ghostty_cache.alpha = tonumber(a) or 1 end
      theme = l:match("^%s*theme%s*=%s*(%S+)") or theme
    end
  end
  if theme then
    local ok2, tl = pcall(vim.fn.readfile, dir .. "/themes/" .. theme)
    if ok2 then
      for _, l in ipairs(tl) do
        local bgc = l:match("^%s*background%s*=%s*(#%x%x%x%x%x%x)")
        if bgc then ghostty_cache.backdrop = bgc break end
      end
    end
  end
  return ghostty_cache
end

-- What a translucent cell of `hex` visually looks like; use for cap glyph colors.
local function blend_cap(hex)
  if type(hex) ~= "string" or not hex:match("^#%x%x%x%x%x%x$") then return hex end
  local g = ghostty_info()
  if g.alpha >= 0.999 or not g.backdrop then return hex end
  local function mix(i)
    local c = tonumber(hex:sub(i, i + 1), 16)
    local b = tonumber(g.backdrop:sub(i, i + 1), 16)
    return math.floor(c * g.alpha + b * (1 - g.alpha) + 0.5)
  end
  return string.format("#%02X%02X%02X", mix(2), mix(4), mix(6))
end

-- Lualine mode theme from the theme's mode chip colors.
local function lualine_theme()
  local p = palette.get()
  local function row(m)
    return {
      a = { fg = p["mode_" .. m .. "_fg"], bg = p["mode_" .. m .. "_bg"], gui = "bold" },
      b = { fg = p.statusline_fg, bg = p.statusline_bg, gui = "bold" },
      c = { fg = p.statusline_fg, bg = p.statusline_bg },
    }
  end
  local inactive = { fg = p.statusline_muted, bg = p.statusline_bg }
  return {
    normal = row("normal"),
    insert = row("insert"),
    visual = row("visual"),
    replace = row("replace"),
    command = row("command"),
    inactive = { a = inactive, b = inactive, c = inactive },
  }
end

-- The three breadcrumb chip backgrounds, in turn.
local function chip_bgs()
  local p = palette.get()
  return { p.status_chip_bg_1, p.status_chip_bg_2, p.status_chip_bg_3 }
end

return {
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    opts = function(_, opts)
      opts.options = vim.tbl_extend("force", opts.options or {}, {
        theme = lualine_theme(),
        section_separators = { left = "", right = "" },
        component_separators = { left = "", right = "" },
        -- Avoid CursorMoved refreshes; diagnostics/LSP/git events keep this fresh enough.
        refresh = {
          statusline = 99999,
          tabline = 99999,
          winbar = 99999,
          events = {
            "WinEnter",
            "BufEnter",
            "BufWritePost",
            "SessionLoadPost",
            "FileChangedShellPost",
            "VimResized",
            "Filetype",
            "DiagnosticChanged",
            "LspAttach",
            "LspDetach",
            "ModeChanged",
          },
        },
      })

      opts.sections = opts.sections or {}

      -- Colors for the mode chip; special editor states override the mode color.
      -- All colors come from the theme (`state_*` / `mode_*`).
      local function mode_chip_color()
        local p = palette.get()
        local state = vim.fn.reg_recording() ~= "" and "recording"
          or vim.g.window_resize_mode and "resize"
          or require("keymaps.multicursor").active() and "multicursor"
        if state then
          return { fg = p["state_" .. state .. "_fg"], bg = p["state_" .. state .. "_bg"], gui = "bold" }
        end

        local mode = vim.fn.mode(1)
        local m = mode:sub(1, 1) == "i" and "insert"
          or (mode == "v" or mode == "V" or mode == "\22") and "visual"
          or "normal"
        return { fg = p["mode_" .. m .. "_fg"], bg = p["mode_" .. m .. "_bg"], gui = "bold" }
      end

      local function rounded() return vim.g.statusline_rounded ~= false end

      -- Rounded pill cap as its own component. Cap glyphs are foreground text, so
      -- their color is pre-blended (blend_cap) to match the translucent pill body.
      local function chip_cap(glyph, bg_fn, cond)
        return {
          glyph,
          color = function()
            -- Square mode: the cap cell becomes chip padding (chip bg).
            if not rounded() then return { bg = bg_fn() } end
            return { fg = blend_cap(bg_fn()), bg = palette.get().statusline_bg }
          end,
          separator = "",
          padding = { left = 0, right = 0 },
          cond = cond,
        }
      end
      -- Cap glyphs are resolved at render time so <leader>uR can toggle them.
      -- Square mode uses a space painted in the chip bg, so widths stay the same.
      local function cap_l() return rounded() and "\u{E0B6}" or " " end
      local function cap_r() return rounded() and "\u{E0B4}" or " " end

      -- Mode chip; special editor states (recording/multicursor/resize) override it.
      opts.sections.lualine_a = {
        chip_cap(cap_l, function() return mode_chip_color().bg end),
        {
          "mode",
          fmt = function(mode)
            -- blink.cmp disables all completion while recording; make it loud.
            local rec = vim.fn.reg_recording()
            if rec ~= "" then return "RECORDING @" .. rec end
            if vim.g.window_resize_mode then return "RESIZE WINDOW" end
            local cursors = require("keymaps.multicursor").count()
            if cursors > 0 then return "MULTI CURSOR " .. (cursors + 1) end
            return mode
          end,
          color = mode_chip_color,
          separator = "",
          padding = { left = 1, right = 1 },
        },
        chip_cap(cap_r, function() return mode_chip_color().bg end),
      }
      opts.sections.lualine_x = {}

      -- Chip cap highlights (pre-blended, so not plain theme colors); the chip
      -- bodies and every other status line group come from themes/color_groups.lua.
      local function setup_breadcrumb_hl()
        local surface = palette.get().statusline_bg
        for i, bg in ipairs(chip_bgs()) do
          vim.api.nvim_set_hl(0, "LualineChipCap" .. i, { fg = blend_cap(bg), bg = surface ~= "NONE" and surface or nil })
        end
      end
      setup_breadcrumb_hl()

      -- Reapply the lualine mode theme after theme changes.
      local function setup_lualine_theme_hl()
        local ok, lualine = pcall(require, "lualine")
        if not ok then return end
        local cfg = lualine.get_config()
        cfg.options = cfg.options or {}
        cfg.options.theme = lualine_theme()
        lualine.setup(cfg)
      end

      -- Git branch.
      local function has_git_branch()
        return vim.b.gitsigns_head ~= nil and vim.b.gitsigns_head ~= ""
      end
      local revision_label = require("features.revision_label")
      local function has_revision() return revision_label.get() ~= nil end
      -- A chip on the git background: caps around text_fn, shown while cond holds.
      local function git_chip(text_fn, cond)
        local function bg() return palette.get().status_git_bg end
        return {
          chip_cap(cap_l, bg, cond),
          { text_fn, cond = cond, padding = { left = 1, right = 1 }, separator = "", color = function() return { bg = bg() } end },
          chip_cap(cap_r, bg, cond),
        }
      end
      opts.sections.lualine_b = git_chip(function()
        local branch = vim.b.gitsigns_head
        if not branch or branch == "" then return "" end
        return "%#LualineGitBranch#󰘬 " .. branch
      end, has_git_branch)
      -- Revision chip: the commit in the revision diff of this tab
      -- (features/revision_label), the same in every pane of the tab.
      vim.list_extend(opts.sections.lualine_b, git_chip(function()
        local _, ref, source = revision_label.get()
        return "%#LualineGitBranch#\u{F417} " .. ref .. (source and " (" .. source .. ")" or "")
      end, has_revision))
      table.insert(opts.sections.lualine_b, {
        function() return "|" end,
        padding = { left = 1, right = 1 },
        separator = "",
        color = function()
          return { fg = palette.get().status_chip_sep }
        end,
        cond = function() return has_git_branch() or has_revision() end,
      })

      -- Remove LazyVim defaults before adding custom diagnostics/LSP/tool chips.
      local new_c = {}
      for i, comp in ipairs(opts.sections.lualine_c or {}) do
        if i == 1 then goto skip end
        if type(comp) == "table" and comp[1] == "diagnostics" then goto skip end
        if type(comp) == "table" and comp[1] == "filetype" and comp.icon_only then goto skip end
        if type(comp) == "table" and type(comp[1]) == "function" and type(comp.cond) == "function" then goto skip end
        table.insert(new_c, comp)
        ::skip::
      end
      opts.sections.lualine_c = new_c

      -- Compact diagnostics pill, hidden when the current buffer has no diagnostics.
      local function has_diagnostics()
        local d = vim.diagnostic.count(0)
        local e = d[vim.diagnostic.severity.ERROR] or 0
        local w = d[vim.diagnostic.severity.WARN] or 0
        local inf = d[vim.diagnostic.severity.INFO] or 0
        local h = d[vim.diagnostic.severity.HINT] or 0
        return e + w + inf + h > 0
      end
      table.insert(opts.sections.lualine_x, 1, chip_cap(cap_r, function() return palette.get().status_diag_container end, has_diagnostics))
      table.insert(opts.sections.lualine_x, 1, {
        function()
          local d = vim.diagnostic.count(0)
          local e = d[vim.diagnostic.severity.ERROR] or 0
          local w = d[vim.diagnostic.severity.WARN] or 0
          local inf = d[vim.diagnostic.severity.INFO] or 0
          local h = d[vim.diagnostic.severity.HINT] or 0
          if e + w + inf + h == 0 then return "" end
          local parts = {}
          if e > 0 then table.insert(parts, "%#DiagPillError#E " .. e) end
          if w > 0 then table.insert(parts, "%#DiagPillWarn#W " .. w) end
          if inf > 0 then table.insert(parts, "%#DiagPillInfo#I " .. inf) end
          if h > 0 then table.insert(parts, "%#DiagPillHint#H " .. h) end
          return table.concat(parts, " ")
        end,
        cond = has_diagnostics,
        separator = "",
        color = function()
          local p = palette.get()
          return { fg = p.statusline_muted, bg = p.status_diag_container }
        end,
        padding = { left = 1, right = 1 },
      })
      table.insert(opts.sections.lualine_x, 1, chip_cap(cap_l, function() return palette.get().status_diag_container end, has_diagnostics))

      -- Icons for the LSP/tool chips.
      local lsp_icons = {
        vtsls          = "󰛦 ",
        ts_ls          = "󰛦 ",
        tsserver       = "󰛦 ",
        vue_ls         = "󰡄 ",
        volar          = "󰡄 ",
        eslint         = " ",
        tailwindcss    = "󱏿 ",
        lua_ls         = "󰢱 ",
        pyright        = "󰌠 ",
        basedpyright   = "󰌠 ",
        pylsp          = "󰌠 ",
        jsonls         = "󰘦 ",
        html           = "󰌝 ",
        cssls          = "󰌜 ",
        emmet_ls       = "󰯸 ",
        bashls         = " ",
        dockerls       = "󰡨 ",
        yamlls         = "󰘦 ",
        copilot        = " ",
        ["null-ls"]    = "󱏿 ",
        ruff           = "󰉁 ",
        ruff_lsp       = "󰉁 ",
        taplo          = "󰒓 ",
        marksman       = "󰍔 ",
        ty             = "󰄬 ",
        jinja_lsp      = "󰅩 ",
        ["jinja-lsp"]  = "󰅩 ",
        bacon_ls       = " ",
        ["bacon-ls"]   = " ",
        rust_analyzer  = " ",
        ["rust-analyzer"] = " ",
        jdtls          = "󰬷 ",
      }

      -- One refresh path keeps all statusline highlights in sync after theme/layout changes.
      local function refresh_statusline_colors(full)
        if full then
          ghostty_cache = nil -- terminal theme/opacity may have changed
          setup_lualine_theme_hl()
        end
        setup_breadcrumb_hl()
        local ok, lualine = pcall(require, "lualine")
        if ok then
          lualine.refresh({ place = { "statusline" } })
        else
          vim.cmd("redrawstatus")
        end
      end

      local refresh_group = vim.api.nvim_create_augroup("LualineStatuslineRefresh", { clear = true })
      vim.api.nvim_create_autocmd("ColorScheme", {
        group = refresh_group,
        callback = function()
          vim.schedule(function()
            refresh_statusline_colors(true)
          end)
        end,
      })
      vim.api.nvim_create_autocmd("OptionSet", {
        group = refresh_group,
        pattern = "background",
        callback = function()
          vim.schedule(function()
            refresh_statusline_colors(true)
          end)
        end,
      })
      vim.api.nvim_create_autocmd({ "VimResized", "WinResized", "FocusGained", "TabEnter" }, {
        group = refresh_group,
        callback = function()
          vim.schedule(function()
            refresh_statusline_colors(false)
          end)
        end,
      })

      -- Show attached language servers, excluding standalone ESLint/Copilot chips below.
      table.insert(opts.sections.lualine_x, chip_cap(cap_l, function() return palette.get().status_lsp_bg end))
      table.insert(opts.sections.lualine_x, {
        function()
          local clients = vim.lsp.get_clients({ bufnr = 0 })
          if #clients == 0 then return "" end
          local parts = {}
          local seen = {}
          local labels = {
            cssls = "css",
          }
          for _, c in ipairs(clients) do
            if c.name == "eslint" or c.name == "copilot" or c.name == "emmet_language_server" then goto continue end
            if not seen[c.name] then
              seen[c.name] = true
              local icon = lsp_icons[c.name] or "󰒋 "
              local hl = color_groups.server_hl(c.name)
              local label = labels[c.name] or c.name
              if server_group[c.name] then
                parts[#parts + 1] = "%#" .. hl .. "#" .. icon .. label .. "%#LualineLspBase#"
              else
                parts[#parts + 1] = "%#LualineLspFallback#" .. icon .. label .. "%#LualineLspBase#"
              end
            end
            ::continue::
          end
          return table.concat(parts, "  ")
        end,
        separator = "",
        color = function()
          local p = palette.get()
          return { fg = p.status_lsp_base, bg = p.status_lsp_bg }
        end,
      })

      -- Copilot chip: purple when available, yellow while generating, gray only
      -- when copilot is not attached to the buffer at all.
      table.insert(opts.sections.lualine_x, {
        function()
          local icon = " "
          local ok, status = pcall(require, "copilot.status")
          local s = ok and status.data and status.data.status or ""
          if s == "InProgress" then
            return "%#LualineCopilotSpinner#" .. icon .. "copilot%#LualineLspBase#"
          end
          local attached = #vim.lsp.get_clients({ name = "copilot", bufnr = 0 }) > 0
          if attached then
            return "%#LualineCopilotOn#" .. icon .. "copilot%#LualineLspBase#"
          end
          return "%#LualineCopilotOff#" .. icon .. "copilot%#LualineLspBase#"
        end,
        separator = { left = "", right = "" },
        color = function()
          local p = palette.get()
          return { fg = p.status_lsp_off, bg = p.status_lsp_bg }
        end,
        cond = function()
          return LazyVim.has("copilot.lua")
        end,
      })

      -- Format chip mirrors the global autoformat toggle: green + (A) when on.
      table.insert(opts.sections.lualine_x, {
        function()
          local fmt_active = vim.g.autoformat == nil or vim.g.autoformat
          return "%#" .. (fmt_active and "LualineFmtOn" or "LualineToolOff") .. "#󰉼 fmt" .. (fmt_active and " (A)" or "") .. "%#LualineLspBase#"
        end,
        separator = { left = "", right = "" },
        color = function()
          local p = palette.get()
          local fmt_fg = p.server_format
          return (vim.g.autoformat == nil or vim.g.autoformat)
            and { fg = fmt_fg, bg = p.status_lsp_bg }
            or  { fg = p.status_lsp_off, bg = p.status_lsp_bg }
        end,
      })

      -- ESLint chip shows the autosave-fix state; hidden when ESLint does not
      -- apply to the current file (not attached).
      table.insert(opts.sections.lualine_x, {
        function()
          local autosave_on = vim.g.eslint_autosave == nil or vim.g.eslint_autosave
          return "%#" .. (autosave_on and "LualineEslintOn" or "LualineToolOff") .. "# eslint" .. (autosave_on and " (A)" or "") .. "%#LualineLspBase#"
        end,
        separator = "",
        cond = function()
          return #vim.lsp.get_clients({ name = "eslint", bufnr = 0 }) > 0
        end,
        color = function()
          local p = palette.get()
          local autosave_on = vim.g.eslint_autosave == nil or vim.g.eslint_autosave
          -- ESLint keeps its identity color; (A) in the text signals autosave.
          local eslint_fg = p.server_eslint
          return autosave_on
            and { fg = eslint_fg, bg = p.status_lsp_bg }
            or  { fg = p.status_lsp_off, bg = p.status_lsp_bg }
        end,
      })
      -- Right edge of the tool pill (fmt is always visible, so the pill never collapses).
      table.insert(opts.sections.lualine_x, chip_cap(cap_r, function() return palette.get().status_lsp_bg end))

      opts.sections.lualine_z = {}
      opts.sections.lualine_y = {}

      -- Wrap a component into a rounded chip with the given background color.
      local function style_chip(component, bg_fn)
        local comp = component
        if type(comp) == "function" then
          comp = { comp }
        end
        if type(comp) == "string" then
          comp = { comp }
        end
        if type(comp) ~= "table" then
          return comp
        end

        local existing_color = comp.color
        comp.separator = ""
        comp.padding = comp.padding or { left = 1, right = 1 }
        comp.color = function()
          local color
          if type(existing_color) == "function" then
            color = existing_color() or {}
          else
            color = existing_color or {}
          end
          color.fg = color.fg or palette.get().status_chip_fg
          color.bg = bg_fn()
          return color
        end

        return comp
      end

      local paths = require("utils.path_display")
      -- The path chip renders this slot; fill_path_slot puts the path in.
      local PATH_SLOT = "\u{E000}path\u{E000}"
      local path_text = ""

      -- Path/breadcrumb components are wrapped into rounded chips and truncated safely.
      opts.sections.lualine_c = opts.sections.lualine_c or {}
      local chip_index = 1
      local styled_c = {}
      for _, comp in ipairs(opts.sections.lualine_c) do
        local head = type(comp) == "table" and comp[1] or comp
        local is_path_like = type(head) == "function" or head == "filename"
        if is_path_like then
          local bg_fn = function()
            local bgs = chip_bgs()
            return bgs[((chip_index - 1) % #bgs) + 1]
          end
          local styled_comp = style_chip(comp, bg_fn)
          if chip_index == 1 then
            styled_comp.padding = { left = 1, right = 0 }
            -- The full path from the folder Neovim was opened in, drawn as a
            -- slot that fill_path_slot below fills with as much as fits.
            styled_comp[1] = function()
              local name = vim.api.nvim_buf_get_name(0)
              path_text = name ~= "" and paths.relative(name) or ""
              return " " .. require("mini.icons").get("file", vim.fs.basename(name)) .. " " .. PATH_SLOT
            end
            local existing_color_fn = styled_comp.color
            styled_comp.color = function()
              local c = type(existing_color_fn) == "function" and existing_color_fn() or {}
              local p = palette.get()
              c.fg = p.status_path_fg
              c.bg = p.status_path_bg
              return c
            end
          end
          if chip_index > 1 then
            local sep_hl = "LualineBreadcrumbSep" .. (((chip_index - 1) % 3) + 1)
            local cap_idx = ((chip_index - 1) % 3) + 1
            styled_comp.padding = { left = 0, right = 0 }
            local original = styled_comp[1]
            if type(original) == "function" then
              styled_comp[1] = function(self)
                local str = (original(self) or ""):gsub("^%s+", ""):gsub("%s+$", "")
                if str == "" then return "" end
                str = str:gsub(" %%#", "%%#" .. sep_hl .. "#> %%#")
                -- Bracket the chip with pre-blended rounded caps (see chip_cap).
                local cap_hl = "%#" .. (rounded() and "LualineChipCap" or "LualineChipBody") .. cap_idx .. "#"
                return cap_hl .. cap_l()
                  .. "%#LualineChipBody" .. cap_idx .. "#" .. str
                  .. cap_hl .. cap_r()
              end
            end
            -- Truncate long breadcrumbs to the window width, keeping highlight codes intact.
            styled_comp.fmt = function(str)
              local max = math.max(0, vim.o.columns - 100)
              local visible = str:gsub("%%#[^#]*#", "")
              if #visible <= max then return str end
              if max < 5 then return "" end
              local out, count, i = {}, 0, 1
              while i <= #str and count < max - 1 do
                if str:sub(i, i) == "%" and str:sub(i + 1, i + 1) == "#" then
                  local j = str:find("#", i + 2)
                  if j then table.insert(out, str:sub(i, j)); i = j + 1
                  else i = i + 1 end
                else
                  local b = str:byte(i)
                  local char_len = (b >= 0xF0 and 4) or (b >= 0xE0 and 3) or (b >= 0xC0 and 2) or 1
                  table.insert(out, str:sub(i, i + char_len - 1)); count = count + 1; i = i + char_len
                end
              end
              return table.concat(out) .. "..."
            end
          end
          if chip_index == 1 then
            -- First chip (file path) is always visible; caps as own components.
            table.insert(styled_c, chip_cap(cap_l, function() return palette.get().status_path_bg end))
            table.insert(styled_c, styled_comp)
            table.insert(styled_c, chip_cap(cap_r, function() return palette.get().status_path_bg end))
          else
            table.insert(styled_c, styled_comp)
          end
          chip_index = chip_index + 1
        else
          table.insert(styled_c, comp)
        end
      end
      opts.sections.lualine_c = styled_c

      -- The path takes the room the other chips leave; a longer one loses its
      -- start (utils/path_display.fit). %= is dropped so it does not pad the measure.
      local function fill_path_slot(stl)
        local i, j = (stl or ""):find(PATH_SLOT, 1, true)
        if not i then return stl end
        local win = vim.api.nvim_get_current_win()
        local width = vim.o.laststatus == 3 and vim.o.columns or vim.api.nvim_win_get_width(win)
        local rest = (stl:sub(1, i - 1) .. stl:sub(j + 1)):gsub("%%=", "")
        local used = vim.api.nvim_eval_statusline(rest, { winid = win, maxwidth = width }).width
        local text = paths.fit(path_text, width - used):gsub("%%", "%%%%")
        return stl:sub(1, i - 1) .. text .. stl:sub(j + 1)
      end
      local lualine = require("lualine")
      local render = lualine.statusline
      lualine.statusline = function(...) return fill_path_slot(render(...)) end

      return opts
    end,
  },
}
