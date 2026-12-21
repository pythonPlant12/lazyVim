-- Logical color groups: the one place that says which highlight groups share
-- a color. A theme (lua/themes/<name>.lua) is a table with one color per logical
-- group; it names no highlight group itself. themes/init.lua loads it.
--
-- Fields of a group:
--   fg, bg, sp : the highlight groups that take the color as that attribute
--   from       : the group whose color applies when the theme sets none
--   langs      : language suffixes every Treesitter member (@...) is also set for
-- A group without a color and without `from` leaves its highlight groups as
-- Neovim or the plugin defines them. A theme blocks `from` with `false`.
-- A group without highlight groups is a color that code reads (the status
-- line, the tab bar) through themes/engine/palette.lua.
local M = {}

-- LSP semantic token groups are also set per language (@lsp.type.function.rust):
-- servers and Neovim define some of these variants themselves.
M.lsp_langs = { "rust", "typescript", "javascript", "python", "vue" }

-- Languages whose keyword captures (@keyword.import.lua, ...) get the keyword color.
local keyword_langs = {
  "lua", "python", "javascript", "javascriptreact", "jsx", "typescript", "typescriptreact", "tsx",
  "rust", "vue", "html", "css", "scss", "jinja", "jinja2", "htmldjango",
}

M.groups = {
  ---------------------------------------------------------------------------
  -- Editor
  ---------------------------------------------------------------------------
  -- Editor background: the text area and window separators. "NONE" in a
  -- transparent theme.
  bg = { bg = { "Normal", "NormalNC", "VertSplit", "WinSeparator" } },
  -- Background of the sign column, of the line number column and of the rows
  -- after the last line. Without one they show the background of their
  -- window, also in a float.
  sign_bg = { from = "bg", bg = { "SignColumn" } },
  line_nr_bg = { bg = { "LineNr" } },
  end_of_buffer_bg = { bg = { "EndOfBuffer" } },
  -- Default text: code without a more specific group.
  fg = { fg = { "Normal" } },
  -- Text of windows without focus.
  fg_inactive = { from = "fg", fg = { "NormalNC" } },
  -- Emphasized text: files open in a buffer (file tree).
  fg_bright = { fg = { "NeoTreeFileNameOpened" } },
  -- Secondary text: line numbers and the sign column.
  muted = { fg = { "LineNr", "SignColumn", "NeoTreeSignColumn" } },
  -- Characters that are not text: listchars, wrap markers, concealed text.
  non_text = { fg = { "NonText", "Conceal", "Whitespace" } },
  -- Unprintable characters and key names in messages.
  special_key = { from = "special", fg = { "SpecialKey" } },
  -- The `~` rows after the last line. The background color hides them.
  end_of_buffer = { from = "non_text", fg = { "EndOfBuffer" } },
  -- Lines between windows.
  split = { fg = { "VertSplit", "WinSeparator" } },
  -- Background of the line with the cursor.
  cursorline_bg = { bg = { "CursorLine", "CursorLineNr" } },
  -- Line number of the line with the cursor.
  cursorline_nr = { from = "fg", fg = { "CursorLineNr" } },
  -- Sign column of the line with the cursor. Unset: no highlight there.
  cursorline_sign_bg = { bg = { "CursorLineSign" } },
  -- Background of 'cursorcolumn'.
  cursor_column_bg = { bg = { "CursorColumn" } },
  -- Background of 'colorcolumn', and the shadow of floating windows.
  column_bg = { bg = { "ColorColumn" } },
  float_shadow_bg = { from = "column_bg", bg = { "FloatShadow", "FloatShadowThrough" } },
  -- Visual selection.
  select_bg = { bg = { "Visual" } },
  -- Visual selection while another program owns the clipboard selection.
  select_inactive_bg = { from = "select_bg", bg = { "VisualNOS" } },
  -- Search matches: background and text.
  search_bg = { bg = { "Search", "Substitute" } },
  search_fg = { from = "fg_bright", fg = { "Search", "Substitute" } },
  -- The match while the search pattern is typed (bold).
  search_typing_bg = { from = "search_bg", bg = { "IncSearch" } },
  search_typing_fg = { from = "search_fg", fg = { "IncSearch" } },
  -- The match the cursor is on (n/N): background and text.
  search_current_bg = { bg = { "CurSearch" } },
  search_current_fg = { fg = { "CurSearch" } },
  -- Word under the cursor and its other occurrences (vim-illuminate), and
  -- matching words such as if/end (vim-matchup).
  ref_bg = { bg = { "IlluminatedWordText", "IlluminatedWordRead", "IlluminatedWordWrite", "MatchWord" } },
  -- References of the symbol under the cursor that the language server reports.
  lsp_ref_bg = { from = "ref_bg", bg = { "LspReferenceText", "LspReferenceRead", "LspReferenceWrite" } },
  -- Matched bracket: text and background. Without the text color the bracket
  -- keeps its own.
  match_paren_fg = { fg = { "MatchParen" } },
  match_paren_bg = { bg = { "MatchParen" } },
  -- Matched quote (autocmds/matchpairs.lua): text and background.
  match_quote_fg = { fg = { "MatchQuote" } },
  match_quote_bg = { bg = { "MatchQuote" } },
  -- Folded lines: background, then the fold column's, then the text of both.
  fold_bg = { bg = { "Folded", "UfoFoldedBg", "UfoFoldedEllipsis" } },
  fold_column_bg = { from = "fold_bg", bg = { "FoldColumn" } },
  fold_fg = { fg = { "Folded", "FoldColumn", "CursorLineFold", "UfoFoldedFg", "UfoFoldedEllipsis" } },
  -- Fold column of the line with the cursor.
  cursorline_fold_bg = { from = "fold_column_bg", bg = { "CursorLineFold" } },
  -- Indent guides, and the guide of the scope the cursor is in.
  indent = { fg = { "SnacksIndent" } },
  indent_scope = { fg = { "SnacksIndentScope" } },
  -- Inline git blame of the current line and LSP inlay hints.
  blame = { fg = { "GitSignsCurrentLineBlame", "LspInlayHint" } },
  -- Inline completion preview (ghost text).
  ghost_text = { from = "blame", fg = { "BlinkCmpGhostText" } },
  -- Sticky context lines at the top of the window (treesitter-context).
  context_bg = {
    bg = {
      "TreesitterContext", "TreesitterContextBottom",
      "TreesitterContextLineNumber", "TreesitterContextLineNumberBottom",
    },
  },
  -- Line numbers of the context lines.
  context_line_nr = {
    from = "float_fg",
    fg = { "TreesitterContextLineNumber", "TreesitterContextLineNumberBottom" },
  },
  -- Window bar (file name above a split): background and text.
  winbar_bg = { bg = { "WinBar", "WinBarNC" } },
  winbar_fg = { fg = { "WinBar", "WinBarNC" } },

  ---------------------------------------------------------------------------
  -- Tab bar (bufferline, plugins/ui/bufferline.lua)
  ---------------------------------------------------------------------------
  -- The bar itself. "NONE" in a transparent theme.
  tab_bg = {},
  -- Text of a buffer that a window shows but that is not the active tab.
  tab_fg = {},
  -- Text of the other tabs, close buttons and marks.
  tab_muted = {},
  -- Separators between tabs.
  tab_border = {},
  -- The active tab: background and text.
  tab_active_bg = {},
  tab_active_fg = {},
  -- Native tab line groups. Bufferline draws the tab bar; plugins use these
  -- groups for badges (the counts of Trouble). Bar background, tab text,
  -- active tab background and text.
  tabline_bg = { bg = { "TabLine", "TabLineFill" } },
  tabline_fg = { from = "muted", fg = { "TabLine", "TabLineFill" } },
  tabline_active_bg = { bg = { "TabLineSel" } },
  tabline_active_fg = { from = "fg_bright", fg = { "TabLineSel" } },

  ---------------------------------------------------------------------------
  -- Status line (lualine, plugins/ui/statusline.lua)
  ---------------------------------------------------------------------------
  -- The bar: background ("NONE" in a transparent theme), text, and the text
  -- of windows without focus.
  statusline_bg = { bg = { "StatusLine", "StatusLineNC" } },
  statusline_fg = { fg = { "StatusLine" } },
  statusline_muted = { fg = { "StatusLineNC" } },
  -- Mode chip by mode: text and background.
  mode_normal_fg = {},
  mode_normal_bg = {},
  mode_insert_fg = {},
  mode_insert_bg = {},
  mode_visual_fg = {},
  mode_visual_bg = {},
  mode_replace_fg = {},
  mode_replace_bg = {},
  mode_command_fg = {},
  mode_command_bg = {},
  -- Mode chip in a special editor state: macro recording, window resize mode,
  -- multiple cursors.
  state_recording_fg = {},
  state_recording_bg = {},
  state_resize_fg = {},
  state_resize_bg = {},
  state_multicursor_fg = {},
  state_multicursor_bg = {},
  -- Git branch chip: text and background.
  status_git_fg = { fg = { "LualineGitBranch" } },
  status_git_bg = { bg = { "LualineGitBranch" } },
  -- File path chip: text and background.
  status_path_fg = {},
  status_path_bg = {},
  -- Breadcrumb chips after the path: the three backgrounds in turn, the text,
  -- the arrow between chips and the separator between sections.
  status_chip_bg_1 = { bg = { "LualineBreadcrumbSep1", "LualineChipBody1" } },
  status_chip_bg_2 = { bg = { "LualineBreadcrumbSep2", "LualineChipBody2", "LualineBreadcrumbStatus" } },
  status_chip_bg_3 = { bg = { "LualineBreadcrumbSep3", "LualineChipBody3" } },
  status_chip_fg = { fg = { "LualineChipBody1", "LualineChipBody2", "LualineChipBody3", "LualineBreadcrumbStatus" } },
  status_chip_arrow = { fg = { "LualineBreadcrumbSep1", "LualineBreadcrumbSep2", "LualineBreadcrumbSep3" } },
  status_chip_sep = {},
  -- Diagnostics pill: background, the cap glyph and the cell behind it, the
  -- surface around the pill, the base text, and the count by severity.
  status_diag_bg = {
    bg = { "DiagPillBase", "DiagPillError", "DiagPillWarn", "DiagPillInfo", "DiagPillHint" },
  },
  status_diag_cap = { fg = { "DiagPillCap" } },
  status_diag_cap_bg = { bg = { "DiagPillCap" } },
  status_diag_container = {},
  status_diag_base = { fg = { "DiagPillBase" } },
  status_diag_error = { fg = { "DiagPillError" } },
  status_diag_warn = { fg = { "DiagPillWarn" } },
  status_diag_info = { fg = { "DiagPillInfo" } },
  status_diag_hint = { fg = { "DiagPillHint" } },
  -- Language server chips: background, the separators, a server without a
  -- color of its own, a tool that is off, and the Copilot spinner.
  status_lsp_bg = {
    bg = {
      "LualineLspBase", "LualineLspFallback", "LualineCopilotOn", "LualineCopilotSpinner",
      "LualineCopilotOff", "LualineFmtOn", "LualineEslintOn", "LualineToolOff",
    },
  },
  status_lsp_base = { fg = { "LualineLspBase" } },
  status_lsp_on = { fg = { "LualineLspFallback" } },
  status_lsp_off = { fg = { "LualineCopilotOff", "LualineToolOff" } },
  status_lsp_spinner = { fg = { "LualineCopilotSpinner" } },
  -- Language servers and tools by name (M.servers lists the names of each).
  server_typescript = { fg = {} },
  server_lua = { from = "server_typescript", fg = {} },
  server_vue = { fg = {} },
  server_bash = { from = "server_vue", fg = {} },
  server_format = { from = "server_vue", fg = { "LualineFmtOn" } },
  server_python = { fg = {} },
  server_json = { fg = {} },
  server_yaml = { from = "server_json", fg = {} },
  server_html = { fg = {} },
  server_emmet = { from = "server_html", fg = {} },
  server_css = { fg = {} },
  server_tailwind = { fg = {} },
  server_docker = { fg = {} },
  server_copilot = { fg = { "LualineCopilotOn" } },
  server_null_ls = { fg = {} },
  server_eslint = { fg = { "LualineEslintOn" } },
  server_ruff = { fg = {} },
  server_ty = { fg = {} },
  server_jinja = { fg = {} },
  server_bacon = { fg = {} },
  server_rust = { fg = {} },
  server_java = { fg = {} },
  server_toml = { fg = {} },
  server_markdown = { fg = {} },

  ---------------------------------------------------------------------------
  -- Cursor
  ---------------------------------------------------------------------------
  -- Cursor block in Normal mode, Insert mode and Replace mode.
  cursor_bg = { bg = { "Cursor" } },
  cursor_insert_bg = { bg = { "CursorInsert" } },
  cursor_replace_bg = { bg = { "CursorReplace" } },
  -- The character under the cursor block.
  cursor_text = { fg = { "Cursor", "CursorInsert", "CursorReplace" } },

  ---------------------------------------------------------------------------
  -- Floating windows, menus and pickers
  ---------------------------------------------------------------------------
  -- Surface of floats and menus: hover docs, completion menu and its docs,
  -- command line popup, which-key, terminals. "NONE" in a transparent theme.
  float_bg = {
    bg = {
      "NormalFloat", "FloatTitle", "FloatFooter", "FloatBorder", "Pmenu", "PmenuBorder",
      "NoicePopup", "NoicePopupmenu", "NoiceCmdlinePopup",
      "NoicePopupBorder", "NoiceCmdlinePopupBorder", "NoiceCmdlinePopupTitle",
      "WhichKey", "WhichKeyNormal", "WhichKeyBorder",
      "BlinkCmpMenu", "BlinkCmpDoc", "BlinkCmpSignatureHelp",
      "BlinkCmpMenuBorder", "BlinkCmpDocBorder", "BlinkCmpDocSeparator", "BlinkCmpSignatureHelpBorder",
      "Terminal", "TreesitterContextSeparator",
    },
  },
  -- Text of floats, menus and pickers.
  float_fg = {
    from = "fg",
    fg = {
      "NormalFloat", "FloatTitle", "FloatFooter", "Pmenu", "DiagnosticFloat",
      "NoicePopup", "NoicePopupmenu", "NoiceCmdlinePopup", "WhichKey", "WhichKeyNormal",
      "BlinkCmpMenu", "BlinkCmpDoc", "BlinkCmpSignatureHelp", "Terminal",
      "SnacksPickerBox", "SnacksPickerInput", "SnacksPickerList", "SnacksPickerPreview", "SnacksPickerTitle",
      "SnacksInputNormal", "SnacksInputTitle",
    },
  },
  -- Border of floats, menus and pickers.
  border = {
    fg = {
      "FloatBorder", "PmenuBorder", "NoicePopupBorder", "NoiceCmdlinePopupBorder", "NoiceCmdlinePopupTitle",
      "WhichKeyBorder", "BlinkCmpMenuBorder", "BlinkCmpDocBorder", "BlinkCmpDocSeparator",
      "BlinkCmpSignatureHelpBorder", "SnacksPickerBorder", "SnacksInputBorder", "TreesitterContextSeparator",
    },
  },
  -- Diagnostic float (the message under the cursor): surface and border.
  diag_float_bg = { from = "float_bg", bg = { "DiagnosticFloat", "DiagnosticFloatBorder" } },
  diag_float_border = { from = "border", fg = { "DiagnosticFloatBorder" } },
  -- Cursor row of menus and lists: completion menu, command line menu, outline.
  list_bg = {
    from = "cursorline_bg",
    bg = { "PmenuSel", "BlinkCmpMenuSelection", "NoicePopupmenuSelected", "AerialLine", "WildMenu" },
  },
  -- Characters of a menu item that match the typed text. Unset: bold only.
  menu_match = { fg = { "PmenuMatch", "BlinkCmpLabelMatch" } },
  -- Scrollbar of the completion menu: track and thumb.
  scrollbar_bg = { bg = { "PmenuSbar" } },
  scrollbar_thumb = { bg = { "PmenuThumb" } },

  -- Picker (Snacks) and input prompt surface.
  picker_bg = {
    from = "float_bg",
    bg = {
      "SnacksPickerBox", "SnacksPickerInput", "SnacksPickerList", "SnacksPickerPreview",
      "SnacksPickerTitle", "SnacksPickerFooter", "SnacksPickerBorder",
      "SnacksInputNormal", "SnacksInputTitle", "SnacksInputBorder",
    },
  },
  -- Picker footer text (the key hints).
  picker_footer = { from = "float_fg", fg = { "SnacksPickerFooter" } },
  -- Picker cursor row: background and text.
  picker_cursor_bg = { from = "list_bg", bg = { "SnacksPickerListCursorLine" } },
  picker_cursor_fg = { fg = { "SnacksPickerListCursorLine" } },
  -- Characters that match the picker query.
  picker_match = { fg = { "SnacksPickerMatch" } },
  -- Background of the search term in grep results.
  picker_search_bg = { bg = { "SnacksPickerSearch" } },
  -- File name and directory part of a picker path.
  picker_file = { fg = { "SnacksPickerFile" } },
  picker_dir = { fg = { "SnacksPickerDir" } },
  -- Line and column number of a picker result.
  picker_row = { fg = { "SnacksPickerRow" } },
  picker_col = { fg = { "SnacksPickerCol" } },
  -- Directory entries in a picker list.
  picker_directory = { fg = { "SnacksPickerDirectory" } },
  -- Picker prompt icon.
  picker_prompt = { fg = { "SnacksPickerPrompt" } },
  -- Separators and comment text in picker rows.
  picker_delim = { fg = { "SnacksPickerDelim" } },
  picker_comment = { from = "picker_delim", fg = { "SnacksPickerComment" } },
  -- Selection mark of picker rows: selected and not selected.
  picker_selected = { fg = { "SnacksPickerSelected" } },
  picker_unselected = { from = "muted", fg = { "SnacksPickerUnselected" } },
  -- Git status of a file in a picker row.
  picker_git_added = { from = "git_add", fg = { "SnacksPickerGitStatusAdded" } },
  picker_git_modified = { from = "git_change", fg = { "SnacksPickerGitStatusModified" } },
  picker_git_deleted = { from = "git_delete", fg = { "SnacksPickerGitStatusDeleted" } },
  picker_git_untracked = { fg = { "SnacksPickerGitStatusUntracked" } },
  -- Diff previews in pickers: added lines, deleted lines, unchanged lines.
  picker_diff_add = {
    from = "diff_add",
    bg = { "SnacksDiffAdd", "SnacksDiffAddLineNr", "SnacksGhDiffAdd", "SnacksGhDiffAddLineNr" },
  },
  picker_diff_delete = {
    from = "diff_delete",
    bg = { "SnacksDiffDelete", "SnacksDiffDeleteLineNr", "SnacksGhDiffDelete", "SnacksGhDiffDeleteLineNr" },
  },
  picker_diff_context = {
    from = "bg",
    bg = { "SnacksDiffContext", "SnacksDiffContextLineNr", "SnacksGhDiffContext", "SnacksGhDiffContextLineNr" },
  },

  ---------------------------------------------------------------------------
  -- File tree (Neo-tree)
  ---------------------------------------------------------------------------
  -- Sidebar surface and base text.
  sidebar_bg = {
    from = "bg",
    bg = { "NeoTreeNormal", "NeoTreeNormalNC", "NeoTreeSignColumn", "NeoTreeEndOfBuffer" },
  },
  sidebar_fg = { from = "fg", fg = { "NeoTreeNormal", "NeoTreeNormalNC" } },
  -- The `~` rows under the tree. The sidebar color hides them.
  sidebar_end_of_buffer = { from = "end_of_buffer", fg = { "NeoTreeEndOfBuffer" } },
  -- File and directory names.
  tree_fg = { from = "sidebar_fg", fg = { "NeoTreeFileName", "NeoTreeDirectoryName" } },
  -- Directory names in listings outside the tree, then the tree's folder icons.
  directory = { from = "fg", fg = { "Directory" } },
  tree_dir_icon = { from = "directory", fg = { "NeoTreeDirectoryIcon" } },
  -- Name of the root directory.
  tree_root = { fg = { "NeoTreeRootName" } },
  -- Indent lines of the tree.
  tree_indent = { from = "split", fg = { "NeoTreeIndentMarker" } },
  -- Cursor row of the tree.
  tree_cursor_bg = { from = "list_bg", bg = { "NeoTreeCursorLine" } },
  -- Git status of tree entries: new, changed, deleted or in conflict, ignored.
  tree_git_added = { fg = { "NeoTreeGitAdded", "NeoTreeGitUntracked", "NeoTreeGitStaged" } },
  tree_git_modified = { fg = { "NeoTreeGitModified", "NeoTreeGitRenamed", "NeoTreeGitUnstaged" } },
  tree_git_deleted = { fg = { "NeoTreeGitDeleted", "NeoTreeGitConflict" } },
  tree_ignored = { from = "muted", fg = { "NeoTreeGitIgnored" } },
  -- Dotfiles and entries hidden by name, when shown.
  tree_hidden = { fg = { "NeoTreeDotfile", "NeoTreeHiddenByName" } },

  ---------------------------------------------------------------------------
  -- Syntax
  ---------------------------------------------------------------------------
  -- Comments.
  comment = { fg = { "Comment", "@comment", "htmlComment", "htmlCommentPart" } },
  -- TODO, NOTE, WARNING and ERROR words in comments. Unset: the diagnostic colors.
  comment_note = { fg = { "@comment.error", "@comment.warning", "@comment.todo", "@comment.note" } },
  -- Strings and characters.
  string = { fg = { "@string", "String", "Character", "@character", "htmlString", "htmlValue" } },
  -- Escape sequences, regular expressions and other special strings.
  string_special = {
    from = "special",
    fg = {
      "SpecialChar", "@string.escape", "@string.regexp", "@string.special",
      "@string.special.symbol", "@string.special.path", "@character.special",
    },
  },
  -- Numbers.
  number = { fg = { "Number", "Float", "@number", "@number.float" } },
  -- true, false.
  boolean = { fg = { "Boolean", "@boolean" } },
  -- HTML entities (&nbsp;).
  special_char = { from = "number", fg = { "htmlSpecialChar" } },
  -- URLs in strings and comments (underlined).
  url = { fg = { "@string.special.url" } },
  -- HTML href and src values.
  html_url = { from = "parameter", fg = { "@string.special.url.html" } },
  -- Keywords: if, for, return, import, async, ...
  keyword = {
    langs = keyword_langs,
    fg = {
      "Statement", "Keyword", "Conditional", "Repeat", "Label", "Exception",
      "@conditional", "@repeat", "@keyword",
      "@keyword.conditional", "@keyword.coroutine", "@keyword.debug", "@keyword.directive",
      "@keyword.directive.define", "@keyword.exception", "@keyword.function", "@keyword.import",
      "@keyword.modifier", "@keyword.operator", "@keyword.repeat", "@keyword.return",
      "@lsp.type.keyword",
    },
  },
  -- Labels (goto targets, loop labels).
  label = { from = "keyword", fg = { "@label" } },
  -- The `?` and `:` of a ternary expression.
  keyword_ternary = { from = "keyword", langs = keyword_langs, fg = { "@keyword.conditional.ternary" } },
  -- Keyword-like words in Vim regex syntax (this, typeof, and/or/not), used
  -- where no Treesitter parser runs. Unset: the syntax file's own links.
  regex_keyword = {
    fg = {
      "javaScriptOperator", "javaScriptIdentifier", "pythonOperator", "luaOperator",
      "typescriptOperator", "typescriptKeywordOp", "typescriptIdentifier",
    },
  },
  -- Function and method definitions.
  ["function"] = {
    fg = {
      "Function", "@function", "@function.method",
      "@lsp.typemod.function.declaration", "@lsp.typemod.method.declaration", "@lsp.typemod.function.async",
    },
  },
  -- Function and method calls.
  function_call = {
    from = "function",
    fg = { "@function.call", "@function.method.call", "@lsp.type.function", "@lsp.type.method" },
  },
  -- Built-in functions and macros (print, require, println!).
  function_builtin = { from = "special", fg = { "@function.builtin", "@function.macro" } },
  -- Special function-like names: constructors called with `new`, JS `require`.
  function_special = {
    fg = {
      "@function.special", "@function.special.typescript", "@function.special.javascript", "@function.special.vue",
    },
  },
  -- Types: classes, structs, enums, interfaces, type aliases, constructors.
  type = {
    fg = {
      "Type", "@type", "@constructor", "@interface",
      "@lsp.type.class", "@lsp.type.enum", "@lsp.type.interface", "@lsp.type.struct",
      "@lsp.type.type", "@lsp.type.typeAlias", "@lsp.typemod.class.callable",
      "@lsp.typemod.interface.declaration", "@lsp.typemod.interface.macro",
      "@lsp.typemod.interface.procMacro", "@lsp.typemod.interface.public",
    },
  },
  -- Built-in types (int, str, string).
  type_builtin = { from = "type", fg = { "@type.builtin" } },
  -- Generic type parameters (T in List<T>).
  type_parameter = { from = "type", fg = { "@lsp.type.typeParameter" } },
  -- The braces of a Lua table (Treesitter captures them as a constructor).
  constructor_lua = { fg = { "@constructor.lua" } },
  -- Namespaces from the language server, and module names from Treesitter.
  namespace = { fg = { "@lsp.type.namespace" } },
  module = { from = "namespace", fg = { "@module" } },
  -- Names without a more specific group (Vim regex syntax), and operators.
  identifier = { from = "fg", fg = { "Identifier" } },
  operator = { from = "fg", fg = { "Operator", "@operator" } },
  -- Variables.
  variable = {
    fg = {
      "@variable", "@lsp.type.variable", "@lsp.typemod.variable.defaultLibrary",
      "@lsp.typemod.variable.declaration", "@lsp.typemod.variable.readonly",
    },
  },
  -- JavaScript and TypeScript variables before the language server answers.
  variable_script = { from = "variable", fg = { "@variable.javascript", "@variable.typescript" } },
  -- self, this, super.
  variable_builtin = {
    fg = { "@variable.builtin", "@variable.builtin.python", "@lsp.typemod.variable.self" },
  },
  -- `self` and `Self` tokens of rust-analyzer. Unset: the Treesitter color shows.
  self_keyword = { fg = { "@lsp.type.selfKeyword", "@lsp.type.selfTypeKeyword" } },
  -- Properties, fields and object keys.
  member = { from = "variable", fg = { "@property", "@variable.member", "@field", "@lsp.type.property" } },
  -- Function parameters.
  parameter = {
    fg = {
      "@variable.parameter", "@parameter", "@lsp.type.parameter",
      "@lsp.typemod.parameter.declaration", "@lsp.typemod.parameter.readonly",
      "@lsp.typemod.variable.parameter", "@lsp.typemod.variable.parameter.readonly",
      "@lsp.typemod.variable.readonly.parameter",
    },
  },
  -- Built-in parameters (Lua `...`).
  parameter_builtin = { from = "parameter", fg = { "@variable.parameter.builtin" } },
  -- Any token the server marks as a parameter, whatever its type. Unset: the
  -- color of the token type.
  parameter_modifier = { fg = { "@lsp.mod.parameter" } },
  -- Constants (UPPER_CASE names).
  constant = { fg = { "Constant", "@constant" } },
  -- Built-in constants (nil, None, null).
  constant_builtin = { from = "special", fg = { "@constant.builtin" } },
  -- Enum members.
  enum_member = { fg = { "@lsp.type.enumMember" } },
  -- Preprocessor directives and macros in Vim regex syntax.
  preproc = { from = "constant", fg = { "PreProc" } },
  -- Decorators and attributes (@decorator, #[derive]).
  decorator = { from = "preproc", fg = { "@attribute", "@lsp.type.decorator" } },
  -- Built-in decorators (@property, @staticmethod) and built-in modules.
  decorator_builtin = { from = "special", fg = { "@attribute.builtin" } },
  module_builtin = { from = "special", fg = { "@module.builtin" } },
  -- Special symbols without a group of their own.
  special = { fg = { "Special" } },
  -- Punctuation: brackets, then delimiters (, ; .), then special marks
  -- (string interpolation braces).
  punctuation_bracket = {
    fg = { "@punctuation.bracket", "@punctuation.bracket.html", "@punctuation.bracket.vue" },
  },
  delimiter = { fg = { "Delimiter" } },
  punctuation_delimiter = { from = "delimiter", fg = { "@punctuation.delimiter" } },
  punctuation_special = { from = "special", fg = { "@punctuation.special", "@punctuation.special.vue" } },
  -- Brackets by nesting depth (rainbow-delimiters).
  rainbow_1 = { from = "fg", fg = { "RainbowDelimiterBlueMuted" } },
  rainbow_2 = { from = "fg", fg = { "RainbowDelimiterGoldMuted" } },
  rainbow_3 = { from = "fg", fg = { "RainbowDelimiterCyanMuted" } },
  rainbow_4 = { from = "fg", fg = { "RainbowDelimiterPurpleMuted" } },
  rainbow_5 = { from = "fg", fg = { "RainbowDelimiterGreenMuted" } },
  rainbow_6 = { from = "fg", fg = { "RainbowDelimiterAmberMuted" } },

  ---------------------------------------------------------------------------
  -- Markup: HTML, Vue and other templates
  ---------------------------------------------------------------------------
  -- Tag names (div, MyComponent).
  tag = {
    fg = {
      "@tag.builtin", "@tag", "@tag.html", "@tag.builtin.html", "@tag.vue", "@tag.builtin.vue",
      "htmlTagN", "htmlTagName", "htmlSpecialTagName", "@constructor.vue", "@lsp.type.component",
    },
  },
  -- The < > / of a tag.
  tag_delimiter = {
    fg = { "@tag.delimiter", "@tag.delimiter.html", "@tag.delimiter.vue", "htmlTag", "htmlEndTag" },
  },
  -- Attribute names (class, :options, @click).
  tag_attribute = {
    fg = { "@tag.attribute", "@tag.attribute.html", "@tag.attribute.vue", "htmlArg" },
  },
  -- The `:` `@` `#` shorthand before a Vue directive.
  directive_prefix = { from = "special", fg = { "@character.special.vue" } },
  -- The argument of a Vue directive (`title` in :title). Unset: the member color.
  directive_argument = { fg = { "@property.vue", "@variable.member.vue" } },
  -- Plain text regions of a Vue template. Unset: no color of their own.
  template_text = { fg = { "@none.vue" } },
  -- Markdown and other prose. Unset: Neovim's defaults stay. Links and their
  -- labels, link targets (underlined), inline code and code blocks, block
  -- quotes, list markers, bold and italic text.
  markup_link = { fg = { "@markup.link", "@markup.link.label" } },
  markup_link_url = { fg = { "@markup.link.url" } },
  markup_raw = { fg = { "@markup.raw" } },
  markup_quote = { fg = { "@markup.quote" } },
  markup_list = { fg = { "@markup.list" } },
  markup_strong = { fg = { "@markup.strong" } },
  markup_italic = { fg = { "@markup.italic" } },

  ---------------------------------------------------------------------------
  -- Diagnostics
  ---------------------------------------------------------------------------
  -- Signs, messages and underlines by severity.
  error = { fg = { "DiagnosticError" }, sp = { "DiagnosticUnderlineError" } },
  warn = { fg = { "DiagnosticWarn" }, sp = { "DiagnosticUnderlineWarn" } },
  info = { fg = { "DiagnosticInfo" }, sp = { "DiagnosticUnderlineInfo" } },
  hint = { fg = { "DiagnosticHint" }, sp = { "DiagnosticUnderlineHint" } },
  -- Inline diagnostic text at the end of a line.
  virtual_error = { from = "error", fg = { "DiagnosticVirtualTextError" } },
  virtual_warn = { from = "warn", fg = { "DiagnosticVirtualTextWarn" } },
  virtual_info = { from = "info", fg = { "DiagnosticVirtualTextInfo" } },
  virtual_hint = { from = "hint", fg = { "DiagnosticVirtualTextHint" } },

  ---------------------------------------------------------------------------
  -- Git and diffs
  ---------------------------------------------------------------------------
  -- Gutter signs: added, changed, deleted lines.
  git_add = { fg = { "GitSignsAdd" } },
  git_change = { fg = { "GitSignsChange" } },
  git_delete = { fg = { "GitSignsDelete" } },
  -- Inline hunk preview: the changed characters, then the whole line.
  git_add_inline_bg = { bg = { "GitSignsAddInline" } },
  git_delete_inline_bg = { bg = { "GitSignsDeleteInline" } },
  git_change_inline_bg = { bg = { "GitSignsChangeInline" } },
  git_add_line_bg = { bg = { "GitSignsAddLnInline" } },
  git_delete_line_bg = { bg = { "GitSignsDeleteLnInline" } },
  git_change_line_bg = { bg = { "GitSignsChangeLnInline" } },
  -- Diff mode lines: added, deleted, changed, and the changed text in a
  -- changed line.
  diff_add = { bg = { "DiffAdd" } },
  diff_delete = { bg = { "DiffDelete" } },
  diff_change = { bg = { "DiffChange" } },
  diff_text = { bg = { "DiffText" } },
  -- Side-by-side diff (features/live_diff.lua): lines only on the old side,
  -- changed lines per side, changed text per side, and the filler rows that
  -- stand for lines of the other side.
  diff_add_old = { from = "diff_add", bg = { "DiffAddOld" } },
  diff_change_old = { from = "diff_change", bg = { "DiffChangeOld" } },
  diff_change_new = { from = "diff_change", bg = { "DiffChangeNew" } },
  diff_text_old = { from = "diff_delete", bg = { "DiffTextOld" } },
  diff_text_new = { from = "diff_add", bg = { "DiffTextNew" } },
  diff_filler = { from = "diff_delete", bg = { "DiffFiller" } },
  -- Inline line diff (keymaps/git.lua): changed text in the old and new line.
  line_diff_old_bg = { bg = { "LineDiffOldText" } },
  line_diff_new_bg = { bg = { "LineDiffNewText" } },

  ---------------------------------------------------------------------------
  -- Completion and symbol kinds (blink.cmp icons, Trouble icons)
  ---------------------------------------------------------------------------
  kind_text = { fg = {} },
  kind_function = { fg = {} },
  kind_constructor = { fg = {} },
  kind_color = { from = "kind_constructor", fg = {} },
  kind_property = { fg = {} },
  kind_variable = { from = "kind_property", fg = {} },
  kind_type = { fg = {} },
  kind_namespace = { fg = {} },
  kind_type_parameter = { from = "kind_namespace", fg = {} },
  kind_number = { fg = {} },
  kind_enum_member = { from = "kind_number", fg = {} },
  kind_null = { from = "kind_number", fg = {} },
  kind_keyword = { fg = {} },
  kind_constant = { from = "kind_keyword", fg = {} },
  kind_reference = { from = "kind_keyword", fg = {} },
  kind_object = { from = "kind_keyword", fg = {} },
  kind_string = { fg = {} },

  ---------------------------------------------------------------------------
  -- Other plugin windows and icons
  ---------------------------------------------------------------------------
  -- Plugin manager window (lazy.nvim): text, background, cursor row.
  lazy_fg = { fg = { "LazyNormal", "LazyCursorLine" } },
  lazy_bg = { bg = { "LazyNormal" } },
  lazy_cursor_bg = { from = "select_bg", bg = { "LazyCursorLine" } },
  -- File type icons of TypeScript, JavaScript and Python files.
  icon_typescript = { fg = { "MiniIconsLanguageTypeScript" } },
  icon_javascript = { fg = { "MiniIconsLanguageJavaScript" } },
  icon_python = { fg = { "MiniIconsLanguagePython" } },
  -- Bookmarks: the sign and the background of a bookmarked line.
  bookmark = { fg = { "BookmarksNvimSign" } },
  bookmark_line_bg = { bg = { "BookmarksNvimLine" } },

  ---------------------------------------------------------------------------
  -- LazyGit (features/lazygit_theme.lua reads these groups)
  ---------------------------------------------------------------------------
  -- Border of the active panel, text, borders of the other panels, selected row.
  lazygit_border = { from = "special", fg = { "LazyGitActiveBorder" } },
  lazygit_text = { from = "fg", fg = { "LazyGitText" } },
  lazygit_inactive_border = { from = "border", fg = { "LazyGitInactiveBorder" } },
  lazygit_selected_bg = { from = "cursorline_bg", bg = { "LazyGitSelectedLine" } },

  ---------------------------------------------------------------------------
  -- Markdown preview in the browser (plugins/editor/markdown.lua writes these
  -- groups into the page CSS as --md-* variables). In a transparent theme
  -- ("NONE") the page takes the background of the Ghostty theme.
  ---------------------------------------------------------------------------
  -- Page background, text, secondary text (block quotes, h6), headings.
  md_bg = { from = "bg" },
  md_fg = { from = "fg" },
  md_muted = { from = "muted" },
  md_heading = { from = "fg_bright" },
  -- Links, rules and table borders, background of code blocks and inline code.
  md_link = { from = "function" },
  md_border = { from = "split" },
  md_code_bg = { from = "cursorline_bg" },
  -- Syntax colors of code blocks.
  md_code_comment = { from = "comment" },
  md_code_keyword = { from = "keyword" },
  md_code_string = { from = "string" },
  md_code_number = { from = "number" },
  md_code_function = { from = "function" },
  md_code_type = { from = "type" },
  md_code_constant = { from = "constant" },
  -- Added and removed lines of diff code blocks.
  md_code_added = { from = "git_add" },
  md_code_deleted = { from = "git_delete" },

  ---------------------------------------------------------------------------
  -- Neovim messages and spelling. Unset: Neovim's defaults stay.
  ---------------------------------------------------------------------------
  -- Success: OK diagnostics and messages, words from another region (spell).
  ok = { fg = { "DiagnosticOk", "OkMsg" }, sp = { "DiagnosticUnderlineOk", "SpellLocal" } },
  -- The mode message (-- INSERT --).
  mode_msg = { from = "ok", fg = { "ModeMsg" } },
  -- Prompts and "more" messages, the current quickfix line, rare words (spell).
  question = { fg = { "MoreMsg", "Question", "QuickFixLine" }, sp = { "SpellRare" } },
  -- Warning messages and words that need a capital (spell).
  warning_msg = { fg = { "WarningMsg" }, sp = { "SpellCap" } },
  -- Error messages, misspelled words, deprecated code.
  error_msg = { fg = { "ErrorMsg" }, sp = { "SpellBad", "DiagnosticDeprecated" } },
  -- Added, changed and removed lines of a patch (diff and commit buffers).
  patch_added = { from = "ok", fg = { "Added", "@diff.plus" } },
  patch_changed = { from = "question", fg = { "Changed", "@diff.delta" } },
  patch_removed = { from = "error_msg", fg = { "Removed", "@diff.minus" } },
  -- Syntax errors in Vim regex syntax: text and background.
  syntax_error_fg = { fg = { "Error" } },
  syntax_error_bg = { bg = { "Error" } },
  -- Titles, headings and TODO words.
  title = { fg = { "Title", "Todo", "@markup.heading" } },

  ---------------------------------------------------------------------------
  -- Notifications (Snacks notifier). Unset: the plugin's defaults stay.
  ---------------------------------------------------------------------------
  -- Toast surface, text, border and footer; then icon and title by level.
  notify_bg = { bg = {} },
  notify_fg = { fg = {} },
  notify_border = { fg = {} },
  notify_footer = { fg = {} },
  notify_error = { fg = {} },
  notify_warn = { fg = {} },
  notify_info = { fg = {} },
  notify_debug = { fg = {} },

  ---------------------------------------------------------------------------
  -- Test runner (Neotest). Unset: the plugin's defaults stay.
  ---------------------------------------------------------------------------
  test_passed = { fg = { "NeotestPassed" } },
  test_failed = { fg = { "NeotestFailed", "NeotestAdapterName", "NeotestTarget" } },
  test_running = { fg = { "NeotestRunning", "NeotestWatching" } },
  test_skipped = { fg = { "NeotestSkipped", "NeotestUnknown", "NeotestExpandMarker" } },
  test_namespace = { fg = { "NeotestNamespace" } },
  test_file = { fg = { "NeotestFile", "NeotestDir" } },
  test_marked = { fg = { "NeotestMarked" } },
  test_indent = { fg = { "NeotestIndent" } },
  test_select = { fg = { "NeotestWinSelect" } },
}

-- Completion and symbol kinds: the kinds each `kind_*` group colors.
local kinds = {
  -- Plain text, files, events, operators, arrays.
  kind_text = { "", "Text", "File", "Event", "Operator", "Array", "Unknown" },
  -- Functions and methods.
  kind_function = { "Method", "Function" },
  -- Constructors, then color values.
  kind_constructor = { "Constructor" },
  kind_color = { "Color" },
  -- Fields and properties, then variables.
  kind_property = { "Field", "Property" },
  kind_variable = { "Variable" },
  -- Classes, interfaces, enums, structs, folders.
  kind_type = { "Class", "Interface", "Enum", "Struct", "Folder" },
  -- Modules, packages, namespaces, units, then type parameters.
  kind_namespace = { "Module", "Package", "Namespace", "Unit" },
  kind_type_parameter = { "TypeParameter" },
  -- Numbers, booleans and values, then enum members, then null.
  kind_number = { "Value", "Number", "Boolean" },
  kind_enum_member = { "EnumMember" },
  kind_null = { "Null" },
  -- Keywords, then constants, then snippets, references and keys, then objects.
  kind_keyword = { "Keyword" },
  kind_constant = { "Constant" },
  kind_reference = { "Snippet", "Reference", "Key" },
  kind_object = { "Object" },
  -- Strings.
  kind_string = { "String" },
}
for name, list in pairs(kinds) do
  for _, kind in ipairs(list) do
    table.insert(M.groups[name].fg, "BlinkCmpKind" .. kind)
    if kind ~= "" then table.insert(M.groups[name].fg, "TroubleIcon" .. kind) end
  end
end

-- Language servers and tools of each `server_*` group. The status line shows a
-- server in the color of its group (highlight group LualineLsp_<name>).
M.servers = {
  server_typescript = { "vtsls", "ts_ls", "tsserver" },
  server_lua = { "lua_ls" },
  server_vue = { "vue_ls", "volar" },
  server_bash = { "bashls" },
  server_format = { "fmt" },
  server_python = { "pyright", "basedpyright", "pylsp" },
  server_json = { "jsonls" },
  server_yaml = { "yamlls" },
  server_html = { "html" },
  server_emmet = { "emmet_ls" },
  server_css = { "cssls" },
  server_tailwind = { "tailwindcss" },
  server_docker = { "dockerls" },
  server_copilot = { "copilot" },
  server_null_ls = { "null-ls" },
  server_eslint = { "eslint" },
  server_ruff = { "ruff", "ruff_lsp" },
  server_ty = { "ty" },
  server_jinja = { "jinja_lsp", "jinja-lsp" },
  server_bacon = { "bacon_ls", "bacon-ls" },
  server_rust = { "rust_analyzer", "rust-analyzer" },
  server_java = { "jdtls" },
  server_toml = { "taplo" },
  server_markdown = { "marksman" },
}
-- The highlight group of a server in the status line.
function M.server_hl(name) return "LualineLsp_" .. name:gsub("[%-%.]", "_") end
for key, names in pairs(M.servers) do
  for _, name in ipairs(names) do
    table.insert(M.groups[key].fg, M.server_hl(name))
    table.insert(M.groups.status_lsp_bg.bg, M.server_hl(name))
  end
end

-- Notifications by level: every part sits on `notify_bg`; the icon and the
-- title have the level color.
for level, name in pairs({ Error = "notify_error", Warn = "notify_warn", Info = "notify_info", Debug = "notify_debug", Trace = "notify_debug" }) do
  for part, key in pairs({ [""] = "notify_fg", Border = "notify_border", Footer = "notify_footer", Title = name, Icon = name }) do
    local group = "SnacksNotifier" .. part .. level
    table.insert(M.groups[key].fg, group)
    table.insert(M.groups.notify_bg.bg, group)
  end
end

-- Captures of the Zed-style queries in queries/*/highlights.scm: `zed_type`,
-- `zed_constant`, `zed_property`, `zed_keyword`, `zed_attribute`, `zed_string`,
-- `zed_variable`, `zed_special`. Unset: these captures color nothing.
for _, name in ipairs({ "type", "constant", "property", "keyword", "attribute", "string", "variable", "special" }) do
  M.groups["zed_" .. name] = { fg = { "@zed." .. name } }
end

-- Indent guides by depth (1-6): `indent_1` ... and `indent_scope_1` ... A theme
-- that sets none of them has one color for every depth.
for i = 1, 6 do
  M.groups["indent_" .. i] = { from = "indent", fg = { "SnacksIndent" .. i } }
  M.groups["indent_scope_" .. i] = { from = "indent_scope", fg = { "SnacksIndentScope" .. i } }
end

-- Font styles. Each family is a set of highlight groups with one style; `on`
-- is the default and a theme switches a family with `styles = { name = bool }`.
-- A style applies only to groups the theme colors.
M.styles = {
  -- Text that is always bold.
  bold = {
    on = true,
    bold = {
      "IncSearch", "MatchWord", "Title", "Todo", "@markup.heading", "@markup.strong", "LazyCursorLine",
      "PmenuMatch", "BlinkCmpLabelMatch",
      "SnacksPickerTitle", "SnacksInputTitle", "SnacksPickerFile", "SnacksPickerMatch",
      "NeotestMarked", "NeotestWinSelect",
    },
  },
  -- Bold active tab of the tab bar (bufferline reads the switch), bold active
  -- tab of the native tab line, and bold window bar.
  tab_bold = { on = true },
  tabline_bold = { on = true, bold = { "TabLineSel" } },
  winbar_bold = { on = true, bold = { "WinBar", "WinBarNC" } },
  -- Bold matched bracket, and bold matched quote.
  match_paren_bold = { on = true, bold = { "MatchParen" } },
  match_quote_bold = { on = true, bold = { "MatchQuote" } },
  -- Bold line number of the cursor line.
  cursorline_nr_bold = { on = true, bold = { "CursorLineNr" } },
  -- Bold file tree: directories, the root, git status and the cursor row.
  tree_bold = {
    on = true,
    bold = {
      "Directory", "NeoTreeDirectoryName", "NeoTreeRootName", "NeoTreeCursorLine",
      "NeoTreeGitAdded", "NeoTreeGitUntracked", "NeoTreeGitStaged", "NeoTreeGitModified",
      "NeoTreeGitRenamed", "NeoTreeGitUnstaged", "NeoTreeGitDeleted", "NeoTreeGitConflict", "NeoTreeGitIgnored",
    },
  },
  -- Bold title, and bold footer, of floating windows.
  float_title_bold = { on = false, bold = { "FloatTitle" } },
  float_footer_bold = { on = false, bold = { "FloatFooter" } },
  -- Underlined URLs and OK diagnostics.
  underline = {
    on = true,
    underline = { "@string.special.url", "@markup.link.url", "DiagnosticUnderlineOk" },
  },
  -- Italic prose.
  italic = { on = true, italic = { "@markup.italic" } },
  -- Curly underline of diagnostics and misspelled words.
  undercurl = {
    on = true,
    undercurl = {
      "DiagnosticUnderlineError", "DiagnosticUnderlineWarn", "DiagnosticUnderlineInfo", "DiagnosticUnderlineHint",
      "SpellBad", "SpellCap", "SpellLocal", "SpellRare",
    },
  },
  -- Deprecated code is struck through.
  strikethrough = { on = true, strikethrough = { "DiagnosticDeprecated" } },
}

-- Highlight groups that always follow another group.
M.links = {
  -- Insert-mode cursor variants and the terminal cursor.
  lCursor = "CursorInsert",
  CursorIM = "CursorInsert",
  TermCursor = "Cursor",
  -- The matching word under the cursor (vim-matchup).
  MatchWordCur = "MatchWord",
  -- Vim regex JavaScript (.vue <script> without a parser) links plain code to
  -- Special and braces to Function; keep them text-colored.
  javaScript = "Identifier",
  javaScriptBraces = "Identifier",
}

local ATTRS = { "fg", "bg", "sp" }
local NO_LANGS = {}

-- Language suffixes a member group is also set for.
function M.langs(entry, group)
  if group:sub(1, 1) ~= "@" then return NO_LANGS end
  return entry.langs or (group:sub(1, 5) == "@lsp." and M.lsp_langs) or NO_LANGS
end
local STYLES = { "bold", "italic", "underline", "undercurl", "strikethrough" }

-- The color of `name` in `colors`: its own, or the one of its `from` chain.
function M.color(colors, name)
  while name do
    local color = colors[name]
    if color ~= nil then return color or nil end
    name = M.groups[name] and M.groups[name].from
  end
end

-- Every color of a theme with the `from` chains resolved.
function M.resolve(colors)
  local out = {}
  for name in pairs(M.groups) do out[name] = M.color(colors, name) end
  return out
end

-- Highlight definitions ({ [group] = spec }) for a theme's colors and styles.
function M.specs(colors, styles)
  local specs = {}
  for name, entry in pairs(M.groups) do
    local color = M.color(colors, name)
    if color then
      for _, attr in ipairs(ATTRS) do
        for _, group in ipairs(entry[attr] or {}) do
          specs[group] = specs[group] or {}
          specs[group][attr] = color
          for _, lang in ipairs(M.langs(entry, group)) do
            local variant = group .. "." .. lang
            specs[variant] = specs[variant] or {}
            specs[variant][attr] = color
          end
        end
      end
    end
  end
  for name, family in pairs(M.styles) do
    if M.style(styles, name) then
      for _, style in ipairs(STYLES) do
        for _, group in ipairs(family[style] or {}) do
          if specs[group] then specs[group][style] = true end
        end
      end
    end
  end
  return specs
end

-- Set the highlight groups; `only` limits it to matching group names.
function M.apply(specs, only)
  for group, spec in pairs(specs) do
    if not only or group:find(only) then vim.api.nvim_set_hl(0, group, spec) end
  end
  if not only then
    for group, target in pairs(M.links) do
      vim.api.nvim_set_hl(0, group, { link = target })
    end
  end
end

-- Whether a style family is on for a theme's `styles`.
function M.style(styles, name)
  if styles and styles[name] ~= nil then return styles[name] end
  return M.styles[name].on
end

-- The theme that M.load() applied last: { name, colors, specs, ... }.
M.active = nil

-- True while the colorscheme in use is the theme M.load() applied.
function M.is_active()
  return M.active ~= nil and M.active.name == vim.g.colors_name
end

-- Set every highlight group of the active theme again: plugins define their
-- groups when they load and would cover the theme's.
function M.reapply()
  if M.is_active() then M.apply(M.active.specs) end
end

-- Apply a theme: the table of lua/themes/<name>.lua (themes/init.lua calls this).
--   name        : colorscheme name
--   background  : "dark" | "light"
--   colors      : { [logical group] = "#rrggbb" | "NONE" }
--   styles      : { [style family] = boolean }, switches of M.styles
--   opaque      : plugin floats (context lines, LazyGit) sit on the float surface
--   block_cursor: a block cursor in every mode, colored by the cursor groups
--   treesitter_only : LSP semantic tokens recolor nothing
--   terminal    : the 16 terminal colors
function M.load(theme)
  if vim.fn.has("termguicolors") == 1 then vim.o.termguicolors = true end
  vim.o.background = theme.background
  vim.cmd("highlight clear")
  vim.g.colors_name = theme.name

  theme.palette = M.resolve(theme.colors)
  theme.specs = M.specs(theme.colors, theme.styles)
  if theme.treesitter_only then
    -- An empty group stops the fallback to its parent, so the token has no color.
    for name in pairs(vim.api.nvim_get_hl(0, {})) do
      if name:sub(1, 5) == "@lsp." then theme.specs[name] = theme.specs[name] or {} end
    end
    for group in pairs(theme.specs) do
      -- Keyword tokens keep the keyword color: Treesitter has the same one.
      if group:sub(1, 5) == "@lsp." and not group:find("^@lsp%.type%.keyword") then theme.specs[group] = {} end
    end
  end
  M.active = theme
  M.apply(theme.specs)

  -- A theme without terminal colors clears the ones of the theme before it.
  for i = 1, 16 do
    vim.g["terminal_color_" .. (i - 1)] = theme.terminal and theme.terminal[i] or nil
  end
end

return M
