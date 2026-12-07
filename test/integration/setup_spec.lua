-- Integration tests for plugin setup and configuration

--- Run `probe` (Lua source returning a table) in a new Neovim with this plugin
--- on 'runtimepath', opening `file` if given, and return the table.
---@param probe string
---@param file string|nil
---@return table
local function in_new_neovim(probe, file)
  local script = vim.fn.tempname() .. ".lua"
  vim.fn.writefile(vim.split(probe, "\n"), script)
  local cmd = { vim.v.progpath, "--headless", "--clean", "-n" }
  vim.list_extend(cmd, { "--cmd", "set rtp^=" .. vim.fn.fnameescape(vim.fn.getcwd()) })
  if file then
    table.insert(cmd, file)
  end
  vim.list_extend(cmd, {
    "-c",
    string.format("lua io.stdout:write(vim.json.encode(dofile(%q)))", script),
    "-c",
    "qa!",
  })
  local result = vim.system(cmd, { text = true }):wait(30000)
  vim.fn.delete(script)
  assert.equals(0, result.code, "child Neovim failed: " .. (result.stderr or ""))
  local ok, decoded = pcall(vim.json.decode, result.stdout)
  assert.is_true(ok, "unexpected child output: " .. result.stdout .. (result.stderr or ""))
  return decoded
end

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
      assert.is_nil(defaults.highlighting)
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
  end)

  describe("highlighting.enabled", function()
    it("warns once per session when set, and setup() still succeeds", function()
      local state = in_new_neovim([[
local notes = {}
vim.notify = function(msg, level)
  table.insert(notes, { msg = msg, level = level })
end
local myst = require("myst-markdown")
myst.setup({ highlighting = { enabled = false }, detection = { scan_lines = 7 } })
local scan_lines = require("myst-markdown.config").get_value("detection.scan_lines")
myst.setup({ highlighting = { enabled = true } })
myst.setup({ highlighting = { enabled = false } })
vim.cmd("edit " .. vim.fn.fnameescape(vim.fn.getcwd() .. "/test/fixtures/basic_myst.md"))
local buf = vim.api.nvim_get_current_buf()
return {
  notes = notes,
  scan_lines = scan_lines,
  is_setup = myst.is_setup(),
  filetype = vim.bo[buf].filetype,
  highlighter = vim.treesitter.highlighter.active[buf] ~= nil,
}
]])
      assert.equals(1, #state.notes, vim.inspect(state.notes))
      assert.equals(vim.log.levels.WARN, state.notes[1].level)
      assert.is_truthy(
        state.notes[1].msg:find("highlighting.enabled has been removed", 1, true),
        state.notes[1].msg
      )
      assert.equals(7, state.scan_lines)
      assert.is_true(state.is_setup)
      -- It never turned highlighting off
      assert.equals("myst", state.filetype)
      assert.is_true(state.highlighter, "no tree-sitter highlighter in the MyST buffer")
    end)

    it("is not warned about when not set", function()
      local state = in_new_neovim([[
local notes = {}
vim.notify = function(msg, level)
  table.insert(notes, { msg = msg, level = level })
end
local myst = require("myst-markdown")
myst.setup()
myst.setup({ highlighting = {} })
return { notes = notes }
]])
      assert.same({}, state.notes)
    end)
  end)

  describe("@myst.* highlight groups", function()
    it("are not defined: no query captures them", function()
      for _, kind in ipairs({ "highlights", "injections" }) do
        for _, path in
          ipairs(vim.api.nvim_get_runtime_file("queries/markdown/" .. kind .. ".scm", true))
        do
          local text = table.concat(vim.fn.readfile(path), "\n")
          assert.is_falsy(text:find("@myst", 1, true), path .. " captures @myst")
        end
      end
      local state = in_new_neovim(
        [[
require("myst-markdown").setup()
local buf = vim.api.nvim_get_current_buf()
return {
  filetype = vim.bo[buf].filetype,
  directive = vim.api.nvim_get_hl(0, { name = "@myst.directive" }),
  code_cell = vim.api.nvim_get_hl(0, { name = "@myst.code_cell.directive" }),
}
]],
        vim.fn.getcwd() .. "/test/fixtures/basic_myst.md"
      )
      assert.equals("myst", state.filetype)
      assert.same({}, state.directive)
      assert.same({}, state.code_cell)
      assert.is_nil(require("myst-markdown.highlighting").setup_highlight_groups)
    end)
  end)

  describe("plugin/myst-markdown.lua", function()
    it("has no load guard, and sourcing it again changes nothing", function()
      local state = in_new_neovim([[
local before = vim.treesitter.language.get_lang("myst")
local ok, err = pcall(vim.cmd, "runtime plugin/myst-markdown.lua")
return {
  loaded_var = vim.g.loaded_myst_markdown ~= nil,
  before = before,
  ok = ok,
  err = tostring(err),
  after = vim.treesitter.language.get_lang("myst"),
  ipython3 = vim.treesitter.language.get_lang("ipython3"),
}
]])
      assert.is_false(state.loaded_var)
      assert.is_true(state.ok, state.err)
      assert.equals("markdown", state.before)
      assert.equals("markdown", state.after)
      assert.equals("python", state.ipython3)
    end)
  end)
end)
