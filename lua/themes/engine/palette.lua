-- The colors of the theme in use, by logical group (themes/color_groups.lua).
-- Own themes give them. For themes of other plugins (catppuccin, rose-pine)
-- the plugin UI colors come from their standard highlight groups.
local color_groups = require("themes.color_groups")

local M = {}

-- One color attribute of a highlight group as a hex string, or nil.
function M.color_from_hl(group, key)
  local ok, current = pcall(vim.api.nvim_get_hl, 0, { name = group, link = false })
  local value = ok and current and current[key] or nil
  return value and string.format("#%06x", value) or nil
end

-- Move hex color `from` toward hex color `to` by `amount` (0..1).
local function mix(from, to, amount)
  if not (from and to and from:match("^#%x+$") and to:match("^#%x+$")) then return nil end
  local function chan(hex, i) return tonumber(hex:sub(i, i + 1), 16) end
  local function blend(i) return math.floor(chan(from, i) + (chan(to, i) - chan(from, i)) * amount + 0.5) end
  return ("#%02x%02x%02x"):format(blend(2), blend(4), blend(6))
end

-- Plugin UI colors of a theme that is not ours, from its highlight groups.
-- Read once per colorscheme load: M.apply() changes some of the groups read here.
local derived
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("ThemePaletteReset", { clear = true }),
  callback = function() derived = nil end,
})

