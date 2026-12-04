---@diagnostic disable: undefined-global

-- bookmarks.nvim: persistent, named line bookmarks with a Telescope picker and repo-scoped deletion helpers.

local function current_git_root()
  -- Repository scope lets destructive bookmark actions avoid unrelated projects.
  local path = vim.api.nvim_buf_get_name(0)
  local start_dir = path ~= "" and vim.fn.fnamemodify(path, ":p:h") or vim.fn.getcwd()
  local root = vim.fn.systemlist({ "git", "-C", start_dir, "rev-parse", "--show-toplevel" })[1]

  if vim.v.shell_error ~= 0 or not root or root == "" then
    return nil
  end

  return vim.fs.normalize(vim.fn.fnamemodify(root, ":p"))
end

local function path_in_root(path, root)
  -- True when `path` resolves to `root` itself or lives beneath it.
  if type(path) ~= "string" or path == "" then
    return false
  end

  local normalized_path = vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
  local root_prefix = root:sub(-1) == "/" and root or (root .. "/")

  return normalized_path == root or normalized_path:sub(1, #root_prefix) == root_prefix
end

local function delete_repo_bookmarks()
  -- Bulk-delete only bookmarks whose file path belongs to the current git root.
  local root = current_git_root()
  if not root then
    vim.notify("Not inside a git repository", vim.log.levels.WARN, { title = "Bookmarks" })
    return
  end

  local repo = require("bookmarks.domain.repo")
  local sign = require("bookmarks.sign")
  local tree = require("bookmarks.tree")

  local deleted = 0
  for _, bookmark in ipairs(repo.get_all_bookmarks()) do
    if bookmark.location and path_in_root(bookmark.location.path, root) then
      repo.delete_node(bookmark.id)
      deleted = deleted + 1
    end
  end

  sign.safe_refresh_signs()
  pcall(tree.refresh)

  local name = vim.fn.fnamemodify(root, ":t")
  local message = deleted == 1 and "Deleted 1 bookmark for " .. name
    or "Deleted " .. tostring(deleted) .. " bookmarks for " .. name
  vim.notify(message, vim.log.levels.INFO, { title = "Bookmarks" })
end

return {
  {
    "LintaoAmons/bookmarks.nvim",
    tag = "3.2.0",
    event = "VeryLazy",
    dependencies = {
      "kkharji/sqlite.lua",
      "nvim-telescope/telescope.nvim",
      "stevearc/dressing.nvim",
    },
    keys = {
      -- <C-b>d: delete the bookmark on the current line, refresh signs/tree, and notify.
      {
        "<C-b>d",
        function()
          local service = require("bookmarks.domain.service")
          local sign = require("bookmarks.sign")
          local tree = require("bookmarks.tree")

          local bookmark = service.find_bookmark_by_location()
          if not bookmark then
            vim.notify("No bookmark on current line", vim.log.levels.INFO, { title = "Bookmarks" })
            return
          end

          local ok, err = pcall(service.delete_node, bookmark.id)
          if not ok then
            vim.notify("Failed to delete bookmark: " .. tostring(err), vim.log.levels.ERROR, { title = "Bookmarks" })
            return
          end

          sign.safe_refresh_signs()
          pcall(tree.refresh)
          local title = (type(bookmark.name) == "string" and bookmark.name ~= "") and bookmark.name or "[Untitled]"
          vim.notify("Deleted bookmark: " .. title, vim.log.levels.INFO, {
            title = "Bookmarks",
          })
        end,
        desc = "Delete bookmark on line",
      },
      -- <C-b>D: delete every bookmark belonging to the current git repository.
      {
        "<C-b>D",
        delete_repo_bookmarks,
        desc = "Delete repository bookmarks",
      },
    },
    config = function()
      -- Display name for a bookmark, falling back to a placeholder when unnamed.
      local function bookmark_title(bookmark)
        return (type(bookmark.name) == "string" and bookmark.name ~= "") and bookmark.name or "[Untitled]"
      end

      local function bookmark_entry_display(bookmark, bookmarks)
        -- Align title, filename, and location columns for a scannable picker list.
        local max_title = 20
        local max_file = 18
        local max_path = 24

        for _, bm in ipairs(bookmarks) do
          local title = bookmark_title(bm)
          local filename = vim.fn.fnamemodify(bm.location.path, ":t")
          local path = vim.fn.pathshorten(vim.fn.fnamemodify(bm.location.path, ":~:."))
          local line = tostring(bm.location.line)

          max_title = math.max(max_title, #title)
          max_file = math.max(max_file, #filename)
          max_path = math.max(max_path, #(path .. ":" .. line))
        end

        max_title = math.min(max_title, 28)
        max_file = math.min(max_file, 24)
        max_path = math.min(max_path, 44)

        local title = bookmark_title(bookmark)
        local filename = vim.fn.fnamemodify(bookmark.location.path, ":t")
        local path = vim.fn.pathshorten(vim.fn.fnamemodify(bookmark.location.path, ":~:."))
        local location = path .. ":" .. tostring(bookmark.location.line)

        local function fit(text, width)
          if #text > width then
            return text:sub(1, width - 2) .. ".."
          end
          return text .. string.rep(" ", width - #text)
        end

        return string.format(
          "%s │ %s │ %s",
          fit(title, max_title),
          fit(filename, max_file),
          fit(location, max_path)
        )
      end

      -- The plugin draws the description as an overlay at the end of the line,
      -- on top of the gitsigns blame. As eol text with a priority below the
      -- blame's (100), the description comes first and the blame follows it.
      local sign = require("bookmarks.sign")
      local place_sign = sign.place_sign
      sign.place_sign = function(line, buf, desc)
        place_sign(line, buf, desc)
        local ns = vim.api.nvim_get_namespaces().BookmarksNvim
        for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, { line - 1, 0 }, { line - 1, -1 }, { details = true })) do
          local opts = mark[4]
          if opts.virt_text_pos == "overlay" then
            vim.api.nvim_buf_set_extmark(buf, ns, mark[2], mark[3], {
              id = mark[1],
              virt_text = opts.virt_text,
              virt_text_pos = "eol",
              priority = 50,
              hl_group = opts.hl_group,
              hl_mode = opts.hl_mode,
            })
          end
        end
      end

      local colors = require("themes.engine.palette").get()
      require("bookmarks").setup({
        picker = {
          entry_display = bookmark_entry_display,
        },
        signs = {
          -- The plugin wants colors at setup; the theme's `bookmark` groups
          -- (themes/color_groups.lua) keep them right after a theme change.
          mark = {
            color = colors.bookmark,
            line_bg = colors.bookmark_line_bg,
          },
        },
      })
    end,
  },
}
