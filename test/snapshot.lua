-- Highlight snapshots: what tree-sitter highlighting a fixture gets, as text.
--
-- For every line of a fixture, dump() lists the tree-sitter captures that
-- vim.treesitter.get_captures_at_pos() reports at each byte, as
-- `@<capture>.<lang>`, with `(<priority>)` when the query sets one. Runs of
-- bytes with the same captures share one line: `<first>-<last> <captures>`.
-- These are the highlight groups Neovim draws with. Captures that never colour
-- text are left out: private ones (`@_lang`) and the spell markers.
--
-- test/integration/highlight_snapshot_spec.lua compares the dump of every
-- fixture in test/fixtures/highlight/ with test/snapshots/<name>.txt.
-- `make update-snapshots` rewrites the snapshots (M.update_all).

local M = {}

M.fixtures_dir = "test/fixtures/highlight"
M.snapshots_dir = "test/snapshots"

--- Fixture names (without .md), sorted.
---@return string[]
function M.fixtures()
  local names = {}
  for _, path in ipairs(vim.fn.glob(M.fixtures_dir .. "/*.md", false, true)) do
    table.insert(names, vim.fn.fnamemodify(path, ":t:r"))
  end
  table.sort(names)
  return names
end

---@param name string
---@return string
function M.fixture_path(name)
  return M.fixtures_dir .. "/" .. name .. ".md"
end

---@param name string
---@return string
function M.snapshot_path(name)
  return M.snapshots_dir .. "/" .. name .. ".txt"
end

--- Whether a capture is left out of the dump.
---@param capture string
---@return boolean
local function skipped(capture)
  return capture:sub(1, 1) == "_" or capture == "spell" or capture == "nospell"
end

--- The captures at one position, as one string.
---@param buf integer
---@param row integer 0-based
---@param col integer 0-based byte
---@return string
local function captures_at(buf, row, col)
  local names = {}
  for _, c in ipairs(vim.treesitter.get_captures_at_pos(buf, row, col)) do
    if not skipped(c.capture) then
      local name = "@" .. c.capture .. "." .. c.lang
      local priority = c.metadata and c.metadata.priority
      if priority then
        name = name .. "(" .. priority .. ")"
      end
      table.insert(names, name)
    end
  end
  return table.concat(names, " ")
end

--- Open the fixture `name` the way a user would, and return the dump of its
--- highlighting. Errors if a MyST buffer has no tree-sitter highlighter.
---@param name string
---@return string
function M.dump(name)
  local path = M.fixture_path(name)
  vim.cmd("silent edit " .. vim.fn.fnameescape(path))
  local buf = vim.api.nvim_get_current_buf()
  local filetype = vim.bo[buf].filetype
  local highlighter = vim.treesitter.highlighter.active[buf]
  if not highlighter and filetype == "markdown" then
    -- Neovim starts tree-sitter in markdown buffers from 0.12. On 0.11 users
    -- start it themselves, as here; in MyST buffers this plugin starts it.
    vim.treesitter.start(buf)
    highlighter = vim.treesitter.highlighter.active[buf]
  end
  if not highlighter then
    vim.cmd("bwipeout! " .. buf)
    error(("no tree-sitter highlighter in %s (filetype %s)"):format(path, filetype), 2)
  end
  highlighter.tree:parse(true)

  local out = {
    ("# %s (filetype %s): tree-sitter captures per line, as byte ranges."):format(path, filetype),
    "# Regenerate with `make update-snapshots` after an intended change, and review the diff.",
  }
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for row, line in ipairs(lines) do
    table.insert(out, ("%3d| %s"):format(row, line))
    local prev, start = nil, 0
    local function flush(last)
      if prev and prev ~= "" then
        table.insert(out, ("     %d-%d %s"):format(start, last, prev))
      end
    end
    for col = 0, #line - 1 do
      local key = captures_at(buf, row - 1, col)
      if key ~= prev then
        flush(col - 1)
        prev, start = key, col
      end
    end
    flush(#line - 1)
  end
  vim.cmd("bwipeout! " .. buf)
  return table.concat(out, "\n") .. "\n"
end

--- The committed snapshot of `name`, or nil if there is none.
---@param name string
---@return string|nil
function M.read(name)
  local path = M.snapshot_path(name)
  if vim.fn.filereadable(path) == 0 then
    return nil
  end
  return table.concat(vim.fn.readfile(path, "b"), "\n")
end

--- Write the snapshot of `name`.
---@param name string
---@param text string
function M.write(name, text)
  vim.fn.mkdir(M.snapshots_dir, "p")
  vim.fn.writefile(vim.split(text, "\n", { plain = true }), M.snapshot_path(name), "b")
end

--- Rewrite every snapshot from its fixture, and delete snapshots whose
--- fixture is gone. Exits Neovim: 0 on success, 1 with the error on stderr.
function M.update_all()
  local ok, err = pcall(function()
    -- A snapshot taken without a parser would record its code as unhighlighted.
    local helpers = require("helpers")
    for _, lang in ipairs(helpers.parsers) do
      if not helpers.has_parser(lang) then
        error(lang .. " parser not installed: run `make install-parsers` first")
      end
    end
    -- CI compares the snapshots at the pinned nvim-treesitter and parsers.
    local mismatches = helpers.pin_mismatches()
    if #mismatches > 0 then
      error(
        "not at the pinned revisions (test/nvim-treesitter.rev):\n"
          .. table.concat(mismatches, "\n")
      )
    end
    local keep = {}
    for _, name in ipairs(M.fixtures()) do
      M.write(name, M.dump(name))
      keep[M.snapshot_path(name)] = true
      io.stdout:write("wrote " .. M.snapshot_path(name) .. "\n")
    end
    for _, path in ipairs(vim.fn.glob(M.snapshots_dir .. "/*.txt", false, true)) do
      if not keep[path] then
        vim.fn.delete(path)
        io.stdout:write("deleted " .. path .. "\n")
      end
    end
  end)
  if not ok then
    io.stderr:write(tostring(err) .. "\n")
    vim.cmd("cquit 1")
  end
  vim.cmd("qall!")
end

return M
