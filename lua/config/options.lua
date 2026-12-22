-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- Core editing defaults: keep navigation predictable and avoid swapfile clutter.
vim.o.swapfile = false
vim.opt.scrolloff=8 -- keep 8 lines of context above/below the cursor

vim.o.timeoutlen = 500 -- ms to wait for a mapped sequence to complete

-- Cursor / visual behavior
vim.o.smoothscroll = false
vim.o.cursorline = true
-- Per-mode cursor shapes/highlights; last entry disables blinking everywhere
vim.opt.guicursor = table.concat({
  "n-v-c-sm:block-Cursor",
  "i-ci-ve:ver25-CursorInsert",
  "r-cr-o:hor20-CursorReplace",
  "a:blinkwait0-blinkon0-blinkoff0",
}, ",")

-- Windows / UI
vim.o.winborder = "rounded"
vim.o.switchbuf = "useopen" -- reuse an open window when switching to a buffer

-- The cursor reaches one position past the last char in normal mode, so
-- Backspace deletes the last char there.
vim.o.virtualedit = "onemore"

-- LazyVim fills deleted-line gaps in diffs with "╱"; blank it so those lines
-- read as a plain red background instead of white diagonal hatching.
vim.opt.fillchars:append({ diff = " " })

vim.diagnostic.config({ signs = false }) -- no sign-column diagnostic markers

vim.g.root_spec = { "cwd" } -- LazyVim root detection uses cwd only

-- Undercurl
vim.cmd([[let &t_Cs = "\e[4:3m"]])
vim.cmd([[let &t_Ce = "\e[4:0m"]])

-- Command line / popup menu appearance
vim.o.cmdheight = 2
vim.o.pumheight = 20
-- Floats and the popup menu never blend, on transparent themes too: a float
-- with a transparent background still covers the text behind it. This is the
-- only place that sets these options.
vim.o.pumblend = 0
vim.o.winblend = 0

-- Spell: ensure the personal spellfile directory exists before pointing at it
local spell_dir = vim.fn.stdpath("config") .. "/spell"
vim.fn.mkdir(spell_dir, "p")
vim.opt.spellfile = spell_dir .. "/en.utf-8.add"

-- Global toggles consumed by LazyVim/conform/custom ESLint and picker helpers.
vim.g.autoformat = false
vim.g.eslint_autosave = false
vim.g.lazyvim_picker = "snacks"

-- Detect Django/Jinja template HTML so syntax, Treesitter, and LSP attach correctly.
-- Normalize path separators to forward slashes for pattern matching.
local function normalize_template_path(path)
  if not path or path == "" then
    return ""
  end

  return path:gsub("\\", "/")
end

-- Map a Jinja file path to htmldjango (if paired with .html) or plain jinja.
local function jinja_template_filetype(path)
  local normalized = normalize_template_path(path)
  if normalized:match(".*%.html%.j2$") or normalized:match(".*%.html%.jinja$") or normalized:match(".*%.html%.jinja2$") then
    return "htmldjango"
  end

  return "jinja"
end

-- Scan the buffer in chunks for Jinja/Django template delimiters ({%, {{, {#).
local function buffer_has_template_markers(bufnr)
  local line_count = vim.api.nvim_buf_line_count(bufnr)
  local chunk_size = 200

  for start_line = 0, math.max(line_count - 1, 0), chunk_size do
    local end_line = math.min(start_line + chunk_size, line_count)
    local lines = vim.api.nvim_buf_get_lines(bufnr, start_line, end_line, false)
    for _, line in ipairs(lines) do
      if line:find("{%", 1, true) or line:find("{{", 1, true) or line:find("{#", 1, true) then
        return true
      end
    end
  end

  return false
end

-- Register template filetype detection by extension and path/name pattern.
vim.filetype.add({
  extension = {
    pcss = "css",
    j2 = jinja_template_filetype,
    jinja = jinja_template_filetype,
    jinja2 = jinja_template_filetype,
    html = function(path, bufnr)
      local normalized = normalize_template_path(path)
      if normalized:match("/templates/.*%.html$") then
        return "htmldjango"
      end

      if buffer_has_template_markers(bufnr) then
        return "htmldjango"
      end

      return "html"
    end,
  },
  pattern = {
    [".*%.html%.j2$"] = "htmldjango",
    [".*%.html%.jinja$"] = "htmldjango",
    [".*%.html%.jinja2$"] = "htmldjango",
    [".*/templates/.*%.html$"] = "htmldjango",
  },
})

-- Force the correct syntax engine for template filetypes on FileType.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("TemplateSyntax", { clear = true }),
  pattern = { "jinja", "jinja2", "htmldjango" },
  callback = function(ev)
    local ft = vim.bo[ev.buf].filetype
    vim.bo[ev.buf].syntax = ft == "htmldjango" and "htmldjango" or "jinja"
    if ft == "htmldjango" then
      -- After LazyVim started the htmldjango highlighter on this same event.
      vim.schedule(function() require("features.jinja_parser").apply(ev.buf) end)
    end
  end,
})

-- The typescript parser under its own name, for JSDoc types (queries/jsdoc_type).
local typescript_parser = vim.api.nvim_get_runtime_file("parser/typescript.so", false)[1]
if typescript_parser then
  pcall(vim.treesitter.language.add, "jsdoc_type", { path = typescript_parser, symbol_name = "typescript" })
end
