-- myst-markdown-tree-sitter.nvim
-- MyST Markdown plugin for Neovim with Tree-sitter support
--
-- This file is sourced automatically by Neovim. It maps the myst filetype to
-- the markdown parser and registers the code-cell language aliases, so MyST
-- buffers get tree-sitter highlighting (started by ftplugin/myst.lua) whether
-- or not setup() is called. setup() adds the rest: it checks the options and
-- adds a FileType autocmd that starts highlighting in myst buffers.

-- Everything below can run again without harm (each registration replaces
-- the same one), so there is no g:loaded_ guard.

-- Before Neovim 0.11 the plugin does nothing; setup() says why.
if vim.fn.has("nvim-0.11") == 0 then
  return
end

vim.treesitter.language.register("markdown", "myst")

-- Code-cell language aliases (ipython3, js, sh, ...) resolve to their parsers
-- whether or not setup() is called.
require("myst-markdown.languages").register()
