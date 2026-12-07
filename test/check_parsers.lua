-- Check that every parser the tests need (test/helpers.lua) loads, with a
-- highlights query: injected code is highlighted only through that query.
--
--   nvim --headless -l test/check_parsers.lua    (or: make check-parsers)
--
-- Prints one line per parser and exits non-zero if any of them fails.

package.path = vim.fn.fnamemodify(arg[0], ":p:h") .. "/?.lua;" .. package.path
local parsers = require("helpers").parsers

local function say(line)
  io.stdout:write(line, "\n")
end

local failed = {}
for _, lang in ipairs(parsers) do
  local ok, err = pcall(function()
    vim.treesitter.language.inspect(lang)
    assert(vim.treesitter.query.get(lang, "highlights"), "no highlights query")
  end)
  if ok then
    say(("ok    %s"):format(lang))
  else
    say(("FAIL  %s: %s"):format(lang, err))
    table.insert(failed, lang)
  end
end

if #failed > 0 then
  say(("check_parsers: %d failed: %s"):format(#failed, table.concat(failed, ", ")))
  os.exit(1)
end
say(("check_parsers: all %d parsers load"):format(#parsers))
