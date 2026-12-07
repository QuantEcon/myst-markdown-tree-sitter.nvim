-- MyST filetype plugin: a MyST buffer behaves like a markdown buffer.
-- Loaded when the filetype is set to 'myst'.

-- Only do this when not done yet for this buffer
if vim.b.did_ftplugin then
  return
end

-- markdown.lua calls vim.treesitter.start(), which needs the myst -> markdown
-- parser mapping. plugin/myst-markdown.lua registers it at startup; register it
-- here too in case that file hasn't been sourced yet (Neovim >= 0.9).
if vim.treesitter.language and vim.treesitter.language.register then
  pcall(vim.treesitter.language.register, "markdown", "myst")
end

-- Load markdown's filetype plugins the way Neovim's ftplugin.vim loads a
-- filetype's own, and as ftplugin/cpp.vim loads C's: markdown.vim (comments,
-- formatlistpat, ]] and [[), markdown.lua where Neovim has one (tree-sitter,
-- gO, ]] and [[), and users' ftplugin/markdown_*, ftplugin/markdown/* and
-- after/ftplugin/markdown.{vim,lua}. Each adds its own b:undo_ftplugin steps.
-- "[.]" in the first pattern makes it a wildcard on Windows.
vim.cmd(
  "runtime! ftplugin/markdown[.]{vim,lua} ftplugin/markdown_*.{vim,lua}"
    .. " ftplugin/markdown/*.{vim,lua}"
)

-- Start tree-sitter highlighting where markdown's plugins didn't (Neovim
-- versions whose markdown.lua doesn't call vim.treesitter.start()). A missing
-- parser leaves the buffer without highlighting instead of raising an error.
local buf = vim.api.nvim_get_current_buf()
if vim.treesitter.start and not vim.treesitter.highlighter.active[buf] then
  pcall(vim.treesitter.start, buf, "markdown")
end
