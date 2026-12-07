-- Shared test helpers. test/minimal_init.lua puts test/ on package.path, so a
-- spec loads this file with `require("helpers")`.

local M = {}

--- The parsers the tests need: markdown, every documented code-cell language,
--- and LaTeX for {math} blocks. CI installs and checks exactly this list
--- (test/install_parsers.lua, test/check_parsers.lua).
M.parsers = {
  "markdown",
  "markdown_inline",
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
  "latex",
}

--- Documented code-cell language aliases and the parser each must inject.
--- README.md and doc/myst-markdown.txt list exactly these aliases.
M.code_cell_aliases = {
  { "python", "python" },
  { "python3", "python" },
  { "ipython", "python" },
  { "ipython3", "python" },
  { "javascript", "javascript" },
  { "js", "javascript" },
  { "typescript", "typescript" },
  { "ts", "typescript" },
  { "bash", "bash" },
  { "sh", "bash" },
  { "r", "r" },
  { "julia", "julia" },
  { "c", "c" },
  { "cpp", "cpp" },
  { "rust", "rust" },
  { "go", "go" },
}

--- MyST directives whose argument names the injected language.
M.code_directives = { "code-cell", "code-block", "code", "sourcecode" }

local test_dir = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")

---@param path string
---@return string?
local function read_line(path)
  if vim.fn.filereadable(path) == 0 then
    return nil
  end
  return vim.trim(vim.fn.readfile(path)[1] or "")
end

--- The nvim-treesitter commit the tests use, from test/nvim-treesitter.rev. CI
--- checks out exactly this commit; the highlight snapshots record its queries
--- and the parser revisions it pins.
---@return string
function M.nvim_treesitter_rev()
  return assert(read_line(test_dir .. "/nvim-treesitter.rev"), "test/nvim-treesitter.rev missing")
end

--- How the nvim-treesitter on 'runtimepath' and the installed parsers differ
--- from the pin: a different nvim-treesitter commit, or a parser in M.parsers
--- installed at another revision than that commit pins. Empty when they match.
---@return string[]
function M.pin_mismatches()
  local init = vim.api.nvim_get_runtime_file("lua/nvim-treesitter/init.lua", false)[1]
  if not init then
    return { "nvim-treesitter is not on 'runtimepath'" }
  end
  local dir = vim.fn.fnamemodify(init, ":h:h:h")
  local pin = M.nvim_treesitter_rev()
  local git = vim.system({ "git", "-C", dir, "rev-parse", "HEAD" }, { text = true }):wait()
  local head = git.code == 0 and vim.trim(git.stdout) or "an unknown commit"
  if head ~= pin then
    return {
      ("nvim-treesitter in %s is at %s, but test/nvim-treesitter.rev pins %s"):format(
        dir,
        head,
        pin
      ),
    }
  end

  local mismatches = {}
  local pinned = require("nvim-treesitter.parsers")
  local info_dir = require("nvim-treesitter.config").get_install_dir("parser-info")
  for _, lang in ipairs(M.parsers) do
    local want = vim.tbl_get(pinned, lang, "install_info", "revision")
    local have = read_line(info_dir .. "/" .. lang .. ".revision")
    if want and have ~= want then
      table.insert(
        mismatches,
        ("%s parser is at %s, but nvim-treesitter %s pins %s: run `make install-parsers`"):format(
          lang,
          have or "an unrecorded revision",
          pin:sub(1, 7),
          want
        )
      )
    end
  end
  return mismatches
end

--- Return true if the tree-sitter parser for `lang` loads.
---@param lang string
---@return boolean
function M.has_parser(lang)
  return (pcall(vim.treesitter.language.inspect, lang))
end

--- Return true when the CI environment variable is set, as GitHub Actions does.
---@return boolean
function M.in_ci()
  local ci = vim.env.CI
  return ci ~= nil and ci ~= "" and ci ~= "0" and ci ~= "false"
end

--- Return true if the parser for `lang` loads. Otherwise, under CI, fail the
--- running test: CI installs every parser in M.parsers, so a missing one there
--- is a broken install, and skipping would let a green run hide it. Locally,
--- mark the test pending and return false, so the suite runs without every
--- parser; the caller then returns early.
---@param lang string
---@return boolean
function M.require_parser(lang)
  if M.has_parser(lang) then
    return true
  end
  local msg = lang .. " parser not installed"
  if M.in_ci() then
    error(msg .. " (CI installs every parser in test/helpers.lua)", 2)
  end
  pending(msg)
  return false
end

--- Run `fn` with require() answering for nvim-treesitter as `branch` would:
--- "main" provides nvim-treesitter but not nvim-treesitter.configs, "master"
--- provides both, nil provides neither. Other modules load as usual.
---@param branch string|nil
---@param fn function
function M.with_treesitter_branch(branch, fn)
  local real_require = _G.require
  local names = { "nvim-treesitter", "nvim-treesitter.configs" }
  local saved = {}
  for _, name in ipairs(names) do
    saved[name] = package.loaded[name]
    package.loaded[name] = nil
  end
  _G.require = function(name)
    if name == "nvim-treesitter" and branch ~= nil then
      return {}
    elseif name == "nvim-treesitter.configs" and branch == "master" then
      return {}
    elseif vim.tbl_contains(names, name) then
      error("module '" .. name .. "' not found", 2)
    end
    return real_require(name)
  end
  local ok, err = pcall(fn)
  _G.require = real_require
  for _, name in ipairs(names) do
    package.loaded[name] = saved[name]
  end
  if not ok then
    error(err, 0)
  end
end

return M
