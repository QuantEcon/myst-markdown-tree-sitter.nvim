-- MyST highlighting with Neovim and this plugin alone: no nvim-treesitter, and
-- none of the parsers or queries in the data directory. A separate Neovim runs
-- with --clean, which leaves stdpath("data")/site and the user's packages off
-- 'runtimepath', so only the parsers and queries Neovim ships load; from 0.11
-- they include C's. This plugin is put on 'runtimepath' and setup() is called,
-- as the README's install snippets do.

--- Open `lines` as a .md file in such a Neovim, run `probe` there (Lua source
--- returning a table), and return the table.
---@param lines string[]
---@param probe string
---@return table
local function probe_neovim_only(lines, probe)
  local file = vim.fn.tempname() .. ".md"
  vim.fn.writefile(lines, file)
  local script = vim.fn.tempname() .. ".lua"
  vim.fn.writefile(vim.split(probe, "\n"), script)
  local result = vim
    .system({
      vim.v.progpath,
      "--headless",
      "--clean",
      "-n",
      "--cmd",
      ("lua vim.opt.rtp:prepend(%q); require('myst-markdown').setup()"):format(vim.fn.getcwd()),
      file,
      "-c",
      ("lua io.stdout:write(vim.json.encode(dofile(%q)))"):format(script),
      "-c",
      "qa!",
    }, { text = true })
    :wait(30000)
  vim.fn.delete(script)
  vim.fn.delete(file)
  assert.equals(0, result.code, "child Neovim failed: " .. (result.stderr or ""))
  local ok, decoded = pcall(vim.json.decode, result.stdout)
  assert.is_true(ok, "unexpected child output: " .. result.stdout .. (result.stderr or ""))
  return decoded
end

describe("without nvim-treesitter", function()
  it("highlights a {code-cell} c block as C", function()
    local state = probe_neovim_only(
      {
        "# A C code cell",
        "",
        "```{code-cell} c",
        "int main(void) { return 0; }",
        "```",
      },
      [[
local buf = vim.api.nvim_get_current_buf()
local highlighter = vim.treesitter.highlighter.active[buf]
if highlighter then
  highlighter.tree:parse(true)
end
-- Captures on `int`, the first word of the cell (row 3, 0-based)
local captures = {}
for _, c in ipairs(vim.treesitter.get_captures_at_pos(buf, 3, 0)) do
  table.insert(captures, "@" .. c.capture .. "." .. c.lang)
end
return {
  filetype = vim.bo[buf].filetype,
  setup = require("myst-markdown").is_setup(),
  nvim_treesitter = vim.api.nvim_get_runtime_file("lua/nvim-treesitter/*.lua", true),
  loaded = vim.tbl_filter(function(name)
    return vim.startswith(name, "nvim-treesitter")
  end, vim.tbl_keys(package.loaded)),
  highlighter = highlighter ~= nil,
  captures = captures,
  c_parsers = vim.api.nvim_get_runtime_file("parser/c.so", true),
  errmsg = vim.v.errmsg,
}
]]
    )
    assert.same({}, state.nvim_treesitter, "nvim-treesitter is on 'runtimepath'")
    assert.same({}, state.loaded, "an nvim-treesitter module was loaded")
    assert.equals("myst", state.filetype)
    assert.is_true(state.setup)
    assert.is_true(state.highlighter, "no tree-sitter highlighter in the MyST buffer")
    assert.is_true(
      vim.tbl_contains(state.captures, "@type.builtin.c"),
      ("`int` is not highlighted as C: captures %s (C parsers found: %s)"):format(
        vim.inspect(state.captures),
        vim.inspect(state.c_parsers)
      )
    )
    assert.equals("", state.errmsg)
  end)
end)
