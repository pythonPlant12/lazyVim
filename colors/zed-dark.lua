-- Zed Dark: the "Islands Dark" theme of the Zed editor (~/.config/zed/themes/islands-dark.json),
-- with Zed's rainbow brackets and depth-colored indent guides. Syntax colors follow
-- Zed's own groups (see "Syntax, as Zed colors it" below), not the category split
-- of the other themes.
if vim.fn.has("termguicolors") == 1 then
  vim.o.termguicolors = true
end
vim.o.background = "dark"

local p = {
  bg = "#191a1c", -- editor, gutter, panels
  surface = "#1f2024", -- active line, floats, menus, active tab, status bar
  border = "#2b2d30",
  border_strong = "#43454a", -- invisibles, scrollbar thumb, active indent guide
  element_active = "#383a3f",
  fg = "#bcbec4",
  fg_bright = "#dfe1e5",
  muted = "#6f737a", -- secondary text
  disabled = "#4b5059", -- line numbers, placeholders, ignored files
  line_nr_active = "#a1a3ab",
  cursor = "#ced0d6",
  selection = "#373b39", -- visual selection, matched bracket
  ref = "#242627", -- word-under-cursor matches (#373b39 at 0x60)
  search = "#2d543f", -- search matches, file tree selected row
  list_sel = "#232d2b", -- menu and picker selected row (#2d543f at 0x40 on the surface)
  accent = "#548af7",
  -- Syntax.
  comment = "#7a7e85",
  keyword = "#cf8e6d",
  string = "#7ca686",
  special = "#2aacb8", -- numbers, booleans, escapes, regexes
  constant = "#c77dbb",
  func = "#56a8f5",
  decorator = "#b3ae60",
  type = "#dba39d",
  param = "#dbc4ff",
  namespace = "#16baac",
  -- Status.
  red = "#fa6675",
  yellow = "#f2c55c",
  green = "#7ca686",
  magenta = "#c77dbb",
  hint = "#7a7e85",
}

vim.g.theme_custom_hl = {
  name = "zed-dark",
  border = p.border,
  float_bg = p.surface,
  -- Popovers (completion, docs, hover, which-key, cmdline, pickers) sit on the
  -- surface with the thin border, as in Zed (themes/engine/opaque.lua).
  panel_bg = p.surface,
  picker_bg = p.surface,
  select_bg = p.selection,
  ref_bg = p.ref,
  cursorline_bg = p.surface,
  cursorline_nr = { fg = p.line_nr_active, bold = false },
  list_bg = p.list_sel,
  sidebar_cursor_bg = p.search,
  -- Neovim draws the cursor (features/drawn_cursor.lua): a full-width block in
  -- Zed's cursor color, a darker gray in Insert mode (Zed's comment gray), the character under it
  -- in the background color.
  cursor = { draw = true, normal = p.cursor, insert = p.comment, replace = p.cursor, text = p.bg },
  -- Zed colors from Treesitter alone: LSP semantic tokens recolor nothing where
  -- Treesitter highlights (see the end of this file).
  treesitter_only = true,
  -- Matched bracket: the bracket keeps its color on the selection gray.
  match_paren_hl = { bg = p.selection },
  lazygit_border = p.accent,
  -- LazyGit text near white and readable inactive panel titles, instead of the
  -- editor gray and the faint float border.
  lazygit_text = p.fg_bright,
  lazygit_inactive_border = p.muted,
  -- The LazyGit float is on the surface, which is also the cursorline color, so the
  -- selected row takes the file tree's selected row color.
  lazygit_selected_bg = p.search,
  -- Zed's bracket colors by depth.
  rainbow = { "#0090ff", "#bdee63", "#995ad2", "#ffc53d", "#486fea", "#f76c14" },
  -- Indent guides by depth: Zed's accents at 0x33; the guide of the current scope at 0x66.
  indent_levels = { "#143249", "#452a1b", "#3f2236", "#3a442a", "#30243e", "#473c23" },
  indent_scope_levels = { "#0f4977", "#723a19", "#652950", "#5b6f38", "#482f60", "#755e29" },
  indent_fg = p.border,
  indent_scope_fg = p.border_strong,
  diag_err = p.red,
  diag_warn = p.yellow,
  diag_info = p.accent,
  diag_hint = p.hint,
  -- Diff backgrounds: Zed's created/deleted/modified colors at 0x20, changed text at 0x40.
  -- As in Zed's split diff, the old side is red, the new side green, and the
  -- other side of an added or deleted line is blank (features/live_diff.lua).
  diff_add = "#252b29",
  diff_del = "#352427",
  diff_change = "#342f24",
  diff_text = "#4f452c",
  diff_add_old = "#352427",
  diff_change_old = "#352427",
  diff_change_new = "#252b29",
  diff_text_old = "#512d32",
  diff_text_new = "#323d37",
  diff_filler = p.bg,
  diff_context = p.bg,
  gadd_inline = "#3e4f44",
  gdel_inline = "#6e373e",
  gchg_inline = "#6b5a34",
  gadd_ln = "#252b29",
  gdel_ln = "#352427",
  gchg_ln = "#342f24",
  neotree_added = p.green,
  neotree_mod = p.yellow,
  neotree_red = p.red,
  neotree_cursor_fg = p.fg,
  neotree_cursor_line_fg = p.fg,
  neotree_fg = p.fg,
  neotree_active_indent = p.border_strong,
  neotree_bold = false,
  param = p.param,
  vbuiltin = p.keyword,
  ctor = p.type,
  blue = p.func,
  pink = p.constant,
  rose = p.red,
  yellow = p.yellow,
  purple = p.param,
  cyan = p.namespace,
  peach = p.keyword,
  green = p.green,
  text = p.fg,
  muted_text = p.muted,
  kind_function = p.func,
  kind_type = p.type,
  kind_variable = p.fg,
  kind_property = p.fg,
  kind_constant = p.constant,
  kind_keyword = p.keyword,
  kind_string = p.string,
  kind_number = p.special,
  kind_namespace = p.namespace,
  snacks_line_fg = p.fg,
  snacks_file = p.fg,
  snacks_dir = p.muted,
  snacks_match = p.accent,
  snacks_row = p.special,
  snacks_col = p.muted,
  snacks_directory = p.fg,
  snacks_prompt = p.accent,
  snacks_delim = p.disabled,
  snacks_selected = p.accent,
  snacks_unselected = p.muted,
  snacks_comment = p.comment,
  snacks_search_bg = p.search,
  context_bg = p.surface,
  treesitter_context_bg = p.surface,
  context_opaque = true,
  fold_bg = p.surface,
  fold_fg = p.comment,
  blame_fg = p.hint, -- git blame and inlay hints
  ghost_fg = p.hint,
  statusline = {
    surface = p.surface, fg = p.fg, muted = p.muted,
    -- Flat, as Zed's breadcrumb bar: plain text on the surface, no chips.
    mode = {
      normal  = { fg = p.fg, bg = p.surface },
      insert  = { fg = p.fg, bg = p.surface },
      visual  = { fg = p.fg, bg = p.surface },
      replace = { fg = p.fg, bg = p.surface },
      command = { fg = p.fg, bg = p.surface },
    },
    git  = { bg = p.surface, fg = p.muted, green = p.green, yellow = p.yellow, peach = p.keyword, red = p.red },
    diag = { cap = p.surface, cap_bg = p.surface, bg = p.surface, base = p.muted, error = p.red, warn = p.yellow, info = p.accent, hint = p.hint, container = p.surface },
    lsp  = { bg = p.surface, base = p.muted, on = p.muted, spinner = p.yellow, green = p.green, yellow = p.yellow, off = p.disabled,
      servers = {
        vtsls = p.func, ts_ls = p.func, tsserver = p.func, lua_ls = p.func,
        vue_ls = p.green, volar = p.green, bashls = p.green,
        tailwindcss = p.namespace, cssls = p.namespace, dockerls = p.namespace,
        pyright = p.special, basedpyright = p.special, pylsp = p.special,
        jsonls = p.yellow, yamlls = p.yellow, html = p.keyword, emmet_ls = p.keyword,
        copilot = p.param, ["null-ls"] = p.special,
        eslint = p.constant, ruff = p.yellow, ruff_lsp = p.yellow, ty = p.special,
        jinja_lsp = p.keyword, ["jinja-lsp"] = p.keyword,
        rust_analyzer = p.keyword, ["rust-analyzer"] = p.keyword,
        bacon_ls = p.red, ["bacon-ls"] = p.red, jdtls = p.keyword,
        taplo = p.yellow, marksman = p.accent, fmt = p.green,
      } },
    chips = { bgs = { p.surface, p.surface, p.surface }, fg = p.muted, arrow = p.disabled, sep = p.disabled },
    -- The file path as Zed's breadcrumb: muted text.
    path = { fg = p.muted, bg = p.surface },
  },
  -- Zed's tab bar: muted tabs on the bar, the active tab on the surface, not bold.
  tabline = { fg = p.muted, muted = p.muted, border = p.border, active_bg = p.surface, active_fg = p.fg, bg = p.bg, bold = false },
}

vim.cmd("highlight clear")
vim.g.colors_name = "zed-dark"

local hl = vim.api.nvim_set_hl

-- Editor surfaces.
hl(0, "Normal",       { fg = p.fg, bg = p.bg })
hl(0, "NormalNC",     { fg = p.fg, bg = p.bg })
hl(0, "NormalFloat",  { fg = p.fg, bg = p.surface })
hl(0, "FloatBorder",  { fg = p.border, bg = p.surface })
hl(0, "FloatTitle",   { fg = p.fg, bg = p.surface, bold = true })
hl(0, "FloatFooter",  { fg = p.muted, bg = p.surface })
hl(0, "Cursor",       { fg = p.bg, bg = p.cursor })
hl(0, "CursorInsert", { fg = p.bg, bg = p.cursor })
hl(0, "CursorReplace", { fg = p.bg, bg = p.cursor })
hl(0, "lCursor",      { link = "CursorInsert" })
hl(0, "CursorIM",     { link = "CursorInsert" })
hl(0, "TermCursor",   { link = "Cursor" })
hl(0, "CursorLine",   { bg = p.surface })
hl(0, "CursorColumn", { bg = p.surface })
hl(0, "ColorColumn",  { bg = p.surface })
-- Gutter groups have no background, so floats keep their own surface.
hl(0, "CursorLineNr", { fg = p.line_nr_active, bg = p.surface })
hl(0, "CursorLineSign", { bg = p.surface })
hl(0, "CursorLineFold", { fg = p.comment, bg = p.surface })
hl(0, "LineNr",       { fg = p.disabled })
hl(0, "SignColumn",   { fg = p.disabled })
hl(0, "FoldColumn",   { fg = p.comment })
hl(0, "Folded",       { fg = p.comment, bg = p.surface })
hl(0, "VertSplit",    { fg = p.border, bg = p.bg })
hl(0, "WinSeparator", { fg = p.border, bg = p.bg })
hl(0, "EndOfBuffer",  { fg = p.bg, bg = p.bg })
hl(0, "NonText",      { fg = p.border_strong })
hl(0, "Whitespace",   { fg = p.border_strong })
hl(0, "SpecialKey",   { fg = p.border_strong })
hl(0, "Conceal",      { fg = p.muted })
hl(0, "Directory",    { fg = p.fg })
hl(0, "Title",        { fg = p.fg_bright, bold = true })

hl(0, "Pmenu",        { fg = p.fg, bg = p.surface })
hl(0, "PmenuSel",     { bg = p.list_sel })
hl(0, "PmenuSbar",    { bg = p.surface })
hl(0, "PmenuThumb",   { bg = p.border_strong })
hl(0, "PmenuBorder",  { fg = p.border, bg = p.surface })
hl(0, "PmenuMatch",   { fg = p.accent, bold = true })
hl(0, "BlinkCmpLabelMatch", { fg = p.accent, bold = true })
hl(0, "QuickFixLine", { bg = p.list_sel })
hl(0, "WildMenu",     { bg = p.list_sel })

hl(0, "Visual",       { bg = p.selection })
hl(0, "VisualNOS",    { bg = p.selection })
hl(0, "Search",       { bg = p.search })
hl(0, "Substitute",   { bg = p.search })
-- The current match: dark text on amber, as in the other themes; bold only while typing.
hl(0, "CurSearch",    { fg = p.bg, bg = p.yellow })
hl(0, "IncSearch",    { fg = p.bg, bg = p.yellow, bold = true })
hl(0, "MatchParen",   { bg = p.selection })

hl(0, "StatusLine",   { fg = p.fg, bg = p.surface })
hl(0, "StatusLineNC", { fg = p.muted, bg = p.surface })
hl(0, "TabLine",      { fg = p.muted, bg = p.bg })
hl(0, "TabLineSel",   { fg = p.fg, bg = p.surface })
hl(0, "TabLineFill",  { fg = p.muted, bg = p.bg })

hl(0, "ModeMsg",      { fg = p.fg })
hl(0, "MoreMsg",      { fg = p.green })
hl(0, "Question",     { fg = p.accent })
hl(0, "ErrorMsg",     { fg = p.red })
hl(0, "WarningMsg",   { fg = p.yellow })

-- Base syntax groups (vim regex syntax and the fallback for Treesitter groups).
hl(0, "Comment",     { fg = p.comment, italic = false })
hl(0, "String",      { fg = p.string })
hl(0, "Character",   { fg = p.string })
hl(0, "Number",      { fg = p.special })
hl(0, "Float",       { fg = p.special })
hl(0, "Boolean",     { fg = p.special })
hl(0, "Constant",    { fg = p.constant })
hl(0, "Identifier",  { fg = p.fg })
hl(0, "Function",    { fg = p.func })
hl(0, "Statement",   { fg = p.keyword })
hl(0, "Keyword",     { fg = p.keyword })
hl(0, "Conditional", { fg = p.keyword })
hl(0, "Repeat",      { fg = p.keyword })
hl(0, "Label",       { fg = p.accent })
hl(0, "Exception",   { fg = p.keyword })
hl(0, "Operator",    { fg = p.fg })
hl(0, "Type",        { fg = p.type })
hl(0, "StorageClass", { fg = p.keyword })
hl(0, "Structure",   { fg = p.type })
hl(0, "PreProc",     { fg = p.decorator })
hl(0, "Special",     { fg = p.special })
hl(0, "SpecialChar", { fg = p.special })
hl(0, "Delimiter",   { fg = p.fg })
hl(0, "Tag",         { fg = p.func })
hl(0, "Underlined",  { underline = true })
hl(0, "Error",       { fg = p.red })
hl(0, "Todo",        { fg = p.yellow, bold = true })
hl(0, "OkMsg",       { fg = p.green })

-- Diff and git file markers (diff/gitcommit buffers, plugin views).
for _, g in ipairs({ "Added", "@diff.plus" }) do hl(0, g, { fg = p.green }) end
for _, g in ipairs({ "Changed", "@diff.delta" }) do hl(0, g, { fg = p.yellow }) end
for _, g in ipairs({ "Removed", "@diff.minus" }) do hl(0, g, { fg = p.red }) end

-- Spelling and deprecated code: undercurls in the diagnostic colors.
hl(0, "SpellBad",   { undercurl = true, sp = p.red })
hl(0, "SpellCap",   { undercurl = true, sp = p.yellow })
hl(0, "SpellLocal", { undercurl = true, sp = p.accent })
hl(0, "SpellRare",  { undercurl = true, sp = p.hint })
hl(0, "DiagnosticDeprecated",  { strikethrough = true, sp = p.hint })
hl(0, "DiagnosticUnderlineOk", { undercurl = true, sp = p.green })

-- Window bar (file name of split windows), as Zed's breadcrumb toolbar.
hl(0, "WinBar",   { fg = p.muted, bg = p.surface })
hl(0, "WinBarNC", { fg = p.muted, bg = p.surface })

-- Syntax, as Zed colors it. Zed colors from Treesitter alone (no LSP semantic
-- tokens, see the end of this file) and looks a capture up in its theme by the longest defined prefix, so
-- `variable.parameter` takes the `variable` color. `zed` is the `syntax` block
-- of ~/.config/zed/themes/islands-dark.json.
local zed = {
  ["attribute"] = p.decorator,
  ["boolean"] = p.special,
  ["comment"] = p.comment,
  ["comment.doc"] = p.comment,
  ["constant"] = p.constant,
  ["constructor"] = p.type,
  ["emphasis"] = p.fg,
  ["emphasis.strong"] = { fg = p.fg, bold = true },
  ["function"] = p.func,
  ["function.decorator"] = p.decorator,
  ["keyword"] = p.keyword,
  ["label"] = p.accent,
  ["link_text"] = p.string,
  ["link_uri"] = { fg = p.accent, underline = true },
  ["number"] = p.special,
  ["operator"] = p.fg,
  ["property"] = p.constant,
  ["punctuation"] = p.fg,
  ["string"] = p.string,
  ["string.escape"] = p.special,
  ["string.regex"] = p.special,
  ["string.special"] = p.special,
  ["tag"] = p.func,
  ["tag.attribute"] = p.decorator,
  ["text.literal"] = p.string,
  ["title"] = { fg = p.fg_bright, bold = true },
  ["type"] = p.type,
  ["type.builtin"] = p.keyword,
  ["variable"] = p.fg,
  ["variable.special"] = p.param,
}

-- Neovim Treesitter captures whose Zed capture has another name (Zed's
-- queries: self/this are `variable.special`, fields `property`, `null` a
-- `constant`, Rust paths plain identifiers, `<` `>` of tags brackets).
local as_zed = {
  ["variable.builtin"] = "variable.special",
  ["variable.member"] = "property",
  ["constant.builtin"] = "constant",
  ["constant.macro"] = "constant",
  ["module"] = "variable",
  ["module.builtin"] = "variable",
  ["character"] = "string",
  ["character.special"] = "string.special",
  ["string.regexp"] = "string.regex",
  ["string.documentation"] = "string",
  ["string.special.url"] = "link_uri",
  ["comment.documentation"] = "comment.doc",
  ["keyword.conditional.ternary"] = "operator",
  ["tag.builtin"] = "tag",
  ["tag.delimiter"] = "punctuation",
  ["markup.heading"] = "title",
  ["markup.strong"] = "emphasis.strong",
  ["markup.italic"] = "emphasis",
  ["markup.link"] = "link_text",
  ["markup.link.label"] = "link_text",
  ["markup.link.url"] = "link_uri",
  ["markup.raw"] = "text.literal",
  ["markup.quote"] = "comment",
  ["markup.list"] = "punctuation",
}

-- The Zed color of a capture: its longest prefix that the theme defines.
local function zed_color(name)
  name = as_zed[name] or name
  while name do
    if zed[name] then return zed[name] end
    name = name:match("^(.*)%.[^.]+$")
  end
end

-- Every capture Neovim's Treesitter queries use (nvim-treesitter CONTRIBUTING.md).
local captures = {
  "variable", "variable.builtin", "variable.parameter", "variable.parameter.builtin", "variable.member",
  "constant", "constant.builtin", "constant.macro", "module", "module.builtin", "label",
  "string", "string.documentation", "string.regexp", "string.escape", "string.special",
  "string.special.symbol", "string.special.path", "string.special.url", "character", "character.special",
  "boolean", "number", "number.float",
  "type", "type.builtin", "type.definition", "attribute", "attribute.builtin", "property",
  "function", "function.builtin", "function.call", "function.macro", "function.method", "function.method.call",
  "constructor", "operator",
  "keyword", "keyword.coroutine", "keyword.function", "keyword.operator", "keyword.import", "keyword.type",
  "keyword.modifier", "keyword.repeat", "keyword.return", "keyword.debug", "keyword.exception",
  "keyword.conditional", "keyword.conditional.ternary", "keyword.directive", "keyword.directive.define",
  "punctuation.delimiter", "punctuation.bracket", "punctuation.special",
  "comment", "comment.documentation", "comment.error", "comment.warning", "comment.todo", "comment.note",
  "markup.strong", "markup.italic", "markup.strikethrough", "markup.underline", "markup.heading",
  "markup.heading.1", "markup.heading.2", "markup.heading.3", "markup.heading.4", "markup.heading.5", "markup.heading.6",
  "markup.quote", "markup.math", "markup.link", "markup.link.label", "markup.link.url", "markup.raw",
  "markup.raw.block", "markup.list", "markup.list.checked", "markup.list.unchecked",
  "tag", "tag.builtin", "tag.attribute", "tag.delimiter",
}
for _, name in ipairs(captures) do
  local color = zed_color(name)
  if color then
    local spec = type(color) == "table" and vim.deepcopy(color) or { fg = color }
    if name:match("^markup%.italic") then spec.italic = true end
    hl(0, "@" .. name, spec)
  end
end

-- Language differences between Neovim's and Zed's queries.
-- Lua: @constructor is the braces of a table.
hl(0, "@constructor.lua", { fg = p.fg })

-- Captures that only this theme colors (queries/*/highlights.scm): Zed's query
-- rules that Neovim's queries do not have. Other themes leave @zed.* undefined,
-- so these captures change nothing there.
hl(0, "@zed.type", { fg = p.type })
hl(0, "@zed.constant", { fg = p.constant })
hl(0, "@zed.property", { fg = p.constant })
hl(0, "@zed.keyword", { fg = p.keyword })
hl(0, "@zed.attribute", { fg = p.decorator })
hl(0, "@zed.string", { fg = p.string })
hl(0, "@zed.variable", { fg = p.fg })
hl(0, "@zed.special", { fg = p.special })

-- Keyword-like words (this, typeof, instanceof, self, and/or/not, ...) in vim
-- regex syntax, used where no Treesitter parser runs (e.g. <script> in .vue).
for _, g in ipairs({ "javaScriptOperator", "javaScriptIdentifier", "pythonOperator", "luaOperator",
  "typescriptOperator", "typescriptKeywordOp", "typescriptIdentifier" }) do
  hl(0, g, { fg = p.keyword })
end

-- Template tags (HTML/Vue) in the vim regex html* groups (used when no
-- Treesitter parser is active): tag names blue, attributes gold, `<` `>` text.
for _, g in ipairs({ "htmlTagN", "htmlTagName", "htmlSpecialTagName", "@constructor.vue" }) do
  hl(0, g, { fg = p.func })
end
-- Vue directives (:title, @click, v-if) are attributes: the `:` `@` `#`, the
-- directive name and its argument all take the attribute color.
for _, g in ipairs({ "@keyword.directive.vue", "@keyword.modifier.vue", "@character.special.vue", "@property.vue",
  "@variable.member.vue" }) do
  hl(0, g, { fg = p.decorator })
end
for _, g in ipairs({ "htmlTag", "htmlEndTag" }) do hl(0, g, { fg = p.fg }) end
hl(0, "htmlArg",    { fg = p.decorator })
hl(0, "htmlString", { fg = p.string })
hl(0, "htmlValue",  { fg = p.string })
hl(0, "@none.vue",  { fg = p.fg })

-- Notifications (Snacks notifier), as Zed's toasts: the surface, the thin
-- border and plain text; only the icon has the level color. The compact style
-- draws the icon and the title in one group, so the title has it too.
local levels = { Error = p.red, Warn = p.yellow, Info = p.accent, Debug = p.muted, Trace = p.muted }
for level, color in pairs(levels) do
  hl(0, "SnacksNotifier" .. level,       { fg = p.fg, bg = p.surface })
  hl(0, "SnacksNotifierBorder" .. level, { fg = p.border, bg = p.surface })
  hl(0, "SnacksNotifierTitle" .. level,  { fg = color, bg = p.surface })
  hl(0, "SnacksNotifierFooter" .. level, { fg = p.muted, bg = p.surface })
  hl(0, "SnacksNotifierIcon" .. level,   { fg = color, bg = p.surface })
end
hl(0, "SnacksNotifierHistory",         { fg = p.fg, bg = p.surface })
hl(0, "SnacksNotifierHistoryTitle",    { fg = p.fg, bold = true })
hl(0, "SnacksNotifierHistoryDateTime", { fg = p.muted })
hl(0, "NoiceMini",                     { fg = p.muted, bg = p.bg })

-- Diagnostics.
hl(0, "DiagnosticError", { fg = p.red })
hl(0, "DiagnosticWarn",  { fg = p.yellow })
hl(0, "DiagnosticInfo",  { fg = p.accent })
hl(0, "DiagnosticHint",  { fg = p.hint })
hl(0, "DiagnosticOk",    { fg = p.green })
hl(0, "DiagnosticUnderlineError", { undercurl = true, sp = p.red })
hl(0, "DiagnosticUnderlineWarn",  { undercurl = true, sp = p.yellow })
hl(0, "DiagnosticUnderlineInfo",  { undercurl = true, sp = p.accent })
hl(0, "DiagnosticUnderlineHint",  { undercurl = true, sp = p.hint })

-- Neo-tree, as Zed's project panel: muted entries, git colors, regular weight.
hl(0, "NeoTreeNormal",          { fg = p.muted, bg = p.bg })
hl(0, "NeoTreeNormalNC",        { fg = p.muted, bg = p.bg })
hl(0, "NeoTreeSignColumn",      { fg = p.disabled, bg = p.bg })
hl(0, "NeoTreeEndOfBuffer",     { fg = p.bg, bg = p.bg })
hl(0, "NeoTreeWinSeparator",    { fg = p.border, bg = p.bg })
hl(0, "NeoTreeRootName",        { fg = p.fg })
hl(0, "NeoTreeDirectoryName",   { fg = p.muted })
hl(0, "NeoTreeDirectoryIcon",   { fg = p.muted })
hl(0, "NeoTreeFileName",        { fg = p.muted })
hl(0, "NeoTreeFileNameOpened",  { fg = p.fg })
hl(0, "NeoTreeIndentMarker",    { fg = p.border })
hl(0, "NeoTreeDotfile",         { fg = p.disabled })
hl(0, "NeoTreeHiddenByName",    { fg = p.disabled })
hl(0, "NeoTreeGitIgnored",      { fg = p.disabled })
hl(0, "NvimTreeFolderName",       { fg = p.muted })
hl(0, "NvimTreeFolderIcon",       { fg = p.muted })
hl(0, "NvimTreeOpenedFolderName", { fg = p.fg })

-- Terminal colors from Zed's terminal palette.
local ansi = {
  "#191a1c", "#fa6675", "#7ca686", "#f2c55c", "#548af7", "#c77dbb", "#16baac", "#bcbec4",
  "#43454a", "#ff8f9b", "#9ec4a8", "#f5d47d", "#7aaeff", "#d89fd0", "#4cd4c8", "#dfe1e5",
}
for i, color in ipairs(ansi) do
  vim.g["terminal_color_" .. (i - 1)] = color
end

-- LSP semantic tokens: Zed colors from Treesitter alone, so the @lsp groups are
-- empty and recolor nothing.
for name in pairs(vim.api.nvim_get_hl(0, {})) do
  if name:sub(1, 5) == "@lsp." then hl(0, name, {}) end
end
