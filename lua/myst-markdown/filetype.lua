--- Filetype detection: decides whether a markdown file is MyST.
---
--- ftdetect/myst.lua hands every markdown file Neovim opens to match(), which
--- reads the `detection` options at that moment, so they apply whether or not
--- setup() has run and whenever it runs. Nothing re-checks a buffer later: a
--- filetype set by hand, a modeline or another plugin stays as it was set.
local M = {}
local utils = require("myst-markdown.utils")
local config = require("myst-markdown.config")

--- The configured detection patterns, every key's, in key order. A key set to
--- false is off, so its pattern is left out.
---@return string[]
function M.patterns()
  local patterns = config.get_value("detection.patterns") or {}
  local keys = vim.tbl_keys(patterns)
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  local list = {}
  for _, key in ipairs(keys) do
    if type(patterns[key]) == "string" then
      table.insert(list, patterns[key])
    end
  end
  return list
end

--- Whether a buffer is MyST: whether any of its first `detection.scan_lines`
--- lines matches any of the `detection.patterns`. Reads the options and the
--- buffer's lines on every call.
---@param buf number Buffer handle (0 = current buffer)
---@return boolean
function M.detect_myst(buf)
  buf = utils.resolve_buf(buf)
  local lines = utils.get_buf_lines(buf, 0, config.get_value("detection.scan_lines"))
  if not lines then
    return false
  end

  local patterns = M.patterns()
  for _, line in ipairs(lines) do
    if utils.matches_any(line, patterns) then
      return true
    end
  end
  return false
end

--- The filetype of a markdown file: "myst" if it is MyST, else "markdown".
--- ftdetect/myst.lua registers this for markdown file extensions with
--- vim.filetype.add().
---@param path string|nil File path (unused)
---@param bufnr number|nil Buffer being detected
---@return string
function M.match(path, bufnr)
  -- vim.filetype.match() without a buffer (a filename alone, or a filename
  -- with contents) passes bufnr -1 and drops the result if this function
  -- errors. With no lines to read, a markdown file is markdown.
  if not bufnr or bufnr < 0 or not vim.api.nvim_buf_is_valid(bufnr) then
    return "markdown"
  end
  return M.detect_myst(bufnr) and "myst" or "markdown"
end

return M
