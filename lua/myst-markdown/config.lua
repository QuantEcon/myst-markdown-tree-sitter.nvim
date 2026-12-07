--- Configuration module for myst-markdown plugin
--- Handles user configuration, defaults, and validation.
local M = {}

--- Default configuration
---
--- Supported languages for code-cell injection are defined in
--- queries/markdown/injections.scm and cannot be changed at runtime.
--- See the README for the full list of supported languages.
M.defaults = {
  -- Enable debug logging (shows verbose initialisation messages)
  debug = false,

  -- The filetype MyST files get: "myst", or "markdown" to keep markdown's for
  -- tools that look for it, with vim.b.myst set. Read each time a markdown file
  -- opens, like `detection` (lua/myst-markdown/filetype.lua).
  filetype = "myst",

  -- Filetype detection settings, read each time a markdown file opens
  -- (lua/myst-markdown/filetype.lua)
  detection = {
    -- Number of lines to scan from the top of a markdown file when deciding
    -- whether it is MyST.
    scan_lines = 50,
    -- Lua patterns matched against each scanned line; a match under any key
    -- makes the file MyST. Keys you add are used too, and a key set to false
    -- turns that pattern off. " ? ? ?" allows the up to three spaces of
    -- indentation a fence may have.
    patterns = {
      -- {code-cell} in a fence of three or more backticks
      code_cell = "^ ? ? ?```+{code%-cell}",
      -- Any directive in a fence of three or more backticks: ```{note}, ````{figure}
      myst_directive = "^ ? ? ?```+{[%w%-_:]+}",
      -- Any directive in a fence of three or more tildes: ~~~{note}
      tilde_directive = "^ ? ? ?~~~+{[%w%-_:]+}",
      -- Any directive in a fence of three or more colons: :::{note}
      colon_directive = "^ ? ? ?:::+{[%w%-_:]+}",
      -- A role at the start of a line, followed by its backtick: {math}`x^2`
      standalone_directive = "^{[%w%-_:]+}`",
      -- Jupytext's MyST format, in the front matter: format_name: myst
      jupytext = "^%s*format_name:%s*myst%s*$",
    },
  },
}

--- Options that no longer do anything, with why. setup() warns once per
--- session when one is set.
M.removed = {
  ["highlighting.enabled"] = "it never turned highlighting off",
  ["performance.cache_enabled"] = "detection no longer caches its results",
}

--- Current configuration (merged with user options)
M.config = {}

--- Merge user configuration with defaults
---@param opts table|nil User configuration options
---@return table Merged configuration
function M.merge(opts)
  opts = opts or {}
  M.config = vim.tbl_deep_extend("force", {}, M.defaults, opts)
  return M.config
end

--- Get current configuration
---@return table Current configuration
function M.get()
  if next(M.config) == nil then
    -- If setup() hasn't been called yet, return defaults as a safety net.
    return M.defaults
  end
  return M.config
end

--- Get specific configuration value by dot-separated path
---@param path string Dot-separated path (e.g., "detection.scan_lines")
---@return any Configuration value, or nil if not found
function M.get_value(path)
  local keys = vim.split(path, ".", { plain = true })
  local value = M.get()

  for _, key in ipairs(keys) do
    if type(value) == "table" and value[key] ~= nil then
      value = value[key]
    else
      return nil
    end
  end

  return value
end

--- Index just past the set whose "[" is at `i` in `pattern`, as Lua's
--- matcher reads it, or nil if the set has no "]".
---@param pattern string
---@param i integer
---@return integer|nil
local function set_end(pattern, i)
  i = i + 1
  if pattern:sub(i, i) == "^" then
    i = i + 1
  end
  -- The first character belongs to the set even when it is "]"
  repeat
    if i > #pattern then
      return nil
    end
    local c = pattern:sub(i, i)
    i = i + 1
    if c == "%" and i <= #pattern then
      i = i + 1
    end
  until pattern:sub(i, i) == "]"
  return i + 1
end

--- Index just past the single-character class at `i` in `pattern` and its
--- optional quantifier, or nil and the error Lua raises for it.
---@param pattern string
---@param i integer
---@return integer|nil, string|nil
local function class_end(pattern, i)
  local c = pattern:sub(i, i)
  if c == "%" then
    if i == #pattern then
      return nil, "malformed pattern (ends with '%')"
    end
    i = i + 2
  elseif c == "[" then
    i = set_end(pattern, i)
    if not i then
      return nil, "malformed pattern (missing ']')"
    end
  else
    i = i + 1
  end
  if pattern:sub(i, i):match("^[%*%+%?%-]$") then
    i = i + 1
  end
  return i
end

