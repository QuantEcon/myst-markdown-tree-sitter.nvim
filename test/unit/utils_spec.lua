-- Unit tests for the utils module

describe("utils module", function()
  local utils = require("myst-markdown.utils")

  -- ----------------------------------------------------------------
  -- resolve_buf
  -- ----------------------------------------------------------------
  describe("resolve_buf", function()
    it("should convert 0 to the current buffer number", function()
      local current = vim.api.nvim_get_current_buf()
      assert.are.equal(current, utils.resolve_buf(0))
    end)

    it("should pass through non-zero buffer numbers", function()
      assert.are.equal(42, utils.resolve_buf(42))
    end)
  end)

  -- ----------------------------------------------------------------
  -- is_valid_buffer
  -- ----------------------------------------------------------------
  describe("is_valid_buffer", function()
    it("should return true for the current buffer", function()
      assert.is_true(utils.is_valid_buffer(0))
    end)

    it("should return true for a real scratch buffer", function()
      local buf = vim.api.nvim_create_buf(false, true)
      assert.is_true(utils.is_valid_buffer(buf))
      vim.api.nvim_buf_delete(buf, { force = true })
    end)

    it("should return false for nil", function()
      assert.is_false(utils.is_valid_buffer(nil))
    end)

    it("should return false for a deleted buffer", function()
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_delete(buf, { force = true })
      assert.is_false(utils.is_valid_buffer(buf))
    end)
  end)

  -- ----------------------------------------------------------------
  -- get_buf_lines
  -- ----------------------------------------------------------------
  describe("get_buf_lines", function()
    it("should return lines from a buffer", function()
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "line1", "line2", "line3" })
      local lines = utils.get_buf_lines(buf, 0, 2)
      assert.are.same({ "line1", "line2" }, lines)
      vim.api.nvim_buf_delete(buf, { force = true })
    end)

    it("should return nil for an invalid buffer", function()
      assert.is_nil(utils.get_buf_lines(99999, 0, -1))
    end)
  end)

  -- ----------------------------------------------------------------
  -- matches_any
  -- ----------------------------------------------------------------
  describe("matches_any", function()
    it("should return true and the matched pattern", function()
      local ok, matched = utils.matches_any("hello world", { "xyz", "hello" })
      assert.is_true(ok)
      assert.are.equal("hello", matched)
    end)

    it("should return false and nil when no pattern matches", function()
      local ok, matched = utils.matches_any("hello", { "xyz", "abc" })
      assert.is_false(ok)
      assert.is_nil(matched)
    end)

    it("should return false for empty patterns list", function()
      local ok = utils.matches_any("hello", {})
      assert.is_false(ok)
    end)
  end)

  -- ----------------------------------------------------------------
  -- check_version
  -- ----------------------------------------------------------------
  describe("check_version", function()
    it("should pass for version 0.11.0 (minimum)", function()
      assert.is_true(utils.check_version(0, 11, 0))
    end)

    it("should pass for version 0.1.0 (very old)", function()
      assert.is_true(utils.check_version(0, 1, 0))
    end)

    it("should fail for a version after this one", function()
      local v = vim.version()
      assert.is_false(utils.check_version(v.major, v.minor + 1, 0))
    end)
  end)

  -- ----------------------------------------------------------------
  -- Logging functions (smoke test — just ensure they don't error)
  -- ----------------------------------------------------------------
  describe("logging", function()
    it("should not error on info()", function()
      assert.has_no.errors(function()
        utils.info("test message")
      end)
    end)

    it("should not error on warn()", function()
      assert.has_no.errors(function()
        utils.warn("test warning")
      end)
    end)

    it("should not error on error()", function()
      assert.has_no.errors(function()
        utils.error("test error")
      end)
    end)

    it("should not error on debug() when disabled", function()
      utils._debug_enabled = false
      assert.has_no.errors(function()
        utils.debug("test debug")
      end)
    end)

    it("should not error on debug() when enabled", function()
      utils._debug_enabled = true
      assert.has_no.errors(function()
        utils.debug("test debug enabled")
      end)
      utils._debug_enabled = false
    end)
  end)

  -- ----------------------------------------------------------------
  -- has_parser
  -- ----------------------------------------------------------------
  describe("has_parser", function()
    it("should return true for an installed parser", function()
      assert.is_true(utils.has_parser("markdown"))
    end)

    it("should return false for a parser that doesn't exist", function()
      assert.is_false(utils.has_parser("myst_test_no_such_parser"))
    end)
  end)

  -- ----------------------------------------------------------------
  -- treesitter_branch / has_treesitter
  -- ----------------------------------------------------------------
  describe("treesitter_branch", function()
    local helpers = require("helpers")

    it("should recognise nvim-treesitter's main branch", function()
      helpers.with_treesitter_branch("main", function()
        assert.equals("main", utils.treesitter_branch())
        assert.is_true(utils.has_treesitter())
      end)
    end)

    it("should recognise nvim-treesitter's master branch", function()
      helpers.with_treesitter_branch("master", function()
        assert.equals("master", utils.treesitter_branch())
        assert.is_true(utils.has_treesitter())
      end)
    end)

    it("should return nil when nvim-treesitter isn't installed", function()
      helpers.with_treesitter_branch(nil, function()
        assert.is_nil(utils.treesitter_branch())
        assert.is_false(utils.has_treesitter())
      end)
    end)

    it("should not load nvim-treesitter to find it", function()
      local real_require = _G.require
      local loaded = {}
      _G.require = function(name)
        if vim.startswith(name, "nvim-treesitter") then
          table.insert(loaded, name)
        end
        return real_require(name)
      end
      local ok, err = pcall(function()
        for _, branch in ipairs({ "main", "master" }) do
          helpers.with_treesitter_branch(branch, utils.treesitter_branch)
        end
        utils.treesitter_branch()
      end)
      _G.require = real_require
      assert(ok, err)
      assert.same({}, loaded)
    end)
  end)

  -- ----------------------------------------------------------------
  -- ts_highlighter
  -- ----------------------------------------------------------------
  describe("ts_highlighter", function()
    it("should report the language of an active highlighter", function()
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "# Title" })
      vim.treesitter.start(buf, "markdown")
      local active, lang = utils.ts_highlighter(buf)
      assert.is_true(active)
      assert.equals("markdown", lang)
      vim.api.nvim_buf_delete(buf, { force = true })
    end)

    it("should report no highlighter without creating a parser", function()
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "# Title" })
      local real_get_parser = vim.treesitter.get_parser
      local calls = 0
      vim.treesitter.get_parser = function(...)
        calls = calls + 1
        return real_get_parser(...)
      end
      local active, lang = utils.ts_highlighter(buf)
      vim.treesitter.get_parser = real_get_parser
      assert.is_false(active)
      assert.is_nil(lang)
      assert.equals(0, calls)
      vim.api.nvim_buf_delete(buf, { force = true })
    end)
  end)

  -- ----------------------------------------------------------------
  -- myst_query_loaded
  -- ----------------------------------------------------------------
  describe("myst_query_loaded", function()
    it("should find this plugin's markdown injections", function()
      assert.is_true(utils.myst_query_loaded("injections"))
    end)

    it("should not count a markdown query only Neovim provides", function()
      -- Neovim ships a markdown folds query; this plugin doesn't
      assert.is_not_nil(vim.treesitter.query.get("markdown", "folds"))
      assert.is_false(utils.myst_query_loaded("folds"))
    end)
  end)
end)
