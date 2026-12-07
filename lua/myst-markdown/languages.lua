--- Tree-sitter language names for MyST code cells.
---
--- queries/markdown/injections.scm injects the word after `{code-cell}` as the
--- cell's language. Neovim resolves that word as a parser name or as a
--- filetype registered with vim.treesitter.language.register(), so each
--- documented alias that is not a parser name is registered here. This runs from
--- plugin/myst-markdown.lua at startup, so code cells highlight without setup().
local M = {}

--- Parser name -> code-cell words that should use it.
---@type table<string, string[]>
M.aliases = {
  python = { "python3", "ipython", "ipython3" },
  javascript = { "js" },
  typescript = { "ts" },
  bash = { "sh" },
}

--- Register every alias in M.aliases. Safe to call more than once.
---@return boolean registered false when this Neovim has no language.register()
function M.register()
  local language = vim.treesitter.language
  if not (language and language.register) then
    return false
  end
  for lang, words in pairs(M.aliases) do
    language.register(lang, words)
  end
  return true
end

return M
