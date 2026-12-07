--- Health check: `:checkhealth myst-markdown`.
--- Reports what MyST highlighting depends on: the Neovim version, the markdown
--- parsers, the myst -> markdown parser mapping, this plugin's query files, the
--- code-cell language parsers, and other plugins' runtime files for `myst`.
---
--- Every check reads Neovim's state directly, without utils.has_parser() or
--- utils.has_treesitter(), and works with the vim.health and vim.treesitter
--- names of Neovim 0.8 and 0.9 as well as later ones.
local M = {}

--- Parsers for the documented languages of `{code-cell}` and the other code
--- directives (`{code-block}`, `{code}`, `{sourcecode}`), aliases included, in
--- README order. Any other installed parser named after a cell's language works
--- too. `{math}` blocks use latex, checked on its own.
M.code_cell_parsers = {
  "python",
  "javascript",
  "typescript",
  "bash",
  "r",
  "julia",
  "c",
  "cpp",
  "rust",
  "go",
}

--- This plugin's query files for the markdown parser, and what is lost
--- without each.
local QUERY_FILES = {
  {
    kind = "injections",
    without = "code cells, code blocks and `{math}` blocks get no language highlighting",
  },
  {
    kind = "highlights",
    without = "`{math}` and ```latex blocks get no math styling",
  },
}

--- Runtime files that set up the `myst` filetype, by file name.
local FILETYPE_FILES = {
  "ftdetect/myst.*",
  "ftplugin/myst.*",
  "ftplugin/myst_*",
  "ftplugin/myst/*",
  "syntax/myst.*",
  "syntax/myst/*",
  "indent/myst.*",
}

--- Absolute path with symlinks resolved, forward slashes and no trailing slash.
---@param path string
---@return string
local function normalize(path)
  path = vim.fs.normalize(vim.fn.resolve(vim.fn.fnamemodify(path, ":p")))
  return (path:gsub("(.)/$", "%1"))
end

--- Return true if `path` is inside directory `dir` (both normalized).
---@param path string
---@param dir string
---@return boolean
local function is_inside(path, dir)
  return vim.startswith(path, dir .. "/")
end

--- Return true if `paths` contains `path` (compared normalized).
---@param paths string[]
---@param path string
---@return boolean
local function contains(paths, path)
  for _, p in ipairs(paths) do
    if normalize(p) == path then
      return true
    end
  end
  return false
end

--- Format paths as a list under a heading line, with ~ for the home directory.
---@param heading string
---@param paths string[]
---@return string
local function path_list(heading, paths)
  local lines = { heading }
  for _, p in ipairs(paths) do
    table.insert(lines, "- " .. vim.fn.fnamemodify(normalize(p), ":~"))
  end
  return table.concat(lines, "\n")
end

local source = debug.getinfo(1, "S").source:gsub("^@", "")

--- This plugin's root directory, found from this file's own path:
--- <root>/lua/myst-markdown/health.lua. Tests may point it elsewhere.
M.root = normalize(vim.fn.fnamemodify(source, ":p:h:h:h"))

--- Call vim.health.<kind>, or vim.health.report_<kind> before Neovim 0.10.
---@param kind "start"|"ok"|"info"|"warn"|"error"
---@param msg string
---@param advice string|string[]|nil
local function report(kind, msg, advice)
  local health = vim.health
  local fn = health[kind] or health["report_" .. kind]
  fn(msg, advice)
end

--- Load the parser for `lang`. language.inspect() throws for a missing parser
--- in every Neovim version (inspect_language() before 0.9).
---@param lang string
---@return boolean ok, string|nil err
local function load_parser(lang)
  local language = vim.treesitter.language
  local ok, err = pcall(language.inspect or language.inspect_language, lang)
  if ok then
    return true, nil
  end
  return false, tostring(err)
end

--- The parser registered for the `myst` filetype.
---@return string|nil
local function myst_parser()
  local language = vim.treesitter.language
  if language.get_lang then
    return language.get_lang("myst")
  end
  -- Neovim 0.8 has no registry of its own; the plugin fills nvim-treesitter's.
  local ok, parsers = pcall(require, "nvim-treesitter.parsers")
  if ok and type(parsers.filetype_to_parsername) == "table" then
    return parsers.filetype_to_parsername.myst
  end
  return nil
end

--- The markdown query files Neovim combines for `kind`, in order.
---@param kind string
---@return string[]
local function query_files(kind)
  local query = vim.treesitter.query
  local get_files = query.get_files or query.get_query_files
  return get_files("markdown", kind)
end

--- Return true if the query file's leading comment lines include `;; extends`.
---@param path string
---@return boolean
local function has_extends(path)
  local file = io.open(path, "r")
  if not file then
    return false
  end
  local found = false
  for line in file:lines() do
    if not vim.startswith(line, ";") then
      break
    end
    if line:match("^;+%s*extends%s*$") then
      found = true
      break
    end
  end
  file:close()
  return found
end

--- Return true if the file's text contains `myst`.
---@param path string
---@return boolean
local function mentions_myst(path)
  local file = io.open(path, "r")
  if not file then
    return false
  end
  local text = file:read("*a") or ""
  file:close()
  return text:find("myst", 1, true) ~= nil
end

