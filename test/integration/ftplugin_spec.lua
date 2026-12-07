-- ftplugin/myst.lua: a MyST buffer gets markdown's filetype plugins, and the
-- tree-sitter highlighter is started once.

local fixtures_dir = vim.g.myst_test_dir .. "/fixtures"

--- Edit a fixture and return its buffer.
---@param name string
---@return integer
local function edit_fixture(name)
  vim.cmd("edit " .. fixtures_dir .. "/" .. name)
  return vim.api.nvim_get_current_buf()
end

--- Buffer-local normal-mode mappings, by lhs.
---@param buf integer
---@return table<string, table>
local function buffer_maps(buf)
  local maps = {}
  for _, map in ipairs(vim.api.nvim_buf_get_keymap(buf, "n")) do
    maps[map.lhs] = map
  end
  return maps
end

--- What markdown's filetype plugins set in a markdown buffer.
---@return table
local function markdown_settings()
  local buf = edit_fixture("regular_markdown.md")
  assert.equals("markdown", vim.bo[buf].filetype)
  local settings = {
    comments = vim.bo[buf].comments,
    commentstring = vim.bo[buf].commentstring,
    formatoptions = vim.bo[buf].formatoptions,
    formatlistpat = vim.bo[buf].formatlistpat,
    maps = buffer_maps(buf),
  }
  vim.cmd("bwipeout!")
  return settings
end

--- Whether this Neovim ships a Lua markdown ftplugin (0.10+).
---@return boolean
local function has_markdown_lua()
  return vim.uv.fs_stat(vim.env.VIMRUNTIME .. "/ftplugin/markdown.lua") ~= nil
end

describe("myst ftplugin", function()
  before_each(function()
    vim.cmd("bufdo bwipeout!")
  end)

  after_each(function()
    vim.cmd("bufdo bwipeout!")
  end)

  it("keeps markdown's comments, commentstring and list formatting", function()
    local markdown = markdown_settings()
    local buf = edit_fixture("basic_myst.md")
    assert.equals("myst", vim.bo[buf].filetype)
    assert.equals(markdown.comments, vim.bo[buf].comments)
    assert.equals(markdown.commentstring, vim.bo[buf].commentstring)
    assert.equals(markdown.formatoptions, vim.bo[buf].formatoptions)
    assert.equals(markdown.formatlistpat, vim.bo[buf].formatlistpat)
  end)

  it("formats a block quote with gq like markdown", function()
    vim.cmd("enew")
    vim.bo.filetype = "myst"
    vim.bo.textwidth = 30
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {
      "> one two three four five six seven eight nine ten eleven twelve",
    })
    vim.cmd("normal! gggqG")
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    assert.is_true(#lines > 1, "gq did not wrap the line")
    for _, line in ipairs(lines) do
      assert.matches("^> %S", line)
    end
  end)

  it("runs markdown's Lua ftplugin", function()
    local markdown = markdown_settings()
    local buf = edit_fixture("basic_myst.md")
    local maps = buffer_maps(buf)
    for lhs in pairs(markdown.maps) do
      assert.is_not_nil(maps[lhs], lhs .. " is mapped in markdown buffers but not in myst")
    end
    if has_markdown_lua() then
      -- markdown.lua maps gO to a tree-sitter outline and starts tree-sitter
      assert.is_not_nil(maps.gO, "markdown.lua's gO mapping is missing")
      assert.is_function(maps.gO.callback)
      assert.is_not_nil(vim.treesitter.highlighter.active[buf])
    end
  end)

  it("runs users' markdown ftplugins, including after/ftplugin/markdown.lua", function()
    local root = vim.fn.tempname()
    local files = {
      [root .. "/rt/ftplugin/markdown_extra.lua"] = "vim.b.myst_spec_underscore = true",
      [root .. "/rt/ftplugin/markdown/extra.vim"] = "let b:myst_spec_dir = 1",
      [root .. "/after/ftplugin/markdown.lua"] = "vim.b.myst_spec_after = true",
    }
    for path, line in pairs(files) do
      vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
      vim.fn.writefile({ line }, path)
    end
    vim.opt.rtp:prepend(root .. "/rt")
    vim.opt.rtp:append(root .. "/after")

    local ok, err = pcall(function()
      local buf = edit_fixture("basic_myst.md")
      assert.equals("myst", vim.bo[buf].filetype)
      assert.is_true(vim.b[buf].myst_spec_underscore)
      assert.equals(1, vim.b[buf].myst_spec_dir)
      assert.is_true(vim.b[buf].myst_spec_after)
    end)

    vim.opt.rtp:remove(root .. "/rt")
    vim.opt.rtp:remove(root .. "/after")
    vim.fn.delete(root, "rf")
    if not ok then
      error(err, 0)
    end
  end)

  it("undoes markdown's settings when the filetype changes", function()
    local buf = edit_fixture("basic_myst.md")
    assert.is_not_nil(vim.treesitter.highlighter.active[buf])
    assert.is_not_nil(buffer_maps(buf)["]]"])

    vim.bo[buf].filetype = "text"

    assert.is_nil(buffer_maps(buf)["]]"])
    assert.is_nil(buffer_maps(buf).gO)
    if has_markdown_lua() then
      -- markdown.lua's undo stops tree-sitter
      assert.is_nil(vim.treesitter.highlighter.active[buf])
    end
  end)

  it("starts one highlighter, which setup()'s autocmd keeps", function()
    vim.v.errmsg = ""
    local buf = edit_fixture("basic_myst.md")
    local highlighter = vim.treesitter.highlighter.active[buf]
    assert.is_not_nil(highlighter)
    assert.equals("", vim.v.errmsg)

    -- What setup()'s FileType autocmd runs: a no-op on a highlighted buffer
    assert.is_true(require("myst-markdown.highlighting").setup_treesitter(buf))
    assert.equals(highlighter, vim.treesitter.highlighter.active[buf])
  end)

  it("starts highlighting on a myst buffer that has none", function()
    local buf = edit_fixture("basic_myst.md")
    vim.treesitter.stop(buf)
    assert.is_nil(vim.treesitter.highlighter.active[buf])

    assert.is_true(require("myst-markdown.highlighting").setup_treesitter(buf))
    assert.is_not_nil(vim.treesitter.highlighter.active[buf])
  end)
end)
