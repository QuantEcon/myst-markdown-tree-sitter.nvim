-- Prototype: compare how fixture.md is highlighted with a reference file.
--
--   MINI=<path to mini.nvim> nvim --headless -l proto.lua screen <ref> [--update]
--   MINI=<path to mini.nvim> nvim --headless -l proto.lua groups <ref> [--update]
--
-- Both modes open fixture.md in a fresh child Neovim (mini.test's child: --clean,
-- plus this plugin and the installed parsers on 'runtimepath') with setup()
-- called. `screen` takes mini.test's screenshot: every cell's character and an
-- attribute id, ids numbered by first appearance. `groups` dumps, for every byte
-- of every line, the tree-sitter highlight groups vim.inspect_pos() reports
-- (minus private and spell captures), run-length encoded. Exits non-zero when
-- the result differs from <ref>;
-- --update rewrites <ref>.

local mode, ref, update = arg[1], arg[2], arg[3] == "--update"
assert(mode == "screen" or mode == "groups", "mode: screen or groups")
assert(ref, "reference path required")

local here = vim.fn.fnamemodify(arg[0], ":p:h")
local repo = vim.fn.fnamemodify(here, ":h:h")
vim.opt.rtp:append(assert(vim.env.MINI, "set MINI to a mini.nvim checkout"))
local MiniTest = require("mini.test")

local child = MiniTest.new_child_neovim()
child.start({
  "--cmd",
  "set rtp^=" .. repo,
  "--cmd",
  "set rtp+=" .. vim.fn.stdpath("data") .. "/site",
})
child.o.lines, child.o.columns = 22, 50
child.o.laststatus, child.o.ruler, child.o.showcmd = 0, false, false
child.lua('require("myst-markdown").setup()')
child.cmd("silent edit " .. here .. "/fixture.md")
child.lua("vim.treesitter.get_parser(0):parse(true)")

local function fail(msg)
  io.stderr:write(msg, "\n")
  child.stop()
  os.exit(1)
end

if mode == "screen" then
  local shot = child.get_screenshot()
  child.stop()
  if update or vim.fn.filereadable(ref) == 0 then
    -- reference_screenshot() can create the file too, but only inside a
    -- mini.test case; outside one, write it the same way it would.
    vim.fn.writefile(vim.split(tostring(shot), "\n"), ref)
    io.stdout:write("wrote " .. ref, "\n")
    os.exit(0)
  end
  local ok, err = pcall(MiniTest.expect.reference_screenshot, shot, ref)
  if not ok then
    fail(tostring(err))
  end
  io.stdout:write("matches " .. ref, "\n")
  os.exit(0)
end

local dump = child.lua([[
  local out = {}
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for row, line in ipairs(lines) do
    table.insert(out, ("%2d| %s"):format(row, line))
    local prev, start = nil, 0
    local function flush(last)
      if prev and prev ~= "" then
        table.insert(out, ("      %d-%d %s"):format(start, last, prev))
      end
    end
    for col = 0, #line - 1 do
      local pos = vim.inspect_pos(0, row - 1, col, {
        syntax = false, extmarks = false, semantic_tokens = false, treesitter = true,
      })
      local groups = {}
      for _, item in ipairs(pos.treesitter) do
        -- Skip captures that never colour text: private ones (@_lang) and the
        -- spell-checking markers.
        local name = item.hl_group
        if not (name:match("^@_") or name:match("^@spell") or name:match("^@nospell")) then
          table.insert(groups, name)
        end
      end
      local key = table.concat(groups, " ")
      if key ~= prev then
        flush(col - 1)
        prev, start = key, col
      end
    end
    flush(#line - 1)
  end
  return table.concat(out, "\n") .. "\n"
]])
child.stop()

if update or vim.fn.filereadable(ref) == 0 then
  vim.fn.writefile(vim.split(dump, "\n", { plain = true }), ref, "b")
  io.stdout:write("wrote " .. ref, "\n")
  os.exit(0)
end
local reference = table.concat(vim.fn.readfile(ref, "b"), "\n")
if reference ~= dump then
  fail("highlight groups differ from " .. ref .. ":\n" .. vim.diff(reference, dump))
end
io.stdout:write("matches " .. ref, "\n")