--- Why `pattern` is not a valid Lua pattern, or nil if it is.
--- Lua reports a malformed pattern only when matching reaches the bad part, so
--- "a[" raises no error until a line starts with "a". This walks the whole
--- pattern as Lua's matcher does and returns the error it would raise.
---@param pattern string
---@return string|nil
function M.pattern_error(pattern)
  local n = #pattern
  local i = pattern:sub(1, 1) == "^" and 2 or 1
  local captures = 0 -- captures started
  local open = {} -- unfinished captures, innermost last
  local closed = {} -- closed captures, by number
  local err
  while i <= n do
    local c, d = pattern:sub(i, i), pattern:sub(i + 1, i + 1)
    if c == "(" then
      if captures == 32 then
        return "too many captures"
      end
      captures = captures + 1
      if d == ")" then -- position capture
        closed[captures] = true
        i = i + 2
      else
        table.insert(open, captures)
        i = i + 1
      end
    elseif c == ")" then
      if #open == 0 then
        return "invalid pattern capture"
      end
      closed[table.remove(open)] = true
      i = i + 1
    elseif c == "$" and i == n then
      i = i + 1
    elseif c == "%" and d == "b" then
      if i + 3 > n then
        return "unbalanced pattern"
      end
      i = i + 4
    elseif c == "%" and d == "f" then
      if pattern:sub(i + 2, i + 2) ~= "[" then
        return "missing '[' after '%f' in pattern"
      end
      i = set_end(pattern, i + 2)
      if not i then
        return "malformed pattern (missing ']')"
      end
    elseif c == "%" and d:match("^%d$") then
      if not closed[tonumber(d)] then
        return "invalid capture index"
      end
      i = i + 2
    else
      i, err = class_end(pattern, i)
      if not i then
        return err
      end
    end
  end
  if #open > 0 then
    return "unfinished capture"
  end
  return nil
end

--- The removed options (keys of M.removed) that `user_config` sets, sorted.
---@param user_config table
---@return string[]
function M.removed_options(user_config)
  local found = {}
  for path in pairs(M.removed) do
    local value = user_config
    for _, key in ipairs(vim.split(path, ".", { plain = true })) do
      if type(value) == "table" then
        value = value[key]
      else
        value = nil
      end
    end
    if value ~= nil then
      table.insert(found, path)
    end
  end
  table.sort(found)
  return found
end

--- Why `val` cannot be the detection pattern `name`, or nil if it can.
---@param name string The option's name, such as "detection.patterns.own"
---@param val any
---@return string|nil
local function check_pattern(name, val)
  if type(val) ~= "string" then
    return name .. " must be a string, or false to turn the pattern off"
  end
  -- An empty pattern matches every line, so every markdown file would be MyST
  if val == "" then
    return name .. " must not be empty"
  end
  -- A malformed pattern would raise an error each time a markdown file opens
  local err = M.pattern_error(val)
  if err then
    return string.format("%s is not a valid Lua pattern (%s): %s", name, err, val)
  end
  -- Checked after the pattern is known to be valid, so this cannot raise
  if (""):find(val) then
    return string.format(
      "%s matches an empty line, which would make nearly every markdown file MyST: %s",
      name,
      val
    )
  end
  return nil
end

--- Validate user-supplied configuration before merging
---@param user_config table Configuration to validate
---@return boolean, string|nil Valid, error message
function M.validate(user_config)
  if type(user_config) ~= "table" then
    return false, "configuration must be a table"
  end

  -- Validate debug flag
  if user_config.debug ~= nil and type(user_config.debug) ~= "boolean" then
    return false, "debug must be a boolean"
  end

  -- Validate filetype
  if
    user_config.filetype ~= nil
    and user_config.filetype ~= "myst"
    and user_config.filetype ~= "markdown"
  then
    return false, 'filetype must be "myst" or "markdown"'
  end

  -- Validate detection. `~= nil` rather than a truthiness test, so that `false`
  -- is rejected instead of skipped.
  if user_config.detection ~= nil and type(user_config.detection) ~= "table" then
    return false, "detection must be a table"
  end

  -- Validate detection.scan_lines
  if user_config.detection and user_config.detection.scan_lines ~= nil then
    local sl = user_config.detection.scan_lines
    if type(sl) ~= "number" or sl <= 0 or sl ~= math.floor(sl) then
      return false, "detection.scan_lines must be a positive integer"
    end
  end

  -- Validate detection.patterns
  if user_config.detection and user_config.detection.patterns ~= nil then
    local p = user_config.detection.patterns
    if type(p) ~= "table" then
      return false, "detection.patterns must be a table"
    end
    for key, val in pairs(p) do
      local name = "detection.patterns." .. tostring(key)
      -- false turns that pattern off
      if val ~= false then
        local err = check_pattern(name, val)
        if err then
          return false, err
        end
      end
    end
  end

  return true, nil
end

return M