local function check_versions()
  report("start", "Versions")
  report("info", "myst-markdown-tree-sitter.nvim " .. require("myst-markdown.version"))

  local v = vim.version()
  local name =
    string.format("Neovim %d.%d.%d%s", v.major, v.minor, v.patch, v.prerelease and "-dev" or "")
  local minor = v.major > 0 and math.huge or v.minor
  if minor < 9 then
    report(
      "error",
      name .. ": the injection queries need Neovim 0.9 or later",
      "Upgrade Neovim to 0.10 or later"
    )
  elseif minor < 10 then
    report(
      "warn",
      name
        .. ": code-cell aliases such as `ipython3` and `js` resolve to their parsers only"
        .. " from 0.10, and `{math}` styling uses @markup.math, which has no default colour"
        .. " before 0.10",
      "Upgrade Neovim to 0.10 or later"
    )
  else
    report("ok", name)
  end
end

local function check_parsers()
  report("start", "Parsers")
  for _, lang in ipairs({ "markdown", "markdown_inline" }) do
    local ok, err = load_parser(lang)
    if ok then
      report("ok", lang .. " parser")
    else
      report("error", lang .. " parser does not load: " .. err, {
        "Neovim 0.10 and later ship the markdown and markdown_inline parsers",
        "Otherwise install them, e.g. with nvim-treesitter: `:TSInstall markdown markdown_inline`",
      })
    end
  end

  local lang = myst_parser()
  if lang == "markdown" then
    report("ok", "`myst` filetype uses the markdown parser")
  else
    local uses = lang and ("the `" .. lang .. "` parser") or "no parser"
    report("error", "`myst` filetype uses " .. uses .. ", not markdown", {
      'Call `require("myst-markdown").setup()` in your config: it registers the mapping',
      "Check that nothing registers another parser for `myst` afterwards",
    })
  end
end

local function check_queries()
  report("start", "Query files")
  for _, q in ipairs(QUERY_FILES) do
    local rel = "queries/markdown/" .. q.kind .. ".scm"
    local ours = M.root .. "/" .. rel
    local loaded = query_files(q.kind)

    if contains(loaded, ours) then
      report("ok", "This plugin's " .. rel .. " is loaded")
      report("info", path_list("Files Neovim combines for markdown " .. q.kind .. ":", loaded))
    elseif not contains(vim.api.nvim_get_runtime_file(rel, true), ours) then
      report("error", "This plugin's " .. rel .. " is not on 'runtimepath': " .. q.without, {
        "Add " .. vim.fn.fnamemodify(M.root, ":~") .. " to 'runtimepath'",
      })
    else
      -- On 'runtimepath' but left out: the file has no `;; extends`, so Neovim
      -- uses only the first file without one.
      local base = "another file"
      for _, f in ipairs(loaded) do
        if not has_extends(f) then
          base = vim.fn.fnamemodify(normalize(f), ":~")
          break
        end
      end
      report(
        "error",
        string.format(
          "This plugin's %s has no `;; extends` line, so %s replaces it: %s",
          rel,
          base,
          q.without
        ),
        { "Update the plugin: its query files start with `;; extends`" }
      )
    end
  end
end

local function check_code_cells()
  report("start", "Code-cell languages")
  local found, missing = {}, {}
  for _, lang in ipairs(M.code_cell_parsers) do
    if load_parser(lang) then
      table.insert(found, lang)
    else
      table.insert(missing, lang)
    end
  end
  if #found > 0 then
    report("ok", "Parsers found: " .. table.concat(found, ", "))
  end
  if #missing > 0 then
    report(
      "warn",
      "No parser for: "
        .. table.concat(missing, ", ")
        .. ". Code cells and code blocks in these languages are not highlighted",
      {
        "Install the ones you use, e.g. with nvim-treesitter: `:TSInstall "
          .. table.concat(missing, " ")
          .. "`",
      }
    )
  end

  if load_parser("latex") then
    report("ok", "latex parser found (`{math}` blocks)")
  else
    local cli = vim.fn.executable("tree-sitter") == 1 and "is" or "is not"
    report("warn", "No latex parser: `{math}` blocks are not highlighted as LaTeX", {
      "nvim-treesitter generates the latex parser from its grammar, which needs the "
        .. "tree-sitter CLI (`tree-sitter` "
        .. cli
        .. " on your PATH); then run `:TSInstall latex`",
    })
  end
end

local function check_filetype()
  report("start", "Filetype")
  local config_dir = normalize(vim.fn.stdpath("config"))
  local others, own, seen = {}, {}, {}

  local function add(path)
    path = normalize(path)
    if seen[path] or is_inside(path, M.root) then
      return
    end
    seen[path] = true
    table.insert(is_inside(path, config_dir) and own or others, path)
  end

  for _, pattern in ipairs(FILETYPE_FILES) do
    for _, path in ipairs(vim.api.nvim_get_runtime_file(pattern, true)) do
      add(path)
    end
  end
  -- Filetype detection files under other names that mention `myst`
  for _, path in ipairs(vim.api.nvim_get_runtime_file("ftdetect/*", true)) do
    if mentions_myst(path) then
      add(path)
    end
  end

  if #others == 0 then
    report("ok", "No other plugin has ftdetect, ftplugin, syntax or indent files for `myst`")
  else
    report("warn", path_list("Other plugins have runtime files for the `myst` filetype:", others), {
      "If one belongs to another MyST plugin (such as myst-markdown.nvim), remove that plugin:"
        .. " it can conflict with this plugin's filetype detection and queries",
    })
  end
  if #own > 0 then
    report("info", path_list("Your config has runtime files for the `myst` filetype:", own))
  end
end

--- Entry point for `:checkhealth myst-markdown`.
function M.check()
  check_versions()
  check_parsers()
  check_queries()
  check_code_cells()
  check_filetype()
end

return M
