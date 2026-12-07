-- Filetype detection for MyST markdown files.
-- Neovim sources this file at startup (lazy.nvim does for a plugin with `ft`),
-- before setup() runs. Each markdown file that opens then goes to
-- lua/myst-markdown/filetype.lua, which reads the `detection` options as the
-- file opens. The module is required only then, so sourcing this file loads
-- nothing else.

-- Before Neovim 0.11 the plugin does nothing, so markdown files stay markdown.
if vim.fn.has("nvim-0.11") == 0 then
  return
end

--- vim.filetype.add() function: "myst", "markdown", or g:filetype_md
---@param path string
---@param bufnr integer
---@return string
local function myst_or_markdown(path, bufnr)
  -- A lookup without a buffer, such as vim.filetype.match({ filename = "x.md" }),
  -- has no lines to read, so it is markdown (or g:filetype_md, as in Neovim's own
  -- detection). Answer it before the require: with a module loader such as
  -- lazy.nvim's, requiring the module loads the plugin.
  if not bufnr or bufnr < 0 or not vim.api.nvim_buf_is_valid(bufnr) then
    return vim.g.filetype_md or "markdown"
  end
  -- Without the module (a plugin manager that sources ftdetect/ before putting
  -- the plugin on 'runtimepath'), a markdown file is markdown.
  local ok, filetype = pcall(require, "myst-markdown.filetype")
  if not ok then
    return vim.g.filetype_md or "markdown"
  end
  return filetype.match(path, bufnr)
end

-- The extensions Neovim gives the markdown filetype
local extension = {}
for _, ext in ipairs({ "md", "markdown", "mdown", "mdwn", "mkd", "mkdn" }) do
  extension[ext] = myst_or_markdown
end

vim.filetype.add({ extension = extension })
