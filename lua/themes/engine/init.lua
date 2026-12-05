-- Theme engine entry point: keeps the highlight groups of the theme in use
-- applied while plugins load and windows open. The groups and their colors are
-- in themes/color_groups.lua and themes/<theme>.lua; this file only wires events.
local transparency = require("themes.engine.transparency")
local opaque = require("themes.engine.opaque")
local palette = require("themes.engine.palette")

-- Plugins define their own groups when they load or attach, some of them a
-- moment later; the theme's groups go on again after each of these delays.
local function apply_all()
  transparency.apply_snacks_backdrop()
  palette.apply()
  for _, delay in ipairs({ 20, 50, 200, 1000 }) do
    vim.defer_fn(palette.apply, delay)
  end
  opaque.schedule()
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("CustomHl", { clear = true }),
  callback = apply_all,
})
apply_all()

-- Diagnostic floats get their own opaque surface colors.
do
  local open_diagnostic_float = vim.diagnostic.open_float
  vim.diagnostic.open_float = function(...)
    local bufnr, win = open_diagnostic_float(...)
    if win and vim.api.nvim_win_is_valid(win) then
      vim.wo[win].winhighlight = "NormalFloat:DiagnosticFloat,FloatBorder:DiagnosticFloatBorder"
    end
    return bufnr, win
  end
end

vim.api.nvim_create_autocmd({ "FileType", "BufEnter", "TermOpen", "LspAttach" }, {
  group = vim.api.nvim_create_augroup("ThemeReapply", { clear = true }),
  callback = apply_all,
})

-- Window events catch context/lazygit floating windows without doing work on every move.
vim.api.nvim_create_autocmd({ "WinEnter", "BufWinEnter" }, {
  group = vim.api.nvim_create_augroup("DefaultOpaqueHl", { clear = true }),
  callback = opaque.schedule,
})

vim.api.nvim_create_autocmd("User", {
  pattern = { "VeryLazy", "LazyLoad" },
  group = vim.api.nvim_create_augroup("DefaultOpaquePluginHl", { clear = true }),
  callback = apply_all,
})

-- Once Snacks loads, wrap its set_hl to inject theme-aware diff colors on defaults.
vim.api.nvim_create_autocmd("User", {
  pattern = "VeryLazy",
  group = vim.api.nvim_create_augroup("SnacksPickerDiffHl", { clear = true }),
  once = true,
  callback = function()
    if Snacks == nil then return end
    local orig_set_hl = Snacks.util.set_hl
    Snacks.util.set_hl = function(groups, opts)
      if opts and opts.default then
        local c = palette.get()
        local overrides = {
          DiffContext       = { bg = c.picker_diff_context },
          DiffContextLineNr = { bg = c.picker_diff_context },
          DiffAdd           = { bg = c.picker_diff_add },
          DiffDelete        = { bg = c.picker_diff_delete },
          DiffAddLineNr     = { bg = c.picker_diff_add },
          DiffDeleteLineNr  = { bg = c.picker_diff_delete },
        }
        for k, v in pairs(overrides) do
          if groups[k] ~= nil then
            groups[k] = v
          end
        end
      end
      orig_set_hl(groups, opts)
    end
  end,
})

-- The lazy.nvim window takes the theme's `lazy_*` colors (themes/color_groups.lua).
vim.api.nvim_create_autocmd("FileType", {
  pattern = "lazy",
  group = vim.api.nvim_create_augroup("LazyHl", { clear = true }),
  callback = function()
    vim.opt_local.winhighlight = "Normal:LazyNormal,CursorLine:LazyCursorLine"
  end,
})

-- grug-far result matches reuse the Search colors of the active theme.
local function apply_grugfar_hl()
  local search = vim.api.nvim_get_hl(0, { name = "Search", link = false })
  vim.api.nvim_set_hl(0, "GrugFarResultsMatch", { bg = search.bg, fg = search.fg, bold = search.bold })
end
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("GrugFarHl", { clear = true }),
  callback = apply_grugfar_hl,
})
apply_grugfar_hl()

-- self/this/super/cls arrive from some servers as plain variables or classes
-- (lua_ls self, Python super, rust-analyzer self in an #[async_trait] body);
-- give them the keyword color like Treesitter's @variable.builtin. In Rust,
-- use the selfKeyword color that `self` has outside the macro.
local self_words = { self = true, this = true, super = true, cls = true }
vim.api.nvim_create_autocmd("LspTokenUpdate", {
  group = vim.api.nvim_create_augroup("SelfKeywordHl", { clear = true }),
  callback = function(args)
    local token = args.data.token
    if token.line ~= token.end_line or token.type == "selfKeyword" then return end
    local line = vim.api.nvim_buf_get_lines(args.buf, token.line, token.line + 1, false)[1] or ""
    if not self_words[line:sub(token.start_col + 1, token.end_col)] then return end
    local group = "@variable.builtin"
    if vim.bo[args.buf].filetype == "rust" and next(vim.api.nvim_get_hl(0, { name = "@lsp.type.selfKeyword", link = false })) then
      group = "@lsp.type.selfKeyword"
    end
    vim.lsp.semantic_tokens.highlight_token(token, args.buf, args.data.client_id, group, { priority = 130 })
  end,
})

-- Vue templates: the server sends every <script> binding (constants, refs,
-- props) as a property, like a real member access. Give the top-level ones
-- (not after a ".") the variable color they have in <script>.
local function in_vue_script(buf, row, col)
  local ok, node = pcall(vim.treesitter.get_node, { bufnr = buf, pos = { row, col }, ignore_injections = true })
  while ok and node do
    if node:type() == "script_element" then return true end
    node = node:parent()
  end
  return false
end
vim.api.nvim_create_autocmd("LspTokenUpdate", {
  group = vim.api.nvim_create_augroup("VueTemplateBindingHl", { clear = true }),
  callback = function(args)
    local token = args.data.token
    if token.type ~= "property" or token.line ~= token.end_line or vim.bo[args.buf].filetype ~= "vue" then return end
    local line = vim.api.nvim_buf_get_lines(args.buf, token.line, token.line + 1, false)[1] or ""
    if line:sub(1, token.start_col):match("%.%s*$") or in_vue_script(args.buf, token.line, token.start_col) then return end
    vim.lsp.semantic_tokens.highlight_token(token, args.buf, args.data.client_id, "@variable", { priority = 130 })
  end,
})
