-- MyST filetype plugin: a MyST buffer behaves like a markdown buffer.
-- Loaded when the filetype is set to 'myst'.

-- Only do this when not done yet for this buffer. Before Neovim 0.11 the
-- plugin does nothing (ftdetect/myst.lua doesn't set this filetype either).
if vim.b.did_ftplugin or vim.fn.has("nvim-0.11") == 0 then
  return
end

-- markdown.lua calls vim.treesitter.start() (from Neovim 0.12), which needs the
-- myst -> markdown parser mapping. plugin/myst-markdown.lua registers it at
-- startup; register it here too in case that file hasn't been sourced yet.
vim.treesitter.language.register("markdown", "myst")

-- Load markdown's filetype plugins the way Neovim's ftplugin.vim loads a
-- filetype's own, and as ftplugin/cpp.vim loads C's: markdown.vim (comments,
-- formatlistpat, ]] and [[), markdown.lua (gO, ]] and [[, and tree-sitter from
-- 0.12), and users' ftplugin/markdown_*, ftplugin/markdown/* and
-- after/ftplugin/markdown.{vim,lua}. Each adds its own b:undo_ftplugin steps.
-- "[.]" in the first pattern makes it a wildcard on Windows.
vim.cmd(
  "runtime! ftplugin/markdown[.]{vim,lua} ftplugin/markdown_*.{vim,lua}"
    .. " ftplugin/markdown/*.{vim,lua}"
)

-- Start tree-sitter highlighting where markdown's plugins didn't (Neovim 0.11,
-- whose markdown.lua doesn't), and stop it again when the filetype changes, as
-- markdown.lua's undo does from 0.12. A missing parser leaves the buffer
-- without highlighting instead of raising an error.
local buf = vim.api.nvim_get_current_buf()
if not vim.treesitter.highlighter.active[buf] and pcall(vim.treesitter.start, buf, "markdown") then
  vim.b.undo_ftplugin = (vim.b.undo_ftplugin or "") .. "\n call v:lua.vim.treesitter.stop()"
end
