--- User commands module for MyST Markdown
local M = {}
local utils = require("myst-markdown.utils")
local config = require("myst-markdown.config")
local version = require("myst-markdown.version")

--- Describe the installed nvim-treesitter, recognising both of its branches
---@return string
local function treesitter_description()
  local branch = utils.treesitter_branch()
  if branch then
    return "installed (" .. branch .. " branch)"
  end
  return "not found (optional)"
end

--- Describe whether a parser can be loaded
---@param lang string|nil
---@return string
local function parser_description(lang)
  if not lang then
    return "none"
  end
  return lang .. (utils.has_parser(lang) and " (installed)" or " (not installed)")
end

--- Show comprehensive MyST debugging information
function M.debug_myst()
  local buf = vim.api.nvim_get_current_buf()
  local filetype = vim.bo[buf].filetype
  -- Whether a highlighter is attached, read without creating a parser
  local active, active_lang = utils.ts_highlighter(buf)
  local myst_injections = utils.myst_query_loaded("injections")

  local lines_out = {
    "=== MyST Debug Information ===",
    "Current filetype: " .. filetype,
    "nvim-treesitter: " .. treesitter_description(),
    "Parser for filetype: " .. parser_description(vim.treesitter.language.get_lang(filetype)),
    "Active highlighter: " .. (active and (active_lang or "unknown language") or "none"),
  }

  local ok, markdown_highlights = pcall(vim.treesitter.query.get, "markdown", "highlights")
  table.insert(
    lines_out,
    "Markdown highlight queries loaded: " .. tostring(ok and markdown_highlights ~= nil)
  )
  table.insert(lines_out, "MyST injection queries loaded: " .. tostring(myst_injections))

  table.insert(lines_out, "")
  table.insert(lines_out, "Highlighting Status:")
  if active then
    table.insert(
      lines_out,
      "  ✓ Tree-sitter highlighter active (" .. (active_lang or "unknown language") .. ")"
    )
  else
    table.insert(lines_out, "  ✗ No tree-sitter highlighter attached to this buffer")
  end

  -- Overall assessment
  if active and myst_injections then
    table.insert(lines_out, "")
    table.insert(
      lines_out,
      "✓ Highlighting should be working (highlighter + MyST injection queries loaded)"
    )
  elseif not active then
    table.insert(lines_out, "")
    table.insert(lines_out, "✗ Highlighting NOT working — no tree-sitter highlighter")
    table.insert(lines_out, "")
    table.insert(lines_out, "Diagnostic suggestions:")
    table.insert(lines_out, "  - Check that the markdown parser is installed (:MystInfo)")
    table.insert(lines_out, "  - Try reopening the file")
  else
    table.insert(lines_out, "")
    table.insert(lines_out, "⚠ Highlighter active, but MyST injection queries are not loaded")
    table.insert(lines_out, "  - Check that this plugin is on 'runtimepath'")
  end

  -- Check first few lines for MyST patterns
  table.insert(lines_out, "")
  local buf_lines = utils.get_buf_lines(buf, 0, 10) or {}
  local has_myst_patterns = false

  for i, line in ipairs(buf_lines) do
    if line:match("^```{code%-cell}") or line:match("^```{[%w%-_]+}") then
      table.insert(lines_out, "MyST pattern found on line " .. i .. ": " .. line)
      has_myst_patterns = true
    end
  end

  if not has_myst_patterns then
    table.insert(lines_out, "No MyST patterns found in first 10 lines")
  end

  -- Show configuration
  table.insert(lines_out, "")
  table.insert(lines_out, "Configuration:")
  table.insert(lines_out, "  Scan lines: " .. tostring(config.get_value("detection.scan_lines")))
  table.insert(
    lines_out,
    "  Cache enabled: " .. tostring(config.get_value("performance.cache_enabled"))
  )

  table.insert(lines_out, "Buffer name: " .. (vim.api.nvim_buf_get_name(buf) or "unnamed"))
  table.insert(lines_out, "=== End Debug Info ===")

  print(table.concat(lines_out, "\n"))
