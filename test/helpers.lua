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

return M
