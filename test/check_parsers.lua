-- Check that every parser the tests need (test/helpers.lua) loads, with a
-- highlights query: injected code is highlighted only through that query. Then
-- check that nvim-treesitter is at the commit in test/nvim-treesitter.rev and
-- each parser at the revision that commit pins, as in CI: the highlight
-- snapshots record those queries and parsers.
--
--   nvim --headless -l test/check_parsers.lua    (or: make check-parsers)
--
-- Prints one line per check and exits non-zero if any of them fails.

package.path = vim.fn.fnamemodify(arg[0], ":p:h") .. "/?.lua;" .. package.path
local helpers = require("helpers")
local parsers = helpers.parsers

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

local mismatches = helpers.pin_mismatches()
for _, mismatch in ipairs(mismatches) do
  say("FAIL  " .. mismatch)
end
if #mismatches == 0 then
  say(
    ("ok    nvim-treesitter %s and its parser revisions"):format(
      helpers.nvim_treesitter_rev():sub(1, 7)
    )
  )
end

if #failed > 0 or #mismatches > 0 then
  if #failed > 0 then
    say(("check_parsers: %d failed to load: %s"):format(#failed, table.concat(failed, ", ")))
  end
  if #mismatches > 0 then
    say('check_parsers: not at the pinned revisions (CONTRIBUTING.md, "Setting up")')
  end
  os.exit(1)
end
say(("check_parsers: all %d parsers load, at the pinned revisions"):format(#parsers))
