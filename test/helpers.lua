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

--- Run `fn` with nvim-treesitter's files on the runtime search path as `branch`
--- has them: "main" has lua/nvim-treesitter/install.lua but no configs.lua,
--- "master" has both, nil has neither. Other runtime files are found as usual.
---@param branch string|nil
---@param fn function
function M.with_treesitter_branch(branch, fn)
  local get_runtime_file = vim.api.nvim_get_runtime_file
  local files = {
    main = { "lua/nvim-treesitter/install.lua" },
    master = { "lua/nvim-treesitter/install.lua", "lua/nvim-treesitter/configs.lua" },
  }
  vim.api.nvim_get_runtime_file = function(name, all)
    if vim.startswith(name, "lua/nvim-treesitter") then
      if vim.tbl_contains(files[branch] or {}, name) then
        return { "/nvim-treesitter/" .. name }
      end
      return {}
    end
    return get_runtime_file(name, all)
  end
  local ok, err = pcall(fn)
  vim.api.nvim_get_runtime_file = get_runtime_file
  if not ok then
    error(err, 0)
  end
end

return M
