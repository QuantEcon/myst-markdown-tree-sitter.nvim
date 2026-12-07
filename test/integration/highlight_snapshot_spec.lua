-- How MyST files are highlighted, compared with committed snapshots.
--
-- Each fixture in test/fixtures/highlight/ is opened the way a user opens it,
-- and the tree-sitter captures at every byte are compared with
-- test/snapshots/<fixture>.txt (format: test/snapshot.lua). A change in which
-- highlight groups any text gets fails here, even when the injected language
-- stays the same. After an intended change, run `make update-snapshots` and
-- review the snapshot diff.

local helpers = require("helpers")
local snapshot = require("snapshot")

local MYST_FIXTURE = "myst"

describe("highlight snapshots", function()
  it("cover every documented alias, code directive and math form", function()
    local text = table.concat(vim.fn.readfile(snapshot.fixture_path(MYST_FIXTURE)), "\n")
    local function has(needle)
      return text:find(needle, 1, true) ~= nil
    end
    for _, case in ipairs(helpers.code_cell_aliases) do
      assert.is_true(has("```{code-cell} " .. case[1] .. "\n"), "no {code-cell} " .. case[1])
    end
    for _, directive in ipairs(helpers.code_directives) do
      assert.is_true(has("```{" .. directive .. "} "), "no {" .. directive .. "} block")
    end
    for _, needle in ipairs({ "```{math}\n", "\n$$\n", "```latex\n" }) do
      assert.is_true(has(needle), "no " .. vim.inspect(needle))
    end
  end)

  it("has one snapshot per fixture", function()
    local fixtures = snapshot.fixtures()
    assert.is_true(vim.tbl_contains(fixtures, MYST_FIXTURE))
    local snapshots = {}
    for _, path in ipairs(vim.fn.glob(snapshot.snapshots_dir .. "/*.txt", false, true)) do
      table.insert(snapshots, vim.fn.fnamemodify(path, ":t:r"))
    end
    table.sort(snapshots)
    assert.same(fixtures, snapshots)
  end)

  for _, name in ipairs(snapshot.fixtures()) do
    it(("highlights %s.md as in its snapshot"):format(name), function()
      for _, lang in ipairs(helpers.parsers) do
        if not helpers.require_parser(lang) then
          return
        end
      end
      local expected = snapshot.read(name)
      assert(
        expected,
        ("no snapshot %s: run `make update-snapshots`"):format(snapshot.snapshot_path(name))
      )
      local actual = snapshot.dump(name)
      if actual ~= expected then
        -- Other queries or parsers change the dump without any change here.
        local mismatches = helpers.pin_mismatches()
        local cause = #mismatches == 0 and ""
          or ("\nNot at the pinned revisions, which may explain the difference:\n%s\n"):format(
            table.concat(mismatches, "\n")
          )
        error(
          ("highlighting of %s differs from %s. If the change is intended, run `make update-snapshots` and review the diff.\n%s%s"):format(
            snapshot.fixture_path(name),
            snapshot.snapshot_path(name),
            cause,
            vim.diff(expected, actual, { ctxlen = 3 })
          ),
          0
        )
      end
    end)
  end
end)
