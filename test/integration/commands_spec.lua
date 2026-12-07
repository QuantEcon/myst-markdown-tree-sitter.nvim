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
        assert.is_truthy(notes[1].msg:find(":" .. name .. " is deprecated", 1, true))
        assert.is_truthy(notes[1].msg:find(":checkhealth myst-markdown", 1, true))
      end)
    end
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