end

--- Show quick MyST status check
function M.status_myst()
  local buf = vim.api.nvim_get_current_buf()
  local filetype = vim.bo[buf].filetype

  local lines_out = { "=== MyST Status ===" }
  table.insert(lines_out, "Filetype: " .. filetype)

  if filetype == "myst" then
    table.insert(lines_out, "✓ File detected as MyST")
  else
    table.insert(lines_out, "✗ File not detected as MyST")
  end

  -- Whether a highlighter is attached, read without creating a parser
  local active, active_lang = utils.ts_highlighter(buf)
  if active then
    table.insert(
      lines_out,
      "✓ Tree-sitter highlighting active (" .. (active_lang or "unknown language") .. ")"
    )
  else
    table.insert(lines_out, "✗ Tree-sitter highlighting not active")
  end

  if utils.myst_query_loaded("injections") then
    table.insert(lines_out, "✓ MyST injection queries loaded")
  else
    table.insert(lines_out, "✗ MyST injection queries not loaded")
  end

  table.insert(lines_out, "nvim-treesitter: " .. treesitter_description())

  -- Check for MyST content
  local filetype_mod = require("myst-markdown.filetype")
  local has_myst_content = filetype_mod.detect_myst(buf)

  if has_myst_content then
    table.insert(lines_out, "✓ MyST content detected in buffer")
  else
    table.insert(lines_out, "? No obvious MyST content found (check full file)")
  end

  table.insert(lines_out, "==================")
  print(table.concat(lines_out, "\n"))
end

--- Show plugin information
function M.info()
  local nvim_version = vim.version()
  local nvim_str =
    string.format("%d.%d.%d", nvim_version.major, nvim_version.minor, nvim_version.patch)

  local lines_out = {
    "=== MyST Markdown Plugin ===",
    "Version: " .. version,
    "Neovim version: " .. nvim_str,
    "nvim-treesitter: " .. treesitter_description(),
    "Markdown parser available: " .. tostring(utils.has_parser("markdown")),
    "Markdown inline parser available: " .. tostring(utils.has_parser("markdown_inline")),
    "",
    "Commands:",
    "  :MystDebug  — Show detailed debugging information",
    "  :MystStatus — Show quick status check",
    "  :MystInfo   — Show this information",
    "",
    "Configuration:",
    "  See :help myst-markdown for configuration options",
    "===========================",
  }
  print(table.concat(lines_out, "\n"))
end

--- Setup all user commands.
--- Safe to call multiple times — nvim_create_user_command overwrites existing
--- commands with the same name.
function M.setup()
  -- :MystDebug, :MystStatus and :MystInfo are deprecated in favour of
  -- :checkhealth myst-markdown, and will be removed in v0.7.0 (#98): each runs
  -- it and prints a deprecation note.
  local function deprecated(name)
    vim.api.nvim_create_user_command(name, function()
      local ok, err = pcall(vim.cmd, "checkhealth myst-markdown")
      if ok then
        -- From Neovim 0.13 (nightly), :checkhealth fills its buffer on later event-loop
        -- turns and sets filetype=checkhealth when it is done. Wait for that.
        local buf = vim.api.nvim_get_current_buf()
        vim.wait(2000, function()
          return not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype == "checkhealth"
        end)
      end
      -- The note follows the report because :checkhealth's progress messages
      -- would replace a note printed before it. Short enough for one line.
      utils.warn(":" .. name .. " will be removed in v0.7.0: use :checkhealth myst-markdown")
      if not ok then
        error(err, 0)
      end
    end, { desc = "Deprecated, will be removed in v0.7.0: runs :checkhealth myst-markdown" })
  end

  deprecated("MystDebug")
  deprecated("MystStatus")
  deprecated("MystInfo")

  utils.debug("User commands registered")
end

return M
