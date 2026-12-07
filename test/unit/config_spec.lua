-- Unit tests for the config module
-- Tests merge, get, get_value, and validate.

describe("config module", function()
  local config = require("myst-markdown.config")

  before_each(function()
    -- Reset to defaults before every test
    config.merge({})
  end)

  -- ----------------------------------------------------------------
  -- Defaults
  -- ----------------------------------------------------------------
  describe("defaults", function()
    it("should expose a defaults table", function()
      assert.is_table(config.defaults)
    end)

    it("should have expected default values", function()
      local d = config.defaults
      assert.is_false(d.debug)
      assert.is_number(d.detection.scan_lines)
      assert.are.equal(50, d.detection.scan_lines)
      assert.are.equal("myst", d.filetype)
    end)

    it("has no performance or highlighting options", function()
      assert.is_nil(config.defaults.performance)
      assert.is_nil(config.defaults.highlighting)
    end)
  end)

  -- ----------------------------------------------------------------
  -- merge
  -- ----------------------------------------------------------------
  describe("merge", function()
    it("should return defaults when called with nil", function()
      local cfg = config.merge(nil)
      assert.are.equal(50, cfg.detection.scan_lines)
    end)

    it("should override a single value", function()
      config.merge({ detection = { scan_lines = 100 } })
      assert.are.equal(100, config.get().detection.scan_lines)
    end)

    it("should preserve unset defaults", function()
      config.merge({ debug = true })
      assert.is_true(config.get().debug)
      assert.are.equal(50, config.get().detection.scan_lines)
    end)
  end)

  -- ----------------------------------------------------------------
  -- get / get_value
  -- ----------------------------------------------------------------
  describe("get", function()
    it("should return the current config table", function()
      config.merge({ debug = true })
      local cfg = config.get()
      assert.is_true(cfg.debug)
    end)

    it("should return defaults before setup is called", function()
      -- Simulate un-initialised state
      config.config = {}
      local cfg = config.get()
      assert.is_table(cfg)
      assert.is_number(cfg.detection.scan_lines)
    end)
  end)

  describe("get_value", function()
    it("should retrieve a nested value by dot path", function()
      config.merge({})
      assert.are.equal(50, config.get_value("detection.scan_lines"))
    end)

    it("should return nil for non-existent path", function()
      config.merge({})
      assert.is_nil(config.get_value("does.not.exist"))
    end)

    it("should retrieve a top-level boolean", function()
      config.merge({ debug = true })
      assert.is_true(config.get_value("debug"))
    end)
  end)

  -- ----------------------------------------------------------------
  -- validate
  -- ----------------------------------------------------------------
  describe("validate", function()
    it("should accept an empty table", function()
      local ok, err = config.validate({})
      assert.is_true(ok)
      assert.is_nil(err)
    end)

    it("should reject non-table input", function()
      local ok, err = config.validate("bad")
      assert.is_false(ok)
      assert.is_not_nil(err)
    end)

    it("should reject non-boolean debug", function()
      local ok, err = config.validate({ debug = "yes" })
      assert.is_false(ok)
      assert.truthy(err:match("debug"))
    end)

    it('accepts filetype "myst" and "markdown"', function()
      for _, value in ipairs({ "myst", "markdown" }) do
        local ok, err = config.validate({ filetype = value })
        assert.is_true(ok, err)
      end
    end)

    for _, bad in ipairs({ "rst", "Markdown", "", true, false, 1, {} }) do
      it("rejects filetype = " .. vim.inspect(bad), function()
        local ok, err = config.validate({ filetype = bad })
        assert.is_false(ok)
        assert.are.equal('filetype must be "myst" or "markdown"', err)
      end)
    end

    it("should reject non-positive scan_lines", function()
      local ok, err = config.validate({ detection = { scan_lines = 0 } })
      assert.is_false(ok)
      assert.truthy(err:match("scan_lines"))
    end)

    for _, case in ipairs({
      { config = { detection = { scan_lines = false } }, key = "detection.scan_lines" },
      { config = { detection = { patterns = false } }, key = "detection.patterns" },
      { config = { detection = false }, key = "detection" },
    }) do
      it("rejects " .. vim.inspect(case.config, { newline = " ", indent = "" }), function()
        -- A truthiness test skipped false, which then reached the detection code
        local ok, err = config.validate(case.config)
        assert.is_false(ok)
        assert.truthy(err:find(case.key .. " must be", 1, true), err)
      end)
    end

    it("should reject non-integer scan_lines", function()
      local ok, err = config.validate({ detection = { scan_lines = 3.5 } })
      assert.is_false(ok)
      assert.truthy(err:match("scan_lines"))
    end)

    it("accepts the removed performance.cache_enabled, which setup() warns about", function()
      assert.is_true((config.validate({ performance = { cache_enabled = 1 } })))
      assert.same(
        { "performance.cache_enabled" },
        config.removed_options({
          performance = { cache_enabled = false },
        })
      )
      assert.same({}, config.removed_options({ performance = {} }))
      assert.same({}, config.removed_options({ performance = true }))
    end)

    it("accepts the removed highlighting.enabled, which setup() warns about", function()
      assert.is_true((config.validate({ highlighting = { enabled = "true" } })))
      assert.same(
        { "highlighting.enabled" },
        config.removed_options({ highlighting = { enabled = false } })
      )
      assert.same(
        { "highlighting.enabled", "performance.cache_enabled" },
        config.removed_options({
          highlighting = { enabled = true },
          performance = { cache_enabled = true },
        })
      )
      assert.same({}, config.removed_options({ highlighting = {} }))
      assert.same({}, config.removed_options({ highlighting = false }))
    end)

    it("should reject non-table detection.patterns", function()
      local ok, err = config.validate({ detection = { patterns = "bad" } })
      assert.is_false(ok)
      assert.truthy(err:match("patterns"))
    end)

    it("should reject non-string pattern values other than false", function()
      for _, value in ipairs({ 42, true, {} }) do
        local ok, err = config.validate({ detection = { patterns = { code_cell = value } } })
        assert.is_false(ok)
        assert.equals(
          "detection.patterns.code_cell must be a string, or false to turn the pattern off",
          err
        )
      end
    end)

    it("should accept false for a pattern, which turns it off", function()
      local ok, err = config.validate({
        detection = { patterns = { colon_directive = false, own = false } },
      })
      assert.is_true(ok, err)
    end)

    it("should accept valid full configuration", function()
      local ok, err = config.validate({
        debug = true,
        detection = {
          scan_lines = 100,
          patterns = { code_cell = "^```{code%-cell}" },
        },
      })
      assert.is_true(ok)
      assert.is_nil(err)
    end)

    it("rejects an empty pattern", function()
      local ok, err = config.validate({ detection = { patterns = { code_cell = "" } } })
      assert.is_false(ok)
      assert.equals("detection.patterns.code_cell must not be empty", err)
    end)

    -- Each malformed pattern and the error Lua raises for it, some only once
    -- matching reaches the bad part (after "a" in "a[")
    local malformed = {
      { "[", "malformed pattern (missing ']')" },
      { "a[", "malformed pattern (missing ']')" },
      { "^```{[%w", "malformed pattern (missing ']')" },
      { "[]", "malformed pattern (missing ']')" },
      { "%", "malformed pattern (ends with '%')" },
      { "^```{%", "malformed pattern (ends with '%')" },
      { "(", "unfinished capture" },
      { "^(```{", "unfinished capture" },
      { ")", "invalid pattern capture" },
      { "a)", "invalid pattern capture" },
      { "%b", "unbalanced pattern" },
      { "%b{", "unbalanced pattern" },
      { "%f", "missing '[' after '%f' in pattern" },
      { "%fa", "missing '[' after '%f' in pattern" },
      { "%f[a", "malformed pattern (missing ']')" },
      { "%0", "invalid capture index" },
      { "%1", "invalid capture index" },
      { "(a%1)", "invalid capture index" },
      { "(a)%2", "invalid capture index" },
      { string.rep("()", 33), "too many captures" },
    }
    for _, case in ipairs(malformed) do
      local pattern, reason = case[1], case[2]
      it("rejects the malformed pattern " .. pattern:sub(1, 12), function()
        -- The case is right about Lua: it raises this error for the pattern
        local subject = pattern:gsub("[%%%[%]%(%)]", ""):gsub("^%^", "")
        local lua_ok, lua_err = pcall(string.match, subject .. "a{", pattern)
        if lua_ok then
          lua_ok, lua_err = pcall(string.match, "a", pattern)
        end
        assert.is_false(lua_ok, "Lua accepts " .. pattern)
        assert.equals(reason, lua_err)

        local ok, err = config.validate({ detection = { patterns = { own = pattern } } })
        assert.is_false(ok)
        assert.equals(
          ("detection.patterns.own is not a valid Lua pattern (%s): %s"):format(reason, pattern),
          err
        )
      end)
    end

    for _, pattern in ipairs({ "^", ".*", "^%s*$", "%s*", "$", "x*", "^()" }) do
      it(("rejects %q, which matches an empty line"):format(pattern), function()
        assert.is_truthy((""):find(pattern))
        local ok, err = config.validate({ detection = { patterns = { own = pattern } } })
        assert.is_false(ok)
        assert.equals(
          "detection.patterns.own matches an empty line, which would make nearly every"
            .. " markdown file MyST: "
            .. pattern,
          err
        )
      end)
    end

    -- Malformed patterns that would also match an empty line, if Lua got that far
    for _, case in ipairs({
      { "%s*(", "unfinished capture" },
      { ".*)", "invalid pattern capture" },
      { "%s*%", "malformed pattern (ends with '%')" },
      { "x*[", "malformed pattern (missing ']')" },
    }) do
      local pattern, reason = case[1], case[2]
      it(("reports %q as malformed, not as matching an empty line"):format(pattern), function()
        assert.is_false(pcall(string.find, "", pattern), "Lua accepts " .. pattern)
        local ok, err = config.validate({ detection = { patterns = { own = pattern } } })
        assert.is_false(ok)
        assert.equals(
          ("detection.patterns.own is not a valid Lua pattern (%s): %s"):format(reason, pattern),
          err
        )
      end)
    end

    it("accepts valid patterns, including the defaults", function()
      local valid = {
        "^:::{",
        "[%]]",
        "[]]",
        "[^]]",
        "%%",
        "a$",
        "$a",
        "()x",
        "(a)%1",
        "%b{}",
        "%f[%w]x",
        "^%s*```+{",
        "^%s*$x",
        string.rep("()", 32) .. "x",
      }
      for _, pattern in pairs(config.defaults.detection.patterns) do
        table.insert(valid, pattern)
      end
      for _, pattern in ipairs(valid) do
        assert.is_true(pcall(string.match, "x", pattern), "Lua rejects " .. pattern)
        assert.is_nil((""):find(pattern), pattern .. " matches an empty line")
        local ok, err = config.validate({ detection = { patterns = { own = pattern } } })
        assert.is_true(ok, pattern .. ": " .. tostring(err))
      end
    end)
  end)
end)
