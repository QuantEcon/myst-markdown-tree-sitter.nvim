--- MyST Markdown Tree-sitter Plugin
--- Main entry point for the plugin
local M = {}

-- Import modules
local config = require("myst-markdown.config")
local utils = require("myst-markdown.utils")
local filetype = require("myst-markdown.filetype")
local highlighting = require("myst-markdown.highlighting")
local commands = require("myst-markdown.commands")

--- Plugin version (single source of truth in version.lua)
M.version = require("myst-markdown.version")

--- Whether setup() has already been called at least once.
local _setup_done = false

--- Removed options setup() has already warned about this session.
local _warned_removed = {}

--- Setup function for the MyST markdown plugin.
--- Can be called multiple times safely; autocmds are recreated via augroups.
---@param opts table|nil User configuration options
function M.setup(opts)
  -- Stop on Neovim older than 0.11, before changing anything
  if not utils.check_version(0, 11, 0) then
    local v = vim.version()
    utils.error(
      ("myst-markdown-tree-sitter.nvim needs Neovim 0.11 or later; this is %d.%d.%d"):format(
        v.major,
        v.minor,
        v.patch
      )
    )
    return
  end

  -- Merge user configuration with defaults
  local valid, err = config.validate(opts or {})
  if not valid then
    utils.error("Invalid configuration: " .. err)
    return
  end

  for _, path in ipairs(config.removed_options(opts or {})) do
    if not _warned_removed[path] then
      _warned_removed[path] = true
      utils.warn(
        path
          .. " has been removed and does nothing ("
          .. config.removed[path]
          .. "): remove it from your setup() options"
      )
    end
  end

  config.merge(opts)

  -- Propagate the debug flag to utils so we avoid pcall(require) on every
  -- debug() call.
  utils._debug_enabled = config.get_value("debug") or false

  utils.debug("Configuration loaded")

  -- Setup highlighting autocmd for myst filetype (idempotent via augroup)
  highlighting.setup_filetype_autocmd()

  -- Code-cell language aliases; plugin/ registers them too, but setup() may run
  -- where plugin/ scripts were not loaded.
  require("myst-markdown.languages").register()

  -- Setup user commands (idempotent — nvim_create_user_command overwrites)
  commands.setup()

  _setup_done = true
  utils.debug("MyST Markdown plugin initialized (v" .. M.version .. ")")
end

--- Check whether setup() has been called
---@return boolean
function M.is_setup()
  return _setup_done
end

-- Export sub-modules for advanced use
M.config = config
M.utils = utils
M.filetype = filetype
M.highlighting = highlighting
M.commands = commands

return M
