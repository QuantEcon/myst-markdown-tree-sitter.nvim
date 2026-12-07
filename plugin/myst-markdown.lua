-- myst-markdown-tree-sitter.nvim
-- MyST Markdown plugin for Neovim with Tree-sitter support
--
-- This file is sourced automatically by Neovim. It maps the myst filetype to
-- the markdown parser and registers the code-cell language aliases, so MyST
-- buffers get tree-sitter highlighting (started by ftplugin/myst.lua) whether
-- or not setup() is called. setup() adds the configurable parts: the filetype
-- autocmds and the user commands.

if vim.g.loaded_myst_markdown then
  return
end
vim.g.loaded_myst_markdown = 1

-- Neovim >= 0.9. On 0.8, setup() maps the filetype through nvim-treesitter.
if vim.treesitter.language and vim.treesitter.language.register then
  pcall(vim.treesitter.language.register, "markdown", "myst")
end

-- Code-cell language aliases (ipython3, js, sh, ...) resolve to their parsers
-- whether or not setup() is called.
require("myst-markdown.languages").register()
