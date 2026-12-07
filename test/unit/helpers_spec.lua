-- Tests for test/helpers.lua: a test that needs a missing parser fails under
-- CI and goes pending locally.

local helpers = require("helpers")

local MISSING = "myst_test_no_such_parser"

--- Run `fn` with the CI environment variable set to `value` (nil unsets it),
--- restoring it afterwards.
local function with_ci(value, fn)
  local saved = vim.env.CI
  vim.env.CI = value
  local ok, a, b = pcall(fn)
  vim.env.CI = saved
  if not ok then
    error(a, 0)
  end
  return a, b
end

describe("test helpers", function()
  it("lists every documented code-cell parser, markdown and LaTeX", function()
    for _, lang in ipairs({
      "markdown",
      "markdown_inline",
      "python",
      "javascript",
      "typescript",
      "bash",
      "r",
      "julia",
      "c",
      "cpp",
      "rust",
      "go",
      "latex",
    }) do
      assert.is_true(vim.tbl_contains(helpers.parsers, lang), lang .. " missing")
    end
  end)

  it("has_parser is true for an installed parser and false for a missing one", function()
    assert.is_true(helpers.has_parser("markdown"))
    assert.is_false(helpers.has_parser(MISSING))
  end)

  it("in_ci follows the CI environment variable", function()
    assert.is_true(with_ci("true", helpers.in_ci))
    assert.is_true(with_ci("1", helpers.in_ci))
    assert.is_false(with_ci(nil, helpers.in_ci))
    assert.is_false(with_ci("false", helpers.in_ci))
    assert.is_false(with_ci("0", helpers.in_ci))
  end)

  it("require_parser returns true for an installed parser, CI or not", function()
    assert.is_true(with_ci("true", function()
      return helpers.require_parser("markdown")
    end))
    assert.is_true(with_ci(nil, function()
      return helpers.require_parser("markdown")
    end))
  end)

  it("require_parser fails the test under CI when the parser is missing", function()
    local ok, err = with_ci("true", function()
      return pcall(helpers.require_parser, MISSING)
    end)
    assert.is_false(ok)
    assert.matches(MISSING .. " parser not installed", err)
  end)

  it("require_parser marks the test pending locally when the parser is missing", function()
    -- Stub plenary's pending() so this test does not itself report as pending.
    local saved_pending = _G.pending
    local reason
    _G.pending = function(msg)
      reason = msg
    end
    local ok, result = pcall(with_ci, nil, function()
      return helpers.require_parser(MISSING)
    end)
    _G.pending = saved_pending

    assert.is_true(ok, tostring(result))
    assert.is_false(result)
    assert.equals(MISSING .. " parser not installed", reason)
  end)
end)
