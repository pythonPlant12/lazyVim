-- Opaque themes keep plugin floats on solid surfaces: the context lines
-- (treesitter-context) and LazyGit windows get window-local highlights.
local M = {}

-- True for themes whose plugin floats sit on solid surfaces: own themes with
-- `opaque`, and the light Rose Pine of the rose-pine plugin.
function M.is_default_theme()
  local color_groups = require("themes.color_groups")
  if color_groups.is_active() then return color_groups.active.opaque == true end
  return require("themes.overrides.rose-pine-dawn").is_active()
end

-- nvim-treesitter-context opens noautocmd floating windows and maps only
-- NormalFloat by default, so normal window autocommands can miss them.
function M.apply()
  if not M.is_default_theme() then return end
  local function winhl(win, normal, border)
    pcall(function()
      vim.wo[win].winhl = table.concat({
        "Normal:" .. normal, "NormalNC:" .. normal, "NormalFloat:" .. normal,
        "FloatBorder:" .. border, "EndOfBuffer:" .. normal,
      }, ",")
    end)
  end
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local terminal = vim.b[vim.api.nvim_win_get_buf(win)].snacks_terminal
    local cmd = type(terminal) == "table" and terminal.cmd
    if vim.w[win].treesitter_context then
      winhl(win, "TreesitterContext", "TreesitterContextSeparator")
    elseif vim.w[win].treesitter_context_line_number then
      winhl(win, "TreesitterContextLineNumber", "TreesitterContextSeparator")
    elseif (type(cmd) == "table" and cmd[1] == "lazygit") or (type(cmd) == "string" and cmd:find("lazygit", 1, true)) then
      winhl(win, "NormalFloat", "FloatBorder")
    end
  end
end

-- Reapply on startup/theme/window events, not cursor movement, to avoid motion lag.
function M.schedule()
  if not M.is_default_theme() then return end
  M.apply()
  vim.schedule(M.apply)
  vim.defer_fn(M.apply, 20)
  vim.defer_fn(M.apply, 100)
end

return M
