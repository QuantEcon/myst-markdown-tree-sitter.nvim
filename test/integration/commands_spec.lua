-- Integration tests for user commands
-- Run with: nvim --headless -c "PlenaryBustedDirectory test/integration/ {minimal_init = 'test/minimal_init.lua'}"

describe("user commands", function()
  local fixtures_dir = vim.g.myst_test_dir .. "/fixtures"

  before_each(function()
    vim.cmd("bufdo bwipeout!")
  end)

  after_each(function()
    vim.cmd("bufdo bwipeout!")
  end)

  describe(":MystInfo", function()
    it("should be available after setup", function()
      -- Command should exist
      local commands = vim.api.nvim_get_commands({})
      assert.is_not_nil(commands.MystInfo)
    end)

    it("should execute without error", function()
      local success = pcall(function()
        vim.cmd("MystInfo")
      end)
      assert.is_true(success)
    end)
  end)

  describe(":MystStatus", function()
    it("should be available after setup", function()
      local commands = vim.api.nvim_get_commands({})
      assert.is_not_nil(commands.MystStatus)
    end)

    it("should execute without error on MyST file", function()
      local filepath = fixtures_dir .. "/basic_myst.md"
      vim.cmd("edit " .. filepath)
      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)

      local success = pcall(function()
        vim.cmd("MystStatus")
      end)
      assert.is_true(success)
    end)

    it("should execute without error on regular markdown", function()
      local filepath = fixtures_dir .. "/regular_markdown.md"
      vim.cmd("edit " .. filepath)
      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)

      local success = pcall(function()
        vim.cmd("MystStatus")
      end)
      assert.is_true(success)
    end)
  end)

  describe("deprecated commands", function()
    for _, name in ipairs({ "MystDebug", "MystStatus", "MystInfo" }) do
      it(":" .. name .. " runs :checkhealth myst-markdown and prints a deprecation note", function()
        local health = require("myst-markdown.health")
        local check, notify = health.check, vim.notify
        local checks, notes = 0, {}
        health.check = function()
          checks = checks + 1
          check()
        end
        vim.notify = function(msg, level)
          table.insert(notes, { msg = msg, level = level })
        end
        local ok, err = pcall(vim.cmd, name)
        health.check, vim.notify = check, notify

        assert(ok, err)
        assert.equals(1, checks)
        local buf = vim.fn.bufnr("health://")
        assert.is_true(buf > 0)
        local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
        assert.is_truthy(text:find("myst-markdown:", 1, true), text)

        assert.equals(1, #notes)
        assert.equals(vim.log.levels.WARN, notes[1].level)
        local note = "[myst-markdown] :"
          .. name
          .. " will be removed in v0.7.0: use :checkhealth myst-markdown"
        assert.equals(note, notes[1].msg)
      end)
    end
  end)

  describe("reports behind the deprecated commands", function()
    local helpers = require("helpers")

    -- The commands now run :checkhealth myst-markdown, so these tests call the
    -- functions their bodies used to run.
    local reports = {
      MystStatus = "status_myst",
      MystDebug = "debug_myst",
      MystInfo = "info",
    }

    --- Run the report a command used to print, and return what it printed. The
    --- test harness replaces print(), so execute() can't capture it.
    ---@param command string
    ---@return string
    local function output_of(command)
      local real_print = _G.print
      local out = {}
      _G.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do
          table.insert(parts, tostring(select(i, ...)))
        end
        table.insert(out, table.concat(parts, "\t"))
      end
      local ok, err = pcall(require("myst-markdown.commands")[reports[command]])
      _G.print = real_print
      if not ok then
        error(err, 0)
      end
      return table.concat(out, "\n")
    end

    --- Edit a fixture, wait for its filetype, and return the buffer.
    local function edit_fixture(name)
      vim.cmd("edit " .. fixtures_dir .. "/" .. name)
      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)
      return vim.api.nvim_get_current_buf()
    end

    it(":MystStatus reports an active highlighter", function()
      edit_fixture("basic_myst.md")
      local out = output_of("MystStatus")
      assert.matches("✓ Tree%-sitter highlighting active %(markdown%)", out)
      assert.matches("✓ MyST injection queries loaded", out)
    end)

    it(":MystStatus reports no highlighter once it is stopped", function()
      local buf = edit_fixture("basic_myst.md")
      vim.treesitter.stop(buf)
      -- A parser can still be created, which the old check took as working
      assert.is_not_nil(vim.treesitter.get_parser(buf))
      local out = output_of("MystStatus")
      assert.matches("✗ Tree%-sitter highlighting not active", out)
    end)

    it(":MystStatus and :MystDebug read the highlighter without creating a parser", function()
      local buf = edit_fixture("basic_myst.md")
      vim.treesitter.stop(buf)
      local real_get_parser = vim.treesitter.get_parser
      local calls = 0
      vim.treesitter.get_parser = function(...)
        calls = calls + 1
        return real_get_parser(...)
      end
      local ok, err = pcall(function()
        output_of("MystStatus")
        output_of("MystDebug")
      end)
      vim.treesitter.get_parser = real_get_parser
      assert.is_true(ok, tostring(err))
      assert.equals(0, calls)
    end)

    for _, case in ipairs({
      { label = "main", branch = "main", text = "installed %(main branch%)" },
      { label = "master", branch = "master", text = "installed %(master branch%)" },
      { label = "absent", branch = nil, text = "not found %(optional%)" },
    }) do
      it("all three report nvim-treesitter " .. case.label, function()
        edit_fixture("basic_myst.md")
        helpers.with_treesitter_branch(case.branch, function()
          for _, command in ipairs({ "MystInfo", "MystStatus", "MystDebug" }) do
            local out = output_of(command)
            assert.is_truthy(out:match("nvim%-treesitter: " .. case.text), command .. ":\n" .. out)
          end
        end)
      end)
    end

    it(":MystInfo reports whether the markdown parsers load", function()
      local out = output_of("MystInfo")
      assert.matches("Markdown parser available: true", out)
      assert.matches("Markdown inline parser available: true", out)
    end)

    it(":MystDebug names the parser and the active highlighter", function()
      edit_fixture("basic_myst.md")
      local out = output_of("MystDebug")
      assert.matches("Parser for filetype: markdown %(installed%)", out)
      assert.matches("Active highlighter: markdown", out)
      assert.matches("MyST injection queries loaded: true", out)
    end)
  end)

  describe(":MystDebug", function()
    it("should be available after setup", function()
      local commands = vim.api.nvim_get_commands({})
      assert.is_not_nil(commands.MystDebug)
    end)

    it("should execute without error", function()
      local filepath = fixtures_dir .. "/basic_myst.md"
      vim.cmd("edit " .. filepath)
      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)

      local success = pcall(function()
        vim.cmd("MystDebug")
      end)
      assert.is_true(success)
    end)
  end)
end)
