-- Filetype detection for MyST markdown files
-- This file is loaded automatically by Neovim before plugins.
-- We use vim.filetype.add() for early detection, then the main plugin
-- setup() adds additional autocmds with caching support.

-- Before Neovim 0.11 the plugin does nothing, so .md files stay markdown.
if vim.fn.has("nvim-0.11") == 0 then
  return
end

vim.filetype.add({
  extension = {
    md = function(path, bufnr)
      -- vim.filetype.match() without a buffer (a filename alone, or a
      -- filename with contents) passes bufnr -1 and drops the result if this
      -- function errors. With no lines to read, a .md file is markdown.
      if not bufnr or bufnr < 0 or not vim.api.nvim_buf_is_valid(bufnr) then
        return "markdown"
      end

      -- Check first 50 lines for MyST patterns
      local lines = vim.api.nvim_buf_get_lines(bufnr, 0, 50, false)
      for _, line in ipairs(lines) do
        if
          line:match("^```{code%-cell}")
          or line:match("^```{[%w%-_]+}")
          or line:match("^{[%w%-_]+}")
        then
          return "myst"
        end
      end
      return "markdown"
    end,
  },
})
