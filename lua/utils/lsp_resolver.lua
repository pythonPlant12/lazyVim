local uv = vim.uv

-- Resolve project roots, virtualenvs, and ESLint config locations for LSP modules.
local M = {}

local function normalize(path)
  if not path or path == "" then
    return nil
  end
  return uv.fs_realpath(path) or path
end

local function dir_of(path)
  return normalize(vim.fs.dirname(path))
end

local function join_path(dir, name)
  return string.format("%s/%s", dir, name)
end

local function stat(path)
  if not path then
    return nil
  end
  return uv.fs_stat(path)
end

local function is_file(path)
  local s = stat(path)
  return s and s.type == "file"
end

local function is_dir(path)
  local s = stat(path)
  return s and s.type == "directory"
end

local function read_file(path)
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local content = f:read("*a")
  f:close()
  return content
end

-- True if any of the named files exists directly in dir.
local function has_any_file(dir, names)
  for _, name in ipairs(names) do
    if is_file(join_path(dir, name)) then
      return true
    end
  end
  return false
end

-- List a directory and its ancestors up to (and including) stop_dir.
local function ancestors_until(start_dir, stop_dir)
  local dirs = {}
  local current = normalize(start_dir)
  local stop = normalize(stop_dir)

  while current and current ~= "" do
    dirs[#dirs + 1] = current
    if stop and current == stop then
      break
    end
    local parent = dir_of(current)
    if not parent or parent == current then
      break
    end
    current = parent
  end

  return dirs
end

-- For a directory inside a linked git worktree: the worktree root and the
-- same directory in the repository's main tree. Nil in the main tree.
local function main_tree_dir(dir)
  local git = vim.fs.find(".git", { path = dir, upward = true, type = "file" })[1]
  local main = git and (read_file(git) or ""):match("^gitdir: (.-)/%.git/worktrees/")
  if not main then
    return nil
  end
  local worktree = dir_of(git)
  return worktree, normalize(main) .. dir:sub(#worktree + 1)
end

local warned = {}

-- One warning per key for each Neovim session.
local function warn_once(key, message)
  if warned[key] then
    return
  end
  warned[key] = true
  vim.schedule(function()
    vim.notify(message, vim.log.levels.WARN, { title = "Worktree" })
  end)
end

local function short(path)
  return vim.fn.fnamemodify(path, ":~")
end

-- ESLint config file names (flat config + legacy)
local eslint_config_names = {
  "eslint.config.js",
  "eslint.config.cjs",
  "eslint.config.mjs",
  "eslint.config.ts",
  "eslint.config.cts",
  "eslint.config.mts",
  ".eslintrc",
  ".eslintrc.js",
  ".eslintrc.cjs",
  ".eslintrc.json",
  ".eslintrc.yml",
  ".eslintrc.yaml",
}

-- Global eslint fallback config (used when no project config found)
M.global_eslint_config_dir  = vim.fn.stdpath("config") .. "/eslint"
M.global_eslint_config_file = vim.fn.stdpath("config") .. "/eslint/eslint.config.mjs"

-- Per-project state (keyed by workspace_root())
M.eslint_no_config_roots = {}   -- roots where user explicitly disabled global config
M.eslint_warned_roots    = {}   -- roots where we already showed the one-time warning

-- Detect an inline "eslintConfig" key inside a directory's package.json.
local function package_json_has_eslint(dir)
  local package_json = join_path(dir, "package.json")
  if not is_file(package_json) then
    return false
  end
  local content = read_file(package_json)
  if not content then
    return false
  end
  return content:find('"eslintConfig"%s*:') ~= nil
end

local function is_windows()
  return vim.fn.has("win32") == 1 or vim.fn.has("win64") == 1
end

local function python_bin_dir_name()
  return is_windows() and "Scripts" or "bin"
end

M.frontend_markers = {
  -- Markers are intentionally broad so monorepo subprojects get local roots.
  vtsls = {
    "tsconfig.json",
    "jsconfig.json",
    "package.json",
    "pnpm-workspace.yaml",
    "pnpm-lock.yaml",
    "yarn.lock",
    "package-lock.json",
    "bun.lock",
    "bun.lockb",
  },
  vue_ls = {
    "nuxt.config.ts",
    "nuxt.config.js",
    "nuxt.config.mjs",
    "nuxt.config.cjs",
    "vue.config.js",
    "tsconfig.json",
    "jsconfig.json",
    "package.json",
    "pnpm-workspace.yaml",
  },
}

M.python_project_markers = {
  -- Python roots prefer tool config over the editor cwd when available.
  "pyproject.toml",
  "ruff.toml",
  ".ruff.toml",
  "pyrightconfig.json",
  "mypy.ini",
  "setup.py",
  "setup.cfg",
  "requirements.txt",
  "Pipfile",
  "tox.ini",
}

M.python_venv_config_markers = {
  "pyproject.toml",
  "ruff.toml",
  ".ruff.toml",
  "pyrightconfig.json",
  "setup.cfg",
  "mypy.ini",
}

M.python_venv_dirs = { ".venv", "venv", ".env" }

function M.workspace_root()
  -- Treat the current working directory as the workspace boundary for all searches.
  return normalize(vim.fn.getcwd()) or normalize(vim.env.HOME) or "/"
end

-- Nearest ancestor (within the workspace) containing any of the marker files.
function M.nearest_root_by_markers(bufnr, markers)
  local fname = type(bufnr) == "string" and bufnr or vim.api.nvim_buf_get_name(bufnr)
  local file_dir = dir_of(fname)
  local root = M.workspace_root()

  for _, dir in ipairs(ancestors_until(file_dir, root)) do
    if has_any_file(dir, markers) then
      return dir
    end
  end

  if has_any_file(root, markers) then
    return root
  end

  return root
end

-- A linked worktree without installed packages borrows them from the main
-- tree: each folder from the file up to the worktree root gets a node_modules
-- symlink to the main tree's one. A worktree with its own install stays as is.
function M.link_worktree_node_modules(bufnr)
  local file_dir = dir_of(vim.api.nvim_buf_get_name(bufnr))
  local worktree, main_dir = main_tree_dir(file_dir or "")
  if not worktree then
    return
  end
  local own = uv.fs_lstat(join_path(worktree, "node_modules"))
  if own and own.type ~= "link" then
    return
  end

  local linked = own ~= nil
  for _, dir in ipairs(ancestors_until(file_dir, worktree)) do
    local link = join_path(dir, "node_modules")
    local target = join_path(main_dir, "node_modules")
    if not uv.fs_lstat(link) and is_dir(target) then
      linked = uv.fs_symlink(target, link) or linked
    end
    main_dir = vim.fs.dirname(main_dir)
  end

  warn_once("node_modules:" .. worktree, linked
    and ("%s has no node_modules. Linked to the main tree's. Delete the links before `pnpm install`."):format(short(worktree))
    or ("%s has no node_modules, and the main tree has none. Run `pnpm install`."):format(short(worktree)))
end

function M.eslint_root(bufnr)
  -- Prefer the nearest real ESLint config, then package roots with ignore files.
  local ignore_files = { ".gitignore", ".eslintignore" }
  local fname = vim.api.nvim_buf_get_name(bufnr)
  local file_dir = dir_of(fname)
  local root = M.workspace_root()

  local config_candidate = nil
  local package_candidate = nil

  for _, dir in ipairs(ancestors_until(file_dir, root)) do
    local has_config = has_any_file(dir, eslint_config_names) or package_json_has_eslint(dir)
    local has_ignore = has_any_file(dir, ignore_files)
    local has_package = is_file(join_path(dir, "package.json"))

    if has_config and has_ignore then
      return dir
    end

    if has_config and not config_candidate then
      config_candidate = dir
    end

    if has_package and has_ignore and not package_candidate then
      package_candidate = dir
    end
  end

  return config_candidate or package_candidate or root or normalize(vim.env.HOME) or "/"
end

-- Returns true if a project-level eslint config exists anywhere between
-- the file's directory and the workspace root.
function M.eslint_has_project_config(bufnr)
  local fname = vim.api.nvim_buf_get_name(bufnr)
  local file_dir = dir_of(fname)
  local root = M.workspace_root()

  for _, dir in ipairs(ancestors_until(file_dir, root)) do
    if has_any_file(dir, eslint_config_names) or package_json_has_eslint(dir) then
      return true
    end
  end
  return false
end

-- "flat" when dir holds an eslint.config.* file, "eslintrc" for a legacy
-- config, nil when dir has no config of its own.
function M.eslint_config_kind(dir)
  for _, name in ipairs(eslint_config_names) do
    if is_file(join_path(dir, name)) then
      return name:find("^eslint%.config%.") and "flat" or "eslintrc"
    end
  end
  if package_json_has_eslint(dir) then
    return "eslintrc"
  end
  return nil
end

function M.active_venv_dir()
  -- Shell-provided environments are used only when no project venv is found.
  local venv = normalize(vim.env.VIRTUAL_ENV)
  if venv and is_dir(venv) then
    return venv
  end
  local conda = normalize(vim.env.CONDA_PREFIX)
  if conda and is_dir(conda) then
    return conda
  end
  return nil
end

-- The virtualenv directly inside dir, if any.
local function venv_in(dir)
  for _, name in ipairs(M.python_venv_dirs) do
    local candidate = join_path(dir, name)
    if is_dir(candidate) and is_file(join_path(candidate, "pyvenv.cfg")) then
      return candidate
    end
  end
end

function M.python_venv_for_root(root)
  -- Project-local venvs win, then the main tree's venv for a linked
  -- worktree without one, then shell/global environments.
  local nroot = normalize(root)
  if nroot then
    local venv = venv_in(nroot)
    if venv then
      return venv
    end
    local worktree, main_dir = main_tree_dir(nroot)
    venv = main_dir and venv_in(main_dir)
    if venv then
      warn_once("venv:" .. worktree, ("%s has no venv. Using %s."):format(short(worktree), short(venv)))
      return venv
    end
  end
  return M.active_venv_dir()
end

-- Resolve an executable inside a venv's bin/Scripts directory, if present.
function M.python_exec_from_venv(venv_dir, executable)
  if not venv_dir then
    return nil
  end
  local exec_name = executable
  if is_windows() and not executable:match("%.exe$") then
    exec_name = executable .. ".exe"
  end
  local candidate = join_path(join_path(venv_dir, python_bin_dir_name()), exec_name)
  if vim.fn.executable(candidate) == 1 then
    return candidate
  end

  local resolved = normalize(candidate)
  if resolved and vim.fn.executable(resolved) == 1 then
    return resolved
  end
  return nil
end

function M.python_root_info(bufnr)
  -- Ruff/Python LSP roots fall back to cwd so loose files still get tooling.
  local fname = type(bufnr) == "string" and bufnr or vim.api.nvim_buf_get_name(bufnr)
  local file_dir = dir_of(fname)
  local root = M.workspace_root()

  for _, dir in ipairs(ancestors_until(file_dir, root)) do
    if has_any_file(dir, M.python_project_markers) then
      return dir, "project"
    end
  end

  local venv = M.python_venv_for_root(root)
  if venv and has_any_file(venv, M.python_venv_config_markers) then
    return venv, "venv"
  end

  return root or normalize(vim.env.HOME) or "/", "default-ruff"
end

-- Convenience wrapper returning only the Python root directory.
function M.python_root(bufnr)
  local root = M.python_root_info(bufnr)
  return root
end

-- Ruff reads these directly; pyproject.toml only counts with a [tool.ruff] table.
local ruff_config_names = { "ruff.toml", ".ruff.toml" }
-- basedpyright reads pyrightconfig.json, or a [tool.basedpyright]/[tool.pyright] table.
local pyright_config_names = { "pyrightconfig.json" }

-- Global Python tool configs, used when a project has none of its own.
M.global_ruff_config_dir  = vim.fn.stdpath("config") .. "/ruff"
M.global_ruff_config_file = vim.fn.stdpath("config") .. "/ruff/ruff.toml"

-- True if dir's pyproject.toml declares any of the given [tool.*] sections.
local function pyproject_has_tool(dir, tools)
  local content = read_file(join_path(dir, "pyproject.toml"))
  if not content then
    return false
  end
  for _, tool in ipairs(tools) do
    -- Match a real section header so a mention in a comment/string doesn't count.
    if content:find("\n%s*%[tool%." .. tool .. "[%.%]]") or content:find("^%s*%[tool%." .. tool .. "[%.%]]") then
      return true
    end
  end
  return false
end

-- Nearest ancestor (file's dir up to the workspace root) holding a config for
-- `names`/`tools`, or nil when the project relies on the global config.
local function nearest_config_dir(bufnr, names, tools)
  local fname = type(bufnr) == "string" and bufnr or vim.api.nvim_buf_get_name(bufnr)
  local file_dir = dir_of(fname)
  local root = M.workspace_root()

  for _, dir in ipairs(ancestors_until(file_dir, root)) do
    if has_any_file(dir, names) or pyproject_has_tool(dir, tools) then
      return dir
    end
  end
  return nil
end

-- Directory of the nearest project Ruff config, or nil (global config applies).
function M.ruff_project_config_dir(bufnr)
  return nearest_config_dir(bufnr, ruff_config_names, { "ruff" })
end

-- Directory of the nearest project basedpyright/pyright config, or nil.
function M.pyright_project_config_dir(bufnr)
  return nearest_config_dir(bufnr, pyright_config_names, { "basedpyright", "pyright" })
end

return M
