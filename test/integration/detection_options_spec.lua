-- One detection path: ftdetect/myst.lua decides the filetype with
-- lua/myst-markdown/filetype.lua, which reads the `detection` options when a
-- file opens. Nothing re-checks a buffer afterwards, and nothing is cached.

local myst = require("myst-markdown")
local config = require("myst-markdown.config")
local helpers = require("helpers")

--- Write `lines` to a new temporary file with extension `ext` and return its path.
---@param lines string[]
---@param ext string|nil
---@return string
local function temp_file(lines, ext)
  local path = vim.fn.tempname() .. "." .. (ext or "md")
  vim.fn.writefile(lines, path)
  return path
end

--- Edit `path` in a new buffer and return the filetype Neovim gave it.
---@param path string
---@return string
local function filetype_on_edit(path)
  local old = vim.fn.bufnr(path)
  if old > 0 then
    vim.api.nvim_buf_delete(old, { force = true })
  end
  vim.cmd("edit " .. vim.fn.fnameescape(path))
  return vim.bo.filetype
end

--- The filetype ftdetect gives a buffer named `name` holding `lines`, from
--- vim.filetype.match(), which runs the detection function and no autocmds.
---@param lines string[]
---@param name string|nil
---@return string|nil
local function detected(lines, name)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, vim.fn.tempname() .. "/" .. (name or "file.md"))
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ft = vim.filetype.match({ buf = buf })
  vim.api.nvim_buf_delete(buf, { force = true })
  return ft
end

--- Lines with `directive` on line `n`, after plain text.
---@param directive string
---@param n integer
---@return string[]
local function directive_on_line(directive, n)
  local lines = {}
  for i = 1, n - 1 do
    lines[i] = "Plain line " .. i
  end
  lines[n] = directive
  lines[n + 1] = "```"
  return lines
end

--- Lines of a small MyST file.
---@return string[]
local function cell_lines()
  return { "```{code-cell} python", "x = 1", "```" }
end

--- Capture vim.notify calls made by `fn`.
---@param fn function
---@return { msg: string, level: integer }[]
local function notifications(fn)
  local notify, notes = vim.notify, {}
  vim.notify = function(msg, level)
    table.insert(notes, { msg = msg, level = level })
  end
  local ok, err = pcall(fn)
  vim.notify = notify
  if not ok then
    error(err, 0)
  end
  return notes
end

--- Run `probe` (Lua source returning a table) in a new Neovim, with this
--- plugin on 'runtimepath' unless `on_rtp` is false, and return the table.
---@param probe string
---@param on_rtp boolean|nil
---@return table
local function in_new_neovim(probe, on_rtp)
  local script = vim.fn.tempname() .. ".lua"
  vim.fn.writefile(vim.split(probe, "\n"), script)
  local cmd = { vim.v.progpath, "--headless", "--clean", "-n" }
  if on_rtp ~= false then
    vim.list_extend(cmd, { "--cmd", "set rtp^=" .. vim.fn.fnameescape(vim.fn.getcwd()) })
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

