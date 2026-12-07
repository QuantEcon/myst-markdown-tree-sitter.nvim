-- MyST buffers without setup(). test/minimal_init.lua calls setup() in every
-- spec process, so these tests start a separate Neovim that never calls it:
-- --clean loads no user config, and this plugin is put on 'runtimepath'.

local helpers = require("helpers")

local fixtures_dir = vim.fn.getcwd() .. "/test/fixtures"

--- Open `file` in a Neovim that has this plugin but never calls setup(), run
--- `probe` there (Lua source returning a table), and return the table.
---@param file string
---@param probe string
---@return table
local function probe_without_setup(file, probe)
  local script = vim.fn.tempname() .. ".lua"
  vim.fn.writefile(vim.split(probe, "\n"), script)
  local result = vim
    .system({
      vim.v.progpath,
      "--headless",
      "--clean",
      "-n",
      "--cmd",
      "set rtp^=" .. vim.fn.fnameescape(vim.fn.getcwd()),
      file,
      "-c",
      string.format("lua io.stdout:write(vim.json.encode(dofile(%q)))", script),
      "-c",
      "qa!",
    }, { text = true })
    :wait(30000)
  vim.fn.delete(script)
  assert.equals(0, result.code, "child Neovim failed: " .. (result.stderr or ""))
  local ok, decoded = pcall(vim.json.decode, result.stdout)
  assert.is_true(ok, "unexpected child output: " .. result.stdout .. (result.stderr or ""))
  return decoded
end

describe("without setup()", function()
  it("starts a markdown tree-sitter highlighter in a MyST buffer", function()
    local state = probe_without_setup(
      fixtures_dir .. "/basic_myst.md",
      [[
local buf = vim.api.nvim_get_current_buf()
local highlighter = vim.treesitter.highlighter.active[buf]
return {
  filetype = vim.bo[buf].filetype,
  setup_loaded = package.loaded["myst-markdown"] ~= nil,
  highlighter = highlighter ~= nil,
  lang = highlighter and highlighter.tree:lang() or "",
  errmsg = vim.v.errmsg,
}
]]
    )
    assert.equals("myst", state.filetype)
    assert.is_false(state.setup_loaded, "setup()'s module was loaded")
    assert.is_true(state.highlighter, "no tree-sitter highlighter in the MyST buffer")
    assert.equals("markdown", state.lang)
    assert.equals("", state.errmsg)
  end)

  it("injects code cells into the highlighted MyST buffer", function()
    if not helpers.require_parser("python") then
      return
    end
    -- --clean leaves out the directory the test parsers are installed in, so
    -- hand the child this process's python parser.
    local python = vim.api.nvim_get_runtime_file("parser/python.*", false)[1]
    local state = probe_without_setup(
      fixtures_dir .. "/basic_myst.md",
      string.format(
        [[
vim.treesitter.language.add("python", { path = %q })
local highlighter = vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()]
local langs = {}
if highlighter then
  highlighter.tree:parse(true)
  for lang in pairs(highlighter.tree:children()) do
    table.insert(langs, lang)
  end
end
return { langs = langs }
]],
        python
      )
    )
    assert.is_true(
      vim.tbl_contains(state.langs, "python"),
      "python not injected: " .. vim.inspect(state.langs)
    )
  end)
end)