local function derive()
  if derived then return derived end
  local function color(group, key) return M.color_from_hl(group, key) end
  local fg, bg = color("Normal", "fg"), color("Normal", "bg")
  local muted = color("Comment", "fg") or fg
  local selection = color("Visual", "bg") or bg
  local cursorline = color("CursorLine", "bg") or bg
  local surface = color("StatusLine", "bg") or cursorline
  local diff_add = color("DiffAdd", "bg") or cursorline
  local diff_delete = color("DiffDelete", "bg") or cursorline
  local diff_change = color("DiffChange", "bg") or cursorline
  local error = color("DiagnosticError", "fg") or fg
  local warn = color("DiagnosticWarn", "fg") or fg
  local info = color("DiagnosticInfo", "fg") or fg
  local hint = color("DiagnosticHint", "fg") or muted
  local special = color("Special", "fg") or fg
  local directory = color("Directory", "fg") or fg
  local func = color("Function", "fg") or fg
  local type_fg = color("Type", "fg") or fg
  local string_fg = color("String", "fg") or fg
  local number = color("Number", "fg") or fg
  local constant = color("Constant", "fg") or fg
  local keyword = color("Keyword", "fg")
  local parameter = color("@variable.parameter", "fg") or fg

  local colors = {
    float_bg = bg,
    float_fg = fg,
    border = color("FloatBorder", "fg") or muted,
    picker_diff_context = bg,
    picker_footer = muted,
    select_bg = selection,
    -- The cursor line and every list cursor row take the selection color.
    cursorline_bg = selection,
    cursorline_nr = fg,
    ref_bg = cursorline,
    virtual_error = color("DiagnosticVirtualTextError", "fg") or error,
    virtual_warn = color("DiagnosticVirtualTextWarn", "fg") or warn,
    virtual_info = color("DiagnosticVirtualTextInfo", "fg") or info,
    virtual_hint = color("DiagnosticVirtualTextHint", "fg") or hint,
    diff_add = diff_add,
    diff_delete = diff_delete,
    diff_change = diff_change,
    diff_text = color("DiffText", "bg") or cursorline,
    line_diff_old_bg = mix(diff_delete, fg, 0.1),
    line_diff_new_bg = mix(diff_add, fg, 0.1),
    git_add = string_fg,
    git_change = type_fg,
    git_delete = constant,
    git_add_inline_bg = diff_add,
    git_delete_inline_bg = diff_delete,
    git_change_inline_bg = diff_change,
    git_add_line_bg = diff_add,
    git_delete_line_bg = diff_delete,
    git_change_line_bg = diff_change,
    tree_fg = fg,
    tree_git_added = string_fg,
    tree_git_modified = warn,
    tree_git_deleted = error,
    kind_text = fg,
    kind_function = func,
    kind_constructor = special,
    kind_property = parameter,
    kind_type = type_fg,
    kind_namespace = info,
    kind_number = number,
    kind_keyword = constant,
    kind_string = string_fg,
    picker_cursor_fg = fg,
    picker_file = fg,
    picker_dir = muted,
    picker_match = special,
    picker_row = info,
    picker_col = muted,
    picker_directory = directory,
    picker_prompt = special,
    picker_delim = muted,
    picker_selected = directory,
    picker_unselected = muted,
    picker_git_untracked = info,
    picker_search_bg = color("Search", "bg") or selection,
    indent = color("LineNr", "fg") or muted,
    indent_scope = muted,
    context_bg = cursorline,
    fold_bg = cursorline,
    fold_fg = muted,
    blame = color("GitSignsCurrentLineBlame", "fg") or muted,
    lazygit_border = special,
    keyword = keyword,
    cursor_bg = fg,
    cursor_insert_bg = func,
    cursor_replace_bg = warn,
    cursor_text = bg,
    -- Matched bracket and quote: the accent on a soft tint of itself.
    match_paren_fg = special,
    match_paren_bg = mix(bg, special, 0.4),
    match_quote_fg = string_fg,
    match_quote_bg = mix(bg, string_fg, 0.4),
    lazy_fg = fg,
    lazy_bg = bg,
    icon_typescript = func,
    icon_javascript = type_fg,
    icon_python = info,
    bookmark = special,
    bookmark_line_bg = cursorline,
    -- Tab bar: on the terminal background, the active tab on the selection color.
    tab_bg = "NONE",
    tab_fg = fg,
    tab_muted = muted,
    tab_border = color("WinSeparator", "fg") or muted,
    tab_active_bg = selection,
    tab_active_fg = fg,
    -- Status line: chips in the theme's syntax and diagnostic colors.
    statusline_bg = surface,
    statusline_fg = fg,
    statusline_muted = muted,
    mode_normal_bg = func,
    mode_insert_bg = string_fg,
    mode_visual_bg = keyword or special,
    mode_replace_bg = error,
    mode_command_bg = warn,
    state_recording_bg = error,
    state_resize_bg = warn,
    state_multicursor_bg = info,
    status_git_fg = bg,
    status_git_bg = special,
    status_path_fg = bg,
    status_path_bg = info,
    status_chip_bg_1 = cursorline,
    status_chip_bg_2 = cursorline,
    status_chip_bg_3 = cursorline,
    status_chip_fg = fg,
    status_chip_arrow = fg,
    status_chip_sep = muted,
    status_diag_bg = cursorline,
    status_diag_cap = cursorline,
    status_diag_cap_bg = surface,
    status_diag_container = surface,
    status_diag_base = fg,
    status_diag_error = error,
    status_diag_warn = warn,
    status_diag_info = info,
    status_diag_hint = hint,
    status_lsp_bg = cursorline,
    status_lsp_base = muted,
    status_lsp_on = special,
    status_lsp_off = muted,
    status_lsp_spinner = warn,
    server_typescript = func,
    server_vue = string_fg,
    server_python = number,
    server_json = type_fg,
    server_html = constant,
    server_css = info,
    server_tailwind = info,
    server_docker = info,
    server_copilot = special,
    server_null_ls = info,
    server_eslint = keyword or special,
    server_ruff = warn,
    server_ty = info,
    server_jinja = special,
    server_bacon = error,
    server_rust = constant,
    server_java = constant,
    server_toml = type_fg,
    server_markdown = func,
    -- Markdown preview in the browser.
    md_bg = bg,
    md_fg = fg,
    md_muted = muted,
    md_heading = color("Title", "fg") or fg,
    md_link = func,
    md_border = color("WinSeparator", "fg") or muted,
    md_code_bg = cursorline,
    md_code_comment = muted,
    md_code_keyword = keyword or special,
    md_code_string = string_fg,
    md_code_number = number,
    md_code_function = func,
    md_code_type = type_fg,
    md_code_constant = constant,
    md_code_added = string_fg,
    md_code_deleted = constant,
  }
  for _, name in ipairs({ "normal", "insert", "visual", "replace", "command" }) do
    colors["mode_" .. name .. "_fg"] = bg
  end
  for _, name in ipairs({ "recording", "resize", "multicursor" }) do
    colors["state_" .. name .. "_fg"] = bg
  end
  for i = 1, 6 do colors["rainbow_" .. i] = fg end
  -- LSP semantic tokens take the theme's Treesitter colors, so the two do not
  -- give one token two colors.
  colors.lsp = {
    ["function"] = color("@function", "fg") or func,
    type = color("@type", "fg") or type_fg,
    variable = color("@variable", "fg") or color("Identifier", "fg") or fg,
    member = false,
    type_parameter = false,
  }
  local dawn = require("themes.overrides.rose-pine-dawn")
  derived = dawn.is_active() and vim.tbl_extend("force", colors, dawn.colors) or colors
  return derived
end

-- The colors of the theme in use, with every `from` chain resolved.
function M.get()
  if color_groups.is_active() then return color_groups.active.palette end
  return color_groups.resolve(derive())
end

-- Set the highlight groups of the theme in use from its colors. Plugins define
-- their groups when they load, so this runs again after load events.
function M.apply()
  if color_groups.is_active() then return color_groups.reapply() end
  local colors = derive()
  color_groups.apply(color_groups.specs(colors))
  color_groups.apply(color_groups.specs(colors.lsp), "^@lsp%.")
end

return M
