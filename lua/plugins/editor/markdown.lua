-- markdown-preview.nvim: live browser preview of the current markdown buffer.
return {
  "iamcco/markdown-preview.nvim",
  cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
  ft = { "markdown" },
  build = "bash app/install.sh",
  config = function()
    local palette = require("themes.engine.palette")
    local assets = vim.fn.stdpath("config") .. "/assets"
    local css = vim.fn.stdpath("cache") .. "/markdown-preview.css"
    vim.g.mkdp_markdown_css = css
    vim.g.mkdp_highlight_css = assets .. "/markdown-preview-highlight.css"

    -- The page takes the terminal font (--editor-font) and the md_* color groups of the theme in
    -- use (--md-*). It reads the file on each load, so a reload after a theme change shows the new
    -- colors.
    local function write()
      local ghostty = require("utils.ghostty").settings()
      local fonts = vim.tbl_map(function(font) return ('"%s"'):format(font) end, ghostty.fonts)
      table.insert(fonts, "monospace")
      local colors = palette.get()
      if colors.md_bg == "NONE" then colors = vim.tbl_extend("force", colors, { md_bg = ghostty.backdrop }) end
      local lines = { ":root {", ("  --editor-font: %s;"):format(table.concat(fonts, ", ")) }
      for name, color in pairs(colors) do
        if name:find("^md_") and color ~= "NONE" then
          table.insert(lines, ("  --%s: %s;"):format((name:gsub("_", "-")), color))
        end
      end
      table.insert(lines, "}")
      vim.g.mkdp_theme = vim.o.background
      vim.fn.writefile(vim.list_extend(lines, vim.fn.readfile(assets .. "/markdown-preview.css")), css)
    end
    write()
    vim.api.nvim_create_autocmd("ColorScheme", {
      group = vim.api.nvim_create_augroup("MarkdownPreviewTheme", { clear = true }),
      callback = function() vim.schedule(write) end,
    })

    -- On BufHidden the plugin clears the group of the current buffer, which is
    -- not the hidden buffer during :tabonly (E216). Clear the hidden one.
    vim.cmd([[
      runtime autoload/mkdp/autocmd.vim
      function! mkdp#autocmd#clear_buf() abort
        let l:buf = empty(expand('<abuf>')) ? bufnr('%') : expand('<abuf>')
        silent! execute 'autocmd! MKDP_REFRESH_INIT' . l:buf
      endfunction
    ]])
  end,
  keys = {
    {
      "<leader>sp",
      "<cmd>MarkdownPreviewToggle<cr>",
      desc = "Preview markdown (browser)",
      ft = "markdown",
    },
  },
}
