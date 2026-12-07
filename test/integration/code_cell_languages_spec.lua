-- Every documented code-cell language alias is injected with its own parser in
-- {code-cell}, {code-block}, {code} and {sourcecode} blocks, nothing else is,
-- and each region is injected once.

local helpers = require("helpers")

--- Documented code-cell aliases and the parser each must inject.
--- README.md and doc/myst-markdown.txt list exactly these aliases.
local ALIASES = {
  { "python", "python" },
  { "python3", "python" },
  { "ipython", "python" },
  { "ipython3", "python" },
  { "javascript", "javascript" },
  { "js", "javascript" },
  { "typescript", "typescript" },
  { "ts", "typescript" },
  { "bash", "bash" },
  { "sh", "bash" },
  { "r", "r" },
  { "julia", "julia" },
  { "c", "c" },
  { "cpp", "cpp" },
  { "rust", "rust" },
  { "go", "go" },
}

--- MyST directives whose argument names the block's language.
local DIRECTIVES = { "code-cell", "code-block", "code", "sourcecode" }

--- Create a myst buffer with `lines`, parse it with injections, and return the
--- buffer and its markdown language tree.
---@param lines string[]
---@return integer buf, vim.treesitter.LanguageTree parser
local function parse_myst(lines)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = "myst"
  local parser = vim.treesitter.get_parser(buf, "markdown")
  parser:parse(true)
  return buf, parser
end

--- Languages injected into the buffer, other than markdown_inline.
---@param parser vim.treesitter.LanguageTree
---@return string[]
local function code_languages(parser)
  local langs = {}
  for lang in pairs(parser:children()) do
    if lang ~= "markdown_inline" then
      table.insert(langs, lang)
    end
  end
  table.sort(langs)
  return langs
end

--- Number of regions injected for `lang` (0 if none).
---@param parser vim.treesitter.LanguageTree
---@param lang string
---@return integer
local function region_count(parser, lang)
  local child = parser:children()[lang]
  if not child then
    return 0
  end
  local n = 0
  for _ in pairs(child:included_regions()) do
    n = n + 1
  end
  return n
end

--- Number of nodes in the markdown tree matched by `query_text`.
---@param parser vim.treesitter.LanguageTree
---@param buf integer
---@param query_text string
---@return integer
local function node_count(parser, buf, query_text)
  local query = vim.treesitter.query.parse("markdown", query_text)
  local n = 0
  for _ in query:iter_captures(parser:trees()[1]:root(), buf) do
    n = n + 1
  end
  return n
end

describe("code-cell languages", function()
  after_each(function()
    vim.cmd("silent! bufdo bwipeout!")
  end)

  for _, directive in ipairs(DIRECTIVES) do
    describe("{" .. directive .. "}", function()
      for _, case in ipairs(ALIASES) do
        local alias, lang = case[1], case[2]
        it(("injects %s for {%s} %s"):format(lang, directive, alias), function()
          if not helpers.require_parser(lang) then
            return
          end
          local _, parser = parse_myst({ "```{" .. directive .. "} " .. alias, "x = 1", "```" })

          assert.same({ lang }, code_languages(parser))
          assert.equals(lang, parser:language_for_range({ 1, 0, 1, 1 }):lang())
        end)
      end

      it("injects nothing for a block whose language has no parser", function()
        local _, parser =
          parse_myst({ "```{" .. directive .. "} no_such_language", "x = 1", "```" })
        assert.same({}, code_languages(parser))
      end)

      for _, case in ipairs({ { "json", "javascript" }, { "tsx", "typescript" } }) do
        local word, wrong = case[1], case[2]
        it(("does not inject %s for {%s} %s"):format(wrong, directive, word), function()
          if not helpers.require_parser(wrong) then
            return
          end
          local _, parser = parse_myst({ "```{" .. directive .. "} " .. word, "{}", "```" })
          assert.is_false(vim.tbl_contains(code_languages(parser), wrong))
          assert.are_not.equals(wrong, parser:language_for_range({ 1, 0, 1, 1 }):lang())
        end)
      end
    end)
  end

  it("injects nothing for other directives with a language-like argument", function()
    if not helpers.require_parser("python") then
      return
    end
    for _, directive in ipairs({ "note", "code-cellx", "math-block" }) do
      local _, parser = parse_myst({ "```{" .. directive .. "} python", "x = 1", "```" })
      assert.same({}, code_languages(parser), directive)
    end
  end)

  it("injects each paragraph and each fenced code block exactly once", function()
    if not helpers.require_parser("python") then
      return
    end
    local buf, parser = parse_myst({
      "First paragraph with *emphasis*.",
      "",
      "Second paragraph.",
      "",
      "```python",
      "a = 1",
      "```",
      "",
      "Third paragraph.",
      "",
      "```{code-cell} python",
      "b = 2",
      "```",
      "",
      "```python",
      "c = 3",
      "```",
    })

    assert.equals(3, node_count(parser, buf, "(inline) @i"))
    assert.equals(3, region_count(parser, "markdown_inline"))
    assert.equals(3, node_count(parser, buf, "(fenced_code_block) @f"))
    assert.equals(3, region_count(parser, "python"))
  end)

  it("resolves the registered aliases without setup()", function()
    for _, lang in ipairs({ "python", "javascript", "typescript", "bash" }) do
      if not helpers.require_parser(lang) then
        return
      end
    end

    -- A fresh Neovim that loads this plugin's plugin/ scripts but never calls
    -- setup(), and does not load nvim-treesitter (which registers js/ts/sh too).
    local script = vim.fn.tempname() .. ".lua"
    vim.fn.writefile({
      'local out = { tostring(package.loaded["myst-markdown"] ~= nil) }',
      'for _, word in ipairs({ "python3", "ipython", "ipython3", "js", "ts", "sh" }) do',
      "  local buf = vim.api.nvim_create_buf(false, true)",
      '  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "```{code-cell} " .. word, "x", "```" })',
      '  local parser = vim.treesitter.get_parser(buf, "markdown")',
      "  parser:parse(true)",
      '  table.insert(out, word .. "=" .. parser:language_for_range({ 1, 0, 1, 1 }):lang())',
      "end",
      'io.stdout:write(table.concat(out, " "))',
    }, script)
    local result = vim
      .system({
        vim.v.progpath,
        "--headless",
        "--clean",
        "--cmd",
        "set rtp^=" .. vim.fn.getcwd(),
        "--cmd",
        "set rtp+=" .. vim.fn.stdpath("data") .. "/site",
        "-c",
        "luafile " .. script,
        "-c",
        "qa!",
      }, { text = true })
      :wait()
    vim.fn.delete(script)

    assert.equals(0, result.code, result.stderr)
    assert.equals(
      "false python3=python ipython=python ipython3=python js=javascript ts=typescript sh=bash",
      result.stdout
    )
  end)
end)
