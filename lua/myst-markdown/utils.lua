--- Utility functions for myst-markdown plugin
local M = {}

--- Log levels for consistent messaging
M.log_levels = {
  ERROR = vim.log.levels.ERROR,
  WARN = vim.log.levels.WARN,
  INFO = vim.log.levels.INFO,
  DEBUG = vim.log.levels.DEBUG,
}

--- Internal flag set by init.lua when debug mode is enabled.
--- Avoids repeated pcall(require) on every debug() call.
M._debug_enabled = false

--- Log a message with the plugin prefix
---@param msg string Message to log
---@param level number|nil Log level (default: INFO)
function M.log(msg, level)
  level = level or M.log_levels.INFO
  vim.notify("[myst-markdown] " .. msg, level)
end

--- Log an error message
---@param msg string Error message
function M.error(msg)
  M.log(msg, M.log_levels.ERROR)
end

--- Log a warning message
---@param msg string Warning message
function M.warn(msg)
  M.log(msg, M.log_levels.WARN)
end

--- Log an info message
---@param msg string Info message
function M.info(msg)
  M.log(msg, M.log_levels.INFO)
end

--- Log a debug message (only shown when debug = true in config)
---@param msg string Debug message
function M.debug(msg)
  if M._debug_enabled then
    M.log(msg, M.log_levels.DEBUG)
  end
end

--- Resolve a buffer handle.
--- Converts 0 (current buffer alias) to the real buffer number.
---@param buf number Buffer handle (may be 0)
---@return number Resolved buffer number
function M.resolve_buf(buf)
  if buf == 0 then
    return vim.api.nvim_get_current_buf()
  end
  return buf
end

--- Check if a buffer is valid and loaded
---@param buf number Buffer handle (0 is accepted as current buffer)
---@return boolean Whether buffer is valid
function M.is_valid_buffer(buf)
  if buf == nil then
    return false
  end
  buf = M.resolve_buf(buf)
  return vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_is_loaded(buf)
end

--- Safely get buffer lines
---@param buf number Buffer handle
---@param start number Start line (0-indexed)
---@param end_line number End line (0-indexed, -1 for end of buffer)
---@return table|nil Lines or nil on error
function M.get_buf_lines(buf, start, end_line)
  if not M.is_valid_buffer(buf) then
    return nil
  end
  buf = M.resolve_buf(buf)

  local ok, lines = pcall(vim.api.nvim_buf_get_lines, buf, start, end_line, false)
  if not ok then
    M.warn("Failed to get buffer lines: " .. tostring(lines))
    return nil
  end

  return lines
end

--- Whether a file is on the runtime search path, the one require() searches.
---@param path string
---@return boolean
local function on_runtimepath(path)
  return #vim.api.nvim_get_runtime_file(path, false) > 0
end

--- Which branch of nvim-treesitter is on the runtime search path, found from
--- its files: this plugin never loads nvim-treesitter. Only master has
--- lua/nvim-treesitter/configs.lua; both have lua/nvim-treesitter/install.lua.
--- A plugin manager that loads nvim-treesitter later has not put it there yet.
---@return string|nil "main", "master", or nil when nvim-treesitter isn't found
function M.treesitter_branch()
  if on_runtimepath("lua/nvim-treesitter/configs.lua") then
    return "master"
  end
  if on_runtimepath("lua/nvim-treesitter/install.lua") then
    return "main"
  end
  return nil
end

--- Check if nvim-treesitter is on the runtime search path (either branch)
---@return boolean Whether nvim-treesitter is available
function M.has_treesitter()
  return M.treesitter_branch() ~= nil
end

--- Check if a specific tree-sitter parser is available
---@param lang string Parser language
---@return boolean Whether parser is available
function M.has_parser(lang)
  -- inspect() throws when the parser can't be loaded. Not add(): from 0.11 it
  -- returns nil for a missing parser instead of throwing.
  return (pcall(vim.treesitter.language.inspect, lang))
end

--- Check whether a tree-sitter highlighter is attached to a buffer.
--- Reads vim.treesitter.highlighter.active, so unlike vim.treesitter.get_parser()
--- it never creates a parser just to look.
---@param buf number Buffer handle (0 = current buffer)
---@return boolean active Whether a highlighter is attached
---@return string|nil lang Language of the highlighter's parser, when known
function M.ts_highlighter(buf)
  buf = M.resolve_buf(buf)
  local highlighter = vim.treesitter.highlighter.active[buf]
  if not highlighter then
    return false, nil
  end
  local ok, lang = pcall(function()
    return highlighter.tree:lang()
  end)
  return true, ok and lang or nil
end

--- Root directory of this plugin (the one holding lua/, queries/, ...)
---@return string
function M.plugin_root()
  local source = debug.getinfo(1, "S").source:gsub("^@", "")
  return vim.fn.fnamemodify(source, ":p:h:h:h")
end

--- Check whether this plugin's query file is among the files Neovim combines
--- into a markdown query, and the combined query parses. Neovim ships its own
--- markdown queries, so whether *a* query loads says nothing about this plugin.
---@param query_name string Query name (e.g. "injections", "highlights")
---@return boolean
function M.myst_query_loaded(query_name)
  local ok, files = pcall(vim.treesitter.query.get_files, "markdown", query_name)
  if not ok or type(files) ~= "table" then
    return false
  end

  local own = vim.fn.resolve(M.plugin_root() .. "/queries/markdown/" .. query_name .. ".scm")
  for _, file in ipairs(files) do
    if vim.fn.resolve(vim.fn.fnamemodify(file, ":p")) == own then
      local parsed, query = pcall(vim.treesitter.query.get, "markdown", query_name)
      return parsed and query ~= nil
    end
  end
  return false
end

--- Check if Neovim version meets minimum requirement
---@param major number Major version
---@param minor number Minor version
---@param patch number|nil Patch version
---@return boolean Whether version requirement is met
function M.check_version(major, minor, patch)
  patch = patch or 0
  return vim.fn.has(string.format("nvim-%d.%d.%d", major, minor, patch)) == 1
end

--- Check if string matches any pattern in a list
---@param str string String to check
---@param patterns table List of Lua patterns
---@return boolean, string|nil Matches, matched pattern
function M.matches_any(str, patterns)
  for _, pattern in ipairs(patterns) do
    if str:match(pattern) then
      return true, pattern
    end
  end
  return false, nil
end

return M
