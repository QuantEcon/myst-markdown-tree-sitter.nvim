-- Tests for :checkhealth myst-markdown (lua/myst-markdown/health.lua).
-- Each check is driven to its ok and to its warning or error by changing
-- Neovim's state for one test; after_each restores it.

local health = require("myst-markdown.health")
local utils = require("myst-markdown.utils")
local helpers = require("helpers")

--- This plugin's root as the health check shows it: resolved, with forward
--- slashes, and ~ for the home directory (CI's checkout is under it).
local function shown_root()
  return vim.fn.fnamemodify(vim.fs.normalize(vim.fn.resolve(utils.plugin_root())), ":~")
end

--- Undo functions for the running test, run in reverse by after_each.
local undo = {}

--- Set tbl[key] = value until the test ends.
local function set(tbl, key, value)
  local old = tbl[key]
  tbl[key] = value
  table.insert(undo, function()
    tbl[key] = old
  end)
end

--- Append `dir` to 'runtimepath' until the test ends.
local function append_rtp(dir)
  local saved = vim.o.runtimepath
  vim.opt.runtimepath:append(dir)
  table.insert(undo, function()
    vim.o.runtimepath = saved
  end)
end

--- Make a temporary directory holding `files` (relative path -> text), removed
--- when the test ends. Returns its absolute path with symlinks resolved.
---@param files table<string, string>
---@return string
local function make_dir(files)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  dir = vim.fs.normalize(vim.fn.resolve(dir))
  table.insert(undo, function()
    vim.fn.delete(dir, "rf")
  end)
  for rel, text in pairs(files) do
    local path = dir .. "/" .. rel
    vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
    vim.fn.writefile(vim.split(text, "\n"), path)
  end
  return dir
end

--- Make parser loading fail for each language in `langs`, until the test ends.
---@param langs string[]
local function without_parsers(langs)
  local inspect = vim.treesitter.language.inspect
  set(vim.treesitter.language, "inspect", function(lang)
    if vim.tbl_contains(langs, lang) then
      error("no such language: " .. lang)
    end
    return inspect(lang)
  end)
end

--- Make every parser load, until the test ends.
local function with_all_parsers()
  set(vim.treesitter.language, "inspect", function()
    return {}
  end)
end

--- Make vim.version() and has("nvim-x.y.z") answer as Neovim
--- `major.minor.patch` would, until the test ends.
local function with_version(major, minor, patch)
  local has = vim.fn.has
  set(vim.fn, "has", function(feature)
    local a, b, c = feature:match("^nvim%-(%d+)%.(%d+)%.(%d+)$")
    if not a then
      return has(feature)
    end
    local want = { tonumber(a), tonumber(b), tonumber(c) }
    local have = { major, minor, patch }
    for i = 1, 3 do
      if have[i] ~= want[i] then
        return have[i] > want[i] and 1 or 0
      end
    end
    return 1
  end)
  set(
    vim,
    "version",
    setmetatable({}, {
      __index = vim.version,
      __call = function()
        return { major = major, minor = minor, patch = patch }
      end,
    })
  )
end

--- Run health.check() with vim.health stubbed. Returns the reports by section:
--- { [section] = { { kind = "ok", msg = ..., advice = ... }, ... } }.
local function run_check()
  local reports, section = {}, nil
  local saved = {}
  for _, kind in ipairs({ "start", "ok", "info", "warn", "error" }) do
    saved[kind] = vim.health[kind]
    vim.health[kind] = function(msg, advice)
      if kind == "start" then
        section = msg
        reports[section] = {}
      else
        table.insert(reports[section], { kind = kind, msg = msg, advice = advice })
      end
    end
  end
  local ok, err = pcall(health.check)
  for kind, fn in pairs(saved) do
    vim.health[kind] = fn
  end
  assert(ok, err)
  return reports
end

--- The first report in `section` of `kind` whose message contains `text`.
local function find(reports, section, kind, text)
  for _, r in ipairs(reports[section] or {}) do
    if r.kind == kind and r.msg:find(text, 1, true) then
      return r
    end
  end
  return nil
end

--- Assert `section` has a report of `kind` containing `text`; return it.
local function expect(reports, section, kind, text)
  local r = find(reports, section, kind, text)
  assert(
    r,
    ("no %s report containing %q in section %q:\n%s"):format(
      kind,
      text,
      section,
      vim.inspect(reports[section])
    )
  )
  return r
end

--- Number of reports of `kind` in `section`.
local function count(reports, section, kind)
  local n = 0
  for _, r in ipairs(reports[section] or {}) do
    if r.kind == kind then
      n = n + 1
    end
  end
  return n
end

--- Advice as one string, for searching.
local function advice_text(r)
  local advice = r.advice
  if type(advice) == "table" then
    return table.concat(advice, "\n")
  end
  return advice or ""
end

describe("health check", function()
  after_each(function()
    for i = #undo, 1, -1 do
      undo[i]()
    end
    undo = {}
  end)

  it("is what :checkhealth myst-markdown runs, with no errors here", function()
    vim.cmd("checkhealth myst-markdown")
    local buf = vim.fn.bufnr("health://")
    assert.is_true(buf > 0)
    -- From Neovim 0.13 (nightly), the report is written on later event-loop turns.
    vim.wait(2000, function()
      return vim.bo[buf].filetype == "checkhealth"
    end)
    local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
    vim.cmd("bwipeout! " .. buf)
    assert.is_truthy(text:find("myst-markdown:", 1, true), text)
    assert.is_truthy(text:find("`myst` filetype uses the markdown parser", 1, true), text)
    assert.is_falsy(text:find("ERROR", 1, true), text)
  end)

  describe("Neovim version", function()
    it("is ok from 0.10 and reports the plugin version", function()
      local r = run_check()
      local v = vim.version()
      expect(r, "Versions", "ok", ("Neovim %d.%d.%d"):format(v.major, v.minor, v.patch))
      expect(r, "Versions", "info", require("myst-markdown.version"))
      assert.equals(0, count(r, "Versions", "warn") + count(r, "Versions", "error"))
    end)

    for _, case in ipairs({
      { branch = "main", text = "nvim-treesitter: main branch" },
      { branch = "master", text = "nvim-treesitter: master branch" },
      { branch = nil, text = "nvim-treesitter: not installed" },
    }) do
      it("reports " .. case.text, function()
        helpers.with_treesitter_branch(case.branch, function()
          expect(run_check(), "Versions", "info", case.text)
        end)
      end)
    end

    it("warns on 0.9, where code-cell aliases and {math} styling need 0.10", function()
      with_version(0, 9, 5)
      local r = run_check()
      expect(r, "Versions", "warn", "Neovim 0.9.5")
      expect(r, "Versions", "warn", "`ipython3`")
      expect(r, "Versions", "warn", "@markup.math")
    end)

    it("is an error before 0.9, which cannot run the injection queries", function()
      with_version(0, 8, 3)
      local r = run_check()
      expect(r, "Versions", "error", "Neovim 0.8.3")
      expect(r, "Versions", "error", "need Neovim 0.9")
    end)
  end)

  describe("markdown parsers", function()
    it("are ok when they load", function()
      local r = run_check()
      expect(r, "Parsers", "ok", "markdown parser")
      expect(r, "Parsers", "ok", "markdown_inline parser")
    end)

    it("are errors when they do not load", function()
      without_parsers({ "markdown", "markdown_inline" })
      local r = run_check()
      expect(r, "Parsers", "error", "markdown parser does not load")
      expect(r, "Parsers", "error", "markdown_inline parser does not load")
      -- Only the myst -> markdown mapping is still ok
      assert.equals(1, count(r, "Parsers", "ok"))
    end)
  end)

  describe("myst -> markdown mapping", function()
    it("is ok when myst uses the markdown parser", function()
      local r = run_check()
      expect(r, "Parsers", "ok", "`myst` filetype uses the markdown parser")
    end)

    it("is an error when myst is mapped to another parser", function()
      vim.treesitter.language.register("myst_test_other", "myst")
      table.insert(undo, function()
        vim.treesitter.language.register("markdown", "myst")
      end)
      local r = run_check()
      local e = expect(r, "Parsers", "error", "uses the `myst_test_other` parser, not markdown")
      assert.is_truthy(advice_text(e):find("plugin/myst-markdown.lua", 1, true))
    end)
  end)

  describe("query files", function()
    it("are ok when this plugin's files are among the loaded ones", function()
      local r = run_check()
      for _, kind in ipairs({ "injections", "highlights" }) do
        local rel = "queries/markdown/" .. kind .. ".scm"
        expect(r, "Query files", "ok", "This plugin's " .. rel .. " is loaded")
        local list = expect(r, "Query files", "info", "markdown " .. kind .. ":")
        assert.is_truthy(list.msg:find(shown_root() .. "/" .. rel, 1, true), list.msg)
      end
      assert.equals(0, count(r, "Query files", "error"))
    end)

    it("are errors when this plugin is not on 'runtimepath'", function()
      local root = make_dir({ ["README"] = "not on the runtimepath" })
      set(utils, "plugin_root", function()
        return root
      end)
      local r = run_check()
      expect(r, "Query files", "error", "injections.scm is not on 'runtimepath'")
      expect(r, "Query files", "error", "highlights.scm is not on 'runtimepath'")
    end)

    it("are errors naming the file that replaces one without ;; extends", function()
      local root = make_dir({
        ["queries/markdown/injections.scm"] = "; no extends here\n(fenced_code_block) @x",
        ["queries/markdown/highlights.scm"] = "; no extends here\n(fenced_code_block) @x",
      })
      append_rtp(root)
      set(utils, "plugin_root", function()
        return root
      end)
      local r = run_check()
      for _, kind in ipairs({ "injections", "highlights" }) do
        local rel = "queries/markdown/" .. kind .. ".scm"
        local e = expect(r, "Query files", "error", rel .. " has no `;; extends` line")
        local base = e.msg:match("so (.-) replaces it")
        assert.is_truthy(base, e.msg)
        assert.is_truthy(vim.endswith(base, rel), base)
        assert.is_falsy(base:find(root, 1, true), base)
      end
    end)

    it("are errors when the combined query does not parse", function()
      set(vim.treesitter.query, "get", function()
        error('Query error at 1:2. Invalid node type "no_such_node"')
      end)
      local r = run_check()
      for _, kind in ipairs({ "injections", "highlights" }) do
        local e =
          expect(r, "Query files", "error", "The markdown " .. kind .. " query does not parse")
        assert.is_truthy(e.msg:find("Invalid node type", 1, true), e.msg)
        local rel = "queries/markdown/" .. kind .. ".scm"
        assert.is_truthy(advice_text(e):find(shown_root() .. "/" .. rel, 1, true), advice_text(e))
      end
    end)
  end)

  describe("code-cell languages", function()
    it("are ok when every parser loads", function()
      with_all_parsers()
      local r = run_check()
      expect(
        r,
        "Code-cell languages",
        "ok",
        "Parsers found: python, javascript, typescript, bash, r, julia, c, cpp, rust, go"
      )
      expect(r, "Code-cell languages", "ok", "latex parser found")
      assert.equals(0, count(r, "Code-cell languages", "warn"))
    end)

    it("warn about missing parsers, and that LaTeX needs the tree-sitter CLI", function()
      without_parsers({ "r", "julia", "latex" })
      local executable = vim.fn.executable
      set(vim.fn, "executable", function(name)
        if name == "tree-sitter" then
          return 0
        end
        return executable(name)
      end)
      local r = run_check()
      expect(r, "Code-cell languages", "ok", "Parsers found: python, javascript, typescript, bash")
      local w = expect(r, "Code-cell languages", "warn", "No parser for: r, julia.")
      assert.is_truthy(advice_text(w):find(":TSInstall r julia", 1, true))
      local latex = expect(r, "Code-cell languages", "warn", "No latex parser")
      assert.is_truthy(advice_text(latex):find("tree-sitter CLI (`tree-sitter` is not", 1, true))
    end)

    it("say when the tree-sitter CLI is on PATH", function()
      without_parsers({ "latex" })
      set(vim.fn, "executable", function()
        return 1
      end)
      local r = run_check()
      local latex = expect(r, "Code-cell languages", "warn", "No latex parser")
      assert.is_truthy(advice_text(latex):find("(`tree-sitter` is on your PATH)", 1, true))
      assert.is_nil(find(r, "Code-cell languages", "warn", "No parser for"))
    end)
  end)

  describe("other plugins' myst filetype files", function()
    it("are ok when there are none", function()
      local r = run_check()
      expect(r, "Filetype", "ok", "No other plugin has")
    end)

    it("are warnings listing each file outside this plugin", function()
      local dir = make_dir({
        ["ftplugin/myst.vim"] = "setlocal tabstop=4",
        ["ftdetect/mystmd.vim"] = "au BufRead *.myst setfiletype myst",
        ["ftdetect/other.vim"] = "au BufRead *.foo setfiletype foo",
      })
      append_rtp(dir)
      local r = run_check()
      local w = expect(r, "Filetype", "warn", "Other plugins have runtime files")
      assert.is_truthy(w.msg:find(dir .. "/ftplugin/myst.vim", 1, true), w.msg)
      assert.is_truthy(w.msg:find(dir .. "/ftdetect/mystmd.vim", 1, true), w.msg)
      assert.is_falsy(w.msg:find("other.vim", 1, true), w.msg)
      assert.is_falsy(w.msg:find(shown_root(), 1, true), w.msg)
    end)

    it("are info, not warnings, when they are in the user's config", function()
      local dir = make_dir({ ["after/ftplugin/myst.lua"] = "vim.bo.tabstop = 4" })
      append_rtp(dir .. "/after")
      local stdpath = vim.fn.stdpath
      set(vim.fn, "stdpath", function(what)
        if what == "config" then
          return dir
        end
        return stdpath(what)
      end)
      local r = run_check()
      expect(r, "Filetype", "ok", "No other plugin has")
      local i = expect(r, "Filetype", "info", "Your config has runtime files")
      assert.is_truthy(i.msg:find(dir .. "/after/ftplugin/myst.lua", 1, true), i.msg)
    end)
  end)

  describe("on older Neovim", function()
    it("reports with vim.health.report_* before 0.10", function()
      local calls = {}
      local old = {}
      for _, kind in ipairs({ "start", "ok", "info", "warn", "error" }) do
        old["report_" .. kind] = function(msg)
          table.insert(calls, kind .. ": " .. msg)
        end
      end
      set(vim, "health", old)
      health.check()
      assert.is_true(vim.tbl_contains(calls, "start: Parsers"), vim.inspect(calls))
      assert.is_true(vim.tbl_contains(calls, "ok: markdown parser"), vim.inspect(calls))
    end)

    it("uses the 0.8 names of the tree-sitter functions", function()
      local language, query = vim.treesitter.language, vim.treesitter.query
      local inspect = language.inspect
      set(language, "require_language", function(lang)
        inspect(lang)
        return true
      end)
      set(language, "inspect", nil)
      set(language, "get_lang", nil)
      set(query, "get_query_files", query.get_files)
      set(query, "get_files", nil)
      -- Neovim 0.8 maps filetypes to parsers in nvim-treesitter's table
      set(package.loaded, "nvim-treesitter.parsers", {
        filetype_to_parsername = { myst = "markdown" },
      })
      local r = run_check()
      expect(r, "Parsers", "ok", "markdown parser")
      expect(r, "Parsers", "ok", "`myst` filetype uses the markdown parser")
      expect(r, "Query files", "ok", "injections.scm is loaded")
    end)
  end)
end)
