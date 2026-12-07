--- Highlighting module for MyST Markdown
--- Maps the myst filetype to the markdown parser and starts tree-sitter
--- highlighting in myst buffers.
local M = {}
local utils = require("myst-markdown.utils")

--- Augroup name used for all highlighting autocmds
local AUGROUP = "MystMarkdownHighlighting"

--- Register the myst filetype to use the markdown parser.
local function register_parser_mapping()
  vim.treesitter.language.register("markdown", "myst")
  utils.debug("Registered myst -> markdown parser")
end

--- Setup tree-sitter highlighting for a single buffer
---@param buf number Buffer handle (0 = current buffer)
---@return boolean Whether setup succeeded
function M.setup_treesitter(buf)
  buf = buf or 0

  if not utils.is_valid_buffer(buf) then
    utils.warn("Invalid buffer for tree-sitter setup")
    return false
  end

  -- Ensure parser mapping is registered
  register_parser_mapping()

  -- ftplugin/myst.lua (through markdown.lua on newer Neovim) usually starts
  -- highlighting first. Starting again is at best a no-op; some Neovim
  -- versions attach a second highlighter whose callbacks are never removed.
  if utils.ts_highlighter(buf) then
    return true
  end

  -- Start tree-sitter highlighting with the markdown parser
  if not pcall(vim.treesitter.start, buf, "markdown") then
    utils.warn("Failed to start tree-sitter highlighting")
    return false
  end

  return true
end

--- Setup FileType autocmd that initialises highlighting for every myst buffer.
--- Uses an augroup so repeated calls to setup() are idempotent.
function M.setup_filetype_autocmd()
  local group = vim.api.nvim_create_augroup(AUGROUP, { clear = true })

  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "myst",
    callback = function(args)
      M.setup_treesitter(args.buf)
    end,
    desc = "Setup MyST tree-sitter highlighting on FileType event",
  })

  -- Also register the parser mapping eagerly so queries resolve before any
  -- FileType event fires (e.g. when ftdetect sets the filetype).
  register_parser_mapping()
end

return M
