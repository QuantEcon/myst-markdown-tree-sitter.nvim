-- Open FILE, let filetype detection and the ftplugins run, then write Neovim's
-- own HTML rendering of the window (require("tohtml")) to OUT. With CMD set,
-- run that Ex command after opening FILE (e.g. "checkhealth myst-markdown") and
-- render the window it leaves, without line numbers.
--
-- Prints one status line about FILE's buffer: the output name, its filetype,
-- whether a tree-sitter highlighter is active, and every language parsed in it
-- (the injected ones included). Check it before trusting a screenshot.
local file, out, cmd = vim.env.FILE, vim.env.OUT, vim.env.CMD or ""

vim.cmd("edit " .. vim.fn.fnameescape(file))
vim.wait(200)
local buf = vim.api.nvim_get_current_buf()
local active = vim.treesitter.highlighter.active[buf] ~= nil
local langs = {}
if active then
  local parser = vim.treesitter.get_parser(buf)
  parser:parse(true)
  parser:for_each_tree(function(_, ltree)
    langs[ltree:lang()] = true
  end)
end
local ft = vim.bo[buf].filetype

if cmd ~= "" then
  -- silent: headless Neovim prints progress messages (e.g. :checkhealth's) to
  -- stdout, into the middle of the status line.
  vim.cmd("silent " .. cmd)
  vim.wait(500)
end
vim.cmd("redraw")
local html = require("tohtml").tohtml(0, {
  title = false,
  number_lines = cmd == "",
  font = "JetBrains Mono",
})
vim.fn.writefile(html, out)

local names = vim.tbl_keys(langs)
table.sort(names)
io.stdout:write(
  ("%s ft=%s ts=%s langs=%s%s\n"):format(
    vim.fs.basename(out),
    ft,
    tostring(active),
    table.concat(names, ","),
    cmd ~= "" and (" cmd=" .. cmd) or ""
  )
)
