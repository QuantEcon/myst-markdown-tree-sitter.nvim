-- Integration tests for plugin setup and configuration

describe("plugin setup", function()
  describe("module loading", function()
    it("should load all core modules without error", function()
      local modules = {
        "myst-markdown",
        "myst-markdown.config",
        "myst-markdown.utils",
        "myst-markdown.filetype",
        "myst-markdown.highlighting",
        "myst-markdown.version",
      }

      for _, mod in ipairs(modules) do
        local ok, err = pcall(require, mod)
        assert.is_true(ok, "Failed to load " .. mod .. ": " .. tostring(err))
      end
    end)
  end)

  describe("setup status", function()
    it("should report setup as complete after minimal_init", function()
      local myst = require("myst-markdown")
      assert.is_true(myst.is_setup())
    end)
  end)

  describe("user commands", function()
    it("defines none of the commands removed in v0.7.0", function()
      require("myst-markdown").setup()
      local commands = vim.api.nvim_get_commands({})
      for _, name in ipairs({ "MystDebug", "MystStatus", "MystInfo" }) do
        assert.is_nil(commands[name], ":" .. name .. " is defined")
      end
    end)

    it("leaves no commands module", function()
      assert.is_false((pcall(require, "myst-markdown.commands")))
      assert.is_nil(require("myst-markdown").commands)
    end)
  end)

  describe("configuration", function()
    it("should have default configuration", function()
      local config = require("myst-markdown.config")
      assert.is_not_nil(config.defaults)
      assert.is_table(config.defaults)
    end)

    it("should have expected default values", function()
      local config = require("myst-markdown.config")
      local defaults = config.defaults

      assert.is_not_nil(defaults.detection)
      assert.is_not_nil(defaults.detection.scan_lines)
      assert.is_number(defaults.detection.scan_lines)
      assert.is_not_nil(defaults.highlighting)
      assert.is_not_nil(defaults.highlighting.enabled)
      assert.is_boolean(defaults.highlighting.enabled)
    end)

    it("should not expose unused language config", function()
      local config = require("myst-markdown.config")
      -- languages and language_aliases were removed as they were misleading
      assert.is_nil(config.defaults.languages)
      assert.is_nil(config.defaults.language_aliases)
    end)
  end)

  describe("utils module", function()
    it("should provide logging functions", function()
      local utils = require("myst-markdown.utils")
      assert.is_function(utils.debug)
      assert.is_function(utils.info)
      assert.is_function(utils.warn)
      assert.is_function(utils.error)
    end)

    it("should provide buffer validation", function()
      local utils = require("myst-markdown.utils")
      assert.is_function(utils.is_valid_buffer)
      assert.is_function(utils.resolve_buf)
    end)

    it("should provide tree-sitter helpers", function()
      local utils = require("myst-markdown.utils")
      assert.is_function(utils.has_treesitter)
      assert.is_function(utils.has_parser)
    end)
  end)

  describe("on Neovim older than 0.11", function()
    --- Call setup(opts) with has("nvim-x.y.z") answering as Neovim 0.10.4
    --- would, and return what it notified.
    local function setup_on_0_10(opts)
      local has, version, notify = vim.fn.has, vim.version, vim.notify
      local notes = {}
      vim.fn.has = function(feature)
        local minor = feature:match("^nvim%-0%.(%d+)")
        if minor then
          return tonumber(minor) <= 10 and 1 or 0
        end
        return has(feature)
      end
      vim.version = setmetatable({}, {
        __index = version,
        __call = function()
          return { major = 0, minor = 10, patch = 4 }
        end,
      })
      vim.notify = function(msg, level)
        table.insert(notes, { msg = msg, level = level })
      end
      local ok, err = pcall(require("myst-markdown").setup, opts)
      vim.fn.has, vim.version, vim.notify = has, version, notify
      assert(ok, err)
      return notes
    end

    it("setup() stops with an error naming 0.11", function()
      local notes = setup_on_0_10()
      assert.equals(1, #notes)
      assert.equals(vim.log.levels.ERROR, notes[1].level)
      assert.is_truthy(notes[1].msg:find("needs Neovim 0.11 or later", 1, true), notes[1].msg)
      assert.is_truthy(notes[1].msg:find("0.10.4", 1, true), notes[1].msg)
    end)

    it("setup() sets up nothing", function()
      local config = require("myst-markdown.config")
      -- Remove what minimal_init.lua's setup() made, to see whether it comes back
      vim.api.nvim_create_augroup("MystMarkdownFiletype", { clear = true })
      vim.api.nvim_create_augroup("MystMarkdownHighlighting", { clear = true })

      setup_on_0_10({ detection = { scan_lines = 7 } })
      local scan_lines = config.get_value("detection.scan_lines")
      local filetype_autocmds = #vim.api.nvim_get_autocmds({ group = "MystMarkdownFiletype" })
      local highlight_autocmds = #vim.api.nvim_get_autocmds({ group = "MystMarkdownHighlighting" })

      -- Back to the state minimal_init.lua set up
      require("myst-markdown").setup()
      assert.equals(50, scan_lines)
      assert.equals(0, filetype_autocmds)
      assert.equals(0, highlight_autocmds)
    end)
  end)

  describe("nvim-treesitter", function()
    it("is required by no module under lua/", function()
      local root = require("myst-markdown.utils").plugin_root()
      local files = vim.fn.globpath(root, "lua/**/*.lua", false, true)
      assert.is_true(#files > 0)
      for _, path in ipairs(files) do
        local text = table.concat(vim.fn.readfile(path), "\n")
        assert.is_falsy(
          text:find("require%s*%(?%s*[\"']nvim%-treesitter"),
          path .. " requires an nvim-treesitter module"
        )
      end
    end)
  end)

  describe("filetype module", function()
    it("should provide detection function", function()
      local ft = require("myst-markdown.filetype")
      assert.is_function(ft.detect_myst)
    end)

    it("should provide the function ftdetect calls", function()
      local ft = require("myst-markdown.filetype")
      assert.is_function(ft.match)
    end)
  end)

  describe("highlighting module", function()
    it("should provide setup_filetype_autocmd", function()
      local hl = require("myst-markdown.highlighting")
      assert.is_function(hl.setup_filetype_autocmd)
    end)

    it("should provide setup_treesitter", function()
      local hl = require("myst-markdown.highlighting")
      assert.is_function(hl.setup_treesitter)
    end)

    it("should provide setup_highlight_groups", function()
      local hl = require("myst-markdown.highlighting")
      assert.is_function(hl.setup_highlight_groups)
    end)
  end)
end)