describe("detection options", function()
  after_each(function()
    vim.g.filetype_md = nil
    myst.setup()
    vim.cmd("silent! %bwipeout!")
  end)

  describe("ftdetect calls the shared detection function", function()
    it("matches the configured default patterns, including names with a colon", function()
      -- ftdetect's own copy of the patterns had no ':'
      assert.equals("myst", detected({ "```{glue:figure} plot", "```" }))
      assert.equals("myst", detected({ "{glue:text}`x`" }))
      assert.equals("markdown", detected({ "# Title", "```python", "x = 1", "```" }))
    end)

    it("reads detection.scan_lines each time a file opens", function()
      -- Fewer lines than the default
      local path = temp_file(directive_on_line("```{code-cell} python", 40))
      assert.equals("myst", filetype_on_edit(path))
      myst.setup({ detection = { scan_lines = 39 } })
      assert.equals("markdown", filetype_on_edit(path))
      myst.setup({ detection = { scan_lines = 40 } })
      assert.equals("myst", filetype_on_edit(path))
      vim.fn.delete(path)

      -- More lines than the default
      local lines = directive_on_line("```{code-cell} python", 60)
      myst.setup()
      assert.equals("markdown", detected(lines))
      myst.setup({ detection = { scan_lines = 60 } })
      assert.equals("myst", detected(lines))
    end)

    it("uses a pattern under a key of its own", function()
      local lines = { "<!-- myst -->", "Some text" }
      assert.equals("markdown", detected(lines))
      myst.setup({ detection = { patterns = { own = "^<!%-%- myst %-%->" } } })
      assert.equals("myst", detected(lines))
    end)

    it("keeps a file markdown when a narrower pattern replaces a default one", function()
      local path = temp_file({ "# Title", "", "```{note}", "A note", "```" })
      assert.equals("myst", filetype_on_edit(path))

      myst.setup({ detection = { patterns = { myst_directive = "^```{code%-cell}" } } })
      assert.equals("markdown", filetype_on_edit(path))
      vim.fn.delete(path)
    end)

    it("leaves a file markdown when the plugin's modules are not on 'runtimepath'", function()
      -- As when a plugin manager sources ftdetect/ before it loads the plugin
      local path = temp_file({ "```{code-cell} python", "x = 1", "```" })
      local state = in_new_neovim(
        string.format(
          [[
vim.cmd.source(%q)
vim.cmd.edit(%q)
return { filetype = vim.bo.filetype, errmsg = vim.v.errmsg }
]],
          vim.fn.getcwd() .. "/ftdetect/myst.lua",
          path
        ),
        false
      )
      vim.fn.delete(path)
      assert.same({ filetype = "markdown", errmsg = "" }, state)
    end)

    it("answers a lookup without a buffer without loading the plugin's modules", function()
      -- With lazy.nvim's module loader, requiring a module loads the whole plugin, so
      -- vim.filetype.match({ filename = "x.md" }) must not require the detection module.
      local name = "myst-markdown.filetype"
      local module = package.loaded[name]
      local required = 0
      package.loaded[name] = nil
      package.preload[name] = function()
        required = required + 1
        return module
      end
      local ok, err = pcall(function()
        assert.equals("markdown", vim.filetype.match({ filename = "x.md" }))
        assert.equals("markdown", vim.filetype.match({ filename = "x.markdown" }))
        assert.equals(0, required)
        -- A buffer still goes to the module, so the hook above does see requires
        assert.equals("myst", detected({ "```{code-cell} python" }))
        assert.equals(1, required)
      end)
      package.preload[name] = nil
      package.loaded[name] = module
      assert(ok, err)
    end)

    it("detects MyST in every markdown file extension", function()
      for _, ext in ipairs({ "md", "markdown", "mdown", "mdwn", "mkd", "mkdn" }) do
        assert.equals("myst", detected({ "```{code-cell} python" }, "file." .. ext), ext)
        assert.equals("markdown", detected({ "# Title" }, "file." .. ext), ext)
      end
    end)
  end)

  describe("default patterns", function()
    it("detect directives in fences of four or more backticks", function()
      assert.equals("myst", detected({ "````{code-cell} python", "x = 1", "````" }))
      assert.equals("myst", detected({ "`````{figure} plot.png", "`````" }))
    end)

    it("detect directives in tilde fences", function()
      assert.equals("myst", detected({ "~~~{note}", "A note", "~~~" }))
      assert.equals("myst", detected({ "~~~~{code-cell} python", "x = 1", "~~~~" }))
    end)

    it("detect directives in colon fences", function()
      assert.equals("myst", detected({ ":::{note}", "A note", ":::" }))
      assert.equals("myst", detected({ "::::{important}", ":::{note}", ":::", "::::" }))
    end)

    it("detect fences indented by up to three spaces, not four", function()
      for _, fence in ipairs({ "```{note}", "~~~{note}", ":::{note}", "```{code-cell} python" }) do
        for indent = 1, 3 do
          local line = string.rep(" ", indent) .. fence
          assert.equals("myst", detected({ "- A list item", "", line }), line)
        end
        -- Four spaces make an indented code block, which shows the fence as text
        local line = "    " .. fence
        assert.equals("markdown", detected({ "Some text", "", line }), line)
      end
    end)

    it("detect jupytext's MyST format in the front matter", function()
      assert.equals(
        "myst",
        detected({
          "---",
          "jupytext:",
          "  text_representation:",
          "    extension: .md",
          "    format_name: myst",
          "    format_version: 0.13",
          "---",
          "",
          "# A notebook",
        })
      )
      assert.equals("myst", detected({ "---", "format_name: myst", "---" }))
    end)

    it("detect a role at the start of a line only when a backtick follows", function()
      assert.equals("myst", detected({ "{math}`x^2` is the square." }))
      assert.equals("myst", detected({ "{ref}`intro` explains it." }))
      assert.equals("markdown", detected({ "{foo} bar" }))
      assert.equals("markdown", detected({ "{placeholder}" }))
    end)

    it("leave a plain markdown file markdown", function()
      assert.equals(
        "markdown",
        detected({
          "---",
          "title: Notes",
          "---",
          "",
          "# Notes",
          "",
          "We pair notebooks with jupytext, whose header sets `format_name: myst`.",
          "",
          "```python",
          "x = {1, 2}",
          "```",
          "",
          "~~~",
          "plain tilde fence",
          "~~~",
          "",
          "::: note",
          "A colon fence without a directive",
          ":::",
          "",
          "{foo} bar, with {braces} in the text.",
          "",
          "    ```{note}",
          "    An indented code block that shows a directive",
          "    ```",
        })
      )
    end)

    it("turn off one at a time with false, and the others still apply", function()
      local notes = notifications(function()
        myst.setup({ detection = { patterns = { colon_directive = false, jupytext = false } } })
      end)
      assert.same({}, notes)
      assert.equals("markdown", detected({ ":::{note}", "A note", ":::" }))
      assert.equals("markdown", detected({ "---", "format_name: myst", "---" }))
      assert.equals("myst", detected({ "```{note}", "A note", "```" }))
      assert.equals("myst", detected({ "~~~{note}", "A note", "~~~" }))
      assert.is_false(config.get_value("detection.patterns.colon_directive"))

      myst.setup()
      assert.equals("myst", detected({ ":::{note}", "A note", ":::" }))
    end)
  end)

  describe("validation", function()
    it("rejects scan_lines = false, and MyST files are still detected", function()
      -- Validation skipped false, which then reached nvim_buf_get_lines, so every
      -- file opened as markdown
      local notes = notifications(function()
        myst.setup({ detection = { scan_lines = false } })
      end)
      assert.equals(1, #notes)
      assert.equals(vim.log.levels.ERROR, notes[1].level)
      assert.is_truthy(notes[1].msg:find("detection.scan_lines must be", 1, true), notes[1].msg)
      assert.equals(50, config.get_value("detection.scan_lines"))
      local path = temp_file({ "```{code-cell} python", "x = 1", "```" })
      assert.equals("myst", filetype_on_edit(path))
      vim.fn.delete(path)
    end)

    it("rejects a pattern set to true, and files still open", function()
      local notes = notifications(function()
        myst.setup({ detection = { scan_lines = 7, patterns = { code_cell = true } } })
      end)
      assert.equals(1, #notes)
      assert.equals(vim.log.levels.ERROR, notes[1].level)
      assert.is_truthy(
        notes[1].msg:find(
          "detection.patterns.code_cell must be a string, or false to turn the pattern off",
          1,
          true
        ),
        notes[1].msg
      )
      assert.equals(50, config.get_value("detection.scan_lines"))
      assert.equals("myst", detected({ "```{code-cell} python", "```" }))
    end)

    for _, case in ipairs({
      { pattern = "", reason = "must not be empty" },
      { pattern = "^```{[%w", reason = "is not a valid Lua pattern" },
      { pattern = "a[", reason = "is not a valid Lua pattern" },
      { pattern = "%s*(", reason = "is not a valid Lua pattern" },
      { pattern = "^", reason = "matches an empty line" },
      { pattern = ".*", reason = "matches an empty line" },
      { pattern = "^%s*$", reason = "matches an empty line" },
      { pattern = "%s*", reason = "matches an empty line" },
    }) do
      it(("rejects the pattern %q, and files still open"):format(case.pattern), function()
        local notes = notifications(function()
          myst.setup({ detection = { scan_lines = 7, patterns = { own = case.pattern } } })
        end)
        assert.equals(1, #notes)
        assert.equals(vim.log.levels.ERROR, notes[1].level)
        assert.is_truthy(
          notes[1].msg:find(
            "Invalid configuration: detection.patterns.own " .. case.reason,
            1,
            true
          ),
          notes[1].msg
        )
        -- setup() applied none of the options
        assert.equals(50, config.get_value("detection.scan_lines"))
        assert.is_nil(config.get_value("detection.patterns.own"))

        -- Opening markdown files raises no error, and a file with an empty line
        -- stays markdown
        vim.v.errmsg = ""
        local path = temp_file({ "a line", "", "```{code-cell} python", "```" })
        assert.equals("myst", filetype_on_edit(path))
        assert.equals("markdown", detected({ "another line", "" }))
        assert.equals("", vim.v.errmsg)
        vim.fn.delete(path)
      end)
    end
  end)

  describe("filetype option", function()
    local cell = { "# Lecture", "", "```{code-cell} python", "def f(x):", "    return x", "```" }

    it("gives MyST files the myst filetype by default, with vim.b.myst set", function()
      local path = temp_file(cell)
      assert.equals("myst", filetype_on_edit(path))
      assert.is_true(vim.b.myst)
      vim.fn.delete(path)

      path = temp_file({ "# Plain", "", "```python", "x = 1", "```" })
      assert.equals("markdown", filetype_on_edit(path))
      assert.is_nil(vim.b.myst)
      vim.fn.delete(path)
    end)

    it('keeps the markdown filetype with filetype = "markdown", and sets vim.b.myst', function()
      myst.setup({ filetype = "markdown" })
      local path = temp_file(cell)
      assert.equals("markdown", filetype_on_edit(path))
      assert.is_true(vim.b.myst)
      vim.fn.delete(path)

      path = temp_file({ "# Plain" })
      assert.equals("markdown", filetype_on_edit(path))
      assert.is_nil(vim.b.myst)
      vim.fn.delete(path)

      -- Read when the file opens, like the detection options
      myst.setup()
      assert.equals("myst", detected(cell))
    end)

    it("clears vim.b.myst when a buffer is detected again and is no longer MyST", function()
      for _, value in ipairs({ "myst", "markdown" }) do
        myst.setup({ filetype = value })
        local path = temp_file(cell)
        filetype_on_edit(path)
        assert.is_true(vim.b.myst, value)
        vim.fn.writefile({ "# Plain now" }, path)
        vim.cmd("edit!")
        assert.equals("markdown", vim.bo.filetype, value)
        assert.is_nil(vim.b.myst, value)
        vim.fn.delete(path)
      end
    end)

    it('highlights code cells under filetype = "markdown"', function()
      if not helpers.require_parser("python") then
        return
      end
      myst.setup({ filetype = "markdown" })
      local path = temp_file(cell)
      assert.equals("markdown", filetype_on_edit(path))
      local buf = vim.api.nvim_get_current_buf()
      -- From Neovim 0.12 markdown's ftplugin starts tree-sitter; on 0.11, as for any
      -- markdown buffer, the user's own setup does (nvim-treesitter's highlight module).
      if not vim.treesitter.highlighter.active[buf] then
        vim.treesitter.start(buf, "markdown")
      end
      vim.treesitter.get_parser(buf):parse(true)
      -- "def" on line 4
      local langs = {}
      for _, capture in ipairs(vim.treesitter.get_captures_at_pos(buf, 3, 0)) do
        langs[capture.lang] = true
      end
      assert.is_true(langs.python == true, vim.inspect(langs))
      vim.fn.delete(path)
    end)

    it('is an error unless "myst" or "markdown", and files still open', function()
      for _, bad in ipairs({ "rst", "MyST", true, 1 }) do
        local notes = notifications(function()
          myst.setup({ filetype = bad, detection = { scan_lines = 3 } })
        end)
        assert.equals(1, #notes, vim.inspect(notes))
        assert.equals(vim.log.levels.ERROR, notes[1].level)
        assert.is_truthy(notes[1].msg:find('filetype must be "myst" or "markdown"', 1, true))
        -- None of the options applied
        assert.equals(50, config.get_value("detection.scan_lines"))
        assert.equals("myst", config.get_value("filetype"))
        assert.equals("myst", detected(cell))
      end
    end)
  end)

  describe("g:filetype_md", function()
    it("is the filetype of a markdown file that isn't MyST, in every extension", function()
      vim.g.filetype_md = "pandoc"
      for _, ext in ipairs({ "md", "markdown", "mdown", "mdwn", "mkd", "mkdn" }) do
        assert.equals("pandoc", detected({ "# Title" }, "file." .. ext), ext)
        assert.equals("myst", detected(cell_lines(), "file." .. ext), ext)
      end
      -- A lookup without a buffer, as in Neovim's own detection
      assert.equals("pandoc", vim.filetype.match({ filename = "x.md" }))
    end)

    it('leaves MyST files markdown under filetype = "markdown"', function()
      vim.g.filetype_md = "pandoc"
      myst.setup({ filetype = "markdown" })
      assert.equals("markdown", detected(cell_lines()))
      assert.equals("pandoc", detected({ "# Title" }))
    end)

    it("is not used when unset", function()
      assert.is_nil(vim.g.filetype_md)
      assert.equals("markdown", detected({ "# Title" }))
      assert.equals("markdown", vim.filetype.match({ filename = "x.md" }))
    end)

    it("is used when the plugin's modules are not on 'runtimepath'", function()
      local path = temp_file({ "```{code-cell} python", "x = 1", "```" })
      local state = in_new_neovim(
        string.format(
          [[
vim.g.filetype_md = "pandoc"
vim.cmd.source(%q)
vim.cmd.edit(%q)
return { filetype = vim.bo.filetype }
]],
          vim.fn.getcwd() .. "/ftdetect/myst.lua",
          path
        ),
        false
      )
      vim.fn.delete(path)
      assert.same({ filetype = "pandoc" }, state)
    end)
  end)

  describe("no re-check and no cache", function()
    it("keeps an explicit :set filetype=markdown on a MyST file", function()
      local path = temp_file({ "```{code-cell} python", "x = 1", "```" })
      assert.equals("myst", filetype_on_edit(path))

      vim.cmd("set filetype=markdown")
      assert.equals("markdown", vim.bo.filetype)
      vim.cmd("doautocmd FileType markdown")
      assert.equals("markdown", vim.bo.filetype)
      vim.fn.delete(path)
    end)

    it("setup() adds no autocmds for markdown buffers and no cache", function()
      local events = { "FileType", "BufWritePost", "BufDelete" }
      for _, autocmd in ipairs(vim.api.nvim_get_autocmds({ event = events })) do
        if (autocmd.group_name or ""):find("^MystMarkdown") then
          -- Only highlighting's FileType myst autocmd
          assert.equals("FileType", autocmd.event, vim.inspect(autocmd))
          assert.equals("myst", autocmd.pattern, vim.inspect(autocmd))
        end
      end
      local filetype = require("myst-markdown.filetype")
      assert.is_nil(filetype.clear_cache)
      assert.is_nil(filetype.clear_all_caches)
      assert.is_nil(config.defaults.performance)
    end)

    it("detects from the buffer's current lines, with performance.cache_enabled set", function()
      notifications(function()
        myst.setup({ performance = { cache_enabled = true } })
      end)
      local detect = require("myst-markdown.filetype").detect_myst
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "```{code-cell} python" })
      assert.is_true(detect(buf))
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "# Plain" })
      assert.is_false(detect(buf))
      vim.api.nvim_buf_delete(buf, { force = true })
    end)
  end)

  describe("performance.cache_enabled", function()
    it("warns once per session when set, and setup() applies the other options", function()
      local state = in_new_neovim([[
local notes = {}
vim.notify = function(msg, level)
  table.insert(notes, { msg = msg, level = level })
end
local myst = require("myst-markdown")
myst.setup({ performance = { cache_enabled = true }, detection = { scan_lines = 7 } })
local scan_lines = require("myst-markdown.config").get_value("detection.scan_lines")
myst.setup({ performance = { cache_enabled = false } })
myst.setup({ performance = { cache_enabled = true } })
return { notes = notes, scan_lines = scan_lines }
]])
      assert.equals(1, #state.notes, vim.inspect(state.notes))
      assert.equals(vim.log.levels.WARN, state.notes[1].level)
      assert.is_truthy(
        state.notes[1].msg:find("performance.cache_enabled has been removed", 1, true),
        state.notes[1].msg
      )
      assert.equals(7, state.scan_lines)
    end)

    it("is not warned about when not set", function()
      local notes = notifications(function()
        myst.setup()
        myst.setup({ detection = { scan_lines = 10 } })
        myst.setup({ performance = {} })
      end)
      assert.same({}, notes)
    end)
  end)
end)
