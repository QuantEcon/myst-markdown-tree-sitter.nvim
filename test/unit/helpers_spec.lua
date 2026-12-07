-- Tests for test/helpers.lua: a test that needs a missing parser fails under
-- CI and goes pending locally.

local helpers = require("helpers")

local MISSING = "myst_test_no_such_parser"

--- Run `fn` with the CI environment variable set to `value` (nil unsets it),
--- restoring it afterwards.
local function with_ci(value, fn)
  local saved = vim.env.CI
  vim.env.CI = value
  local ok, a, b = pcall(fn)
  vim.env.CI = saved
  if not ok then
    error(a, 0)
  end
  return a, b
end

--- Create an empty file at `path`, and its directory.
---@param path string
local function touch(path)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile({}, path)
end

--- Run `probe`, the body of a Lua function returning a table, in
--- `nvim --clean --headless -l` (the binary `nvim`, default this one) with `env`
--- added to the environment and test/helpers.lua loaded as `helpers`, and
--- return the table.
---@param probe string
---@param env table<string, string>
---@param nvim string|nil
---@return table
local function in_clean_neovim(probe, env, nvim)
  local script = vim.fn.tempname() .. ".lua"
  local lines = {
    ("package.path = %q .. package.path"):format(vim.g.myst_test_dir .. "/?.lua;"),
    'local helpers = require("helpers")',
    "local result = (function()",
  }
  vim.list_extend(lines, vim.split(probe, "\n"))
  vim.list_extend(lines, { "end)()", "io.stdout:write(vim.json.encode(result))" })
  vim.fn.writefile(lines, script)
  local cmd = { nvim or vim.v.progpath, "--clean", "--headless", "-l", script }
  local r = vim.system(cmd, { text = true, env = env }):wait()
  vim.fn.delete(script)
  assert(r.code == 0, r.stderr)
  return vim.json.decode(r.stdout)
end

--- Make a copy of this Neovim at `prefix` (<prefix>/bin/nvim, with lib/ and
--- share/ linked to its own) and return its binary, or nil, after marking the
--- test pending, when this Neovim's parsers are not in <its prefix>/lib/nvim/parser.
---@param prefix string
---@return string?
local function neovim_at(prefix)
  local own = vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.v.progpath)))
  if helpers.neovim_parser("markdown") ~= own .. "/lib/nvim/parser/markdown.so" then
    pending("this Neovim's parsers are not in " .. own .. "/lib/nvim/parser")
    return nil
  end
  vim.fn.mkdir(prefix .. "/bin", "p")
  assert(vim.uv.fs_copyfile(vim.v.progpath, prefix .. "/bin/nvim"))
  assert(vim.uv.fs_chmod(prefix .. "/bin/nvim", tonumber("755", 8)))
  assert(vim.uv.fs_symlink(own .. "/lib", prefix .. "/lib"))
  assert(vim.uv.fs_symlink(own .. "/share", prefix .. "/share"))
  return prefix .. "/bin/nvim"
end

describe("test helpers", function()
  it("lists every documented code-cell parser, markdown and LaTeX", function()
    for _, lang in ipairs({
      "markdown",
      "markdown_inline",
      "python",
      "javascript",
      "typescript",
      "bash",
      "r",
      "julia",
      "c",
      "cpp",
      "rust",
      "go",
      "latex",
    }) do
      assert.is_true(vim.tbl_contains(helpers.parsers, lang), lang .. " missing")
    end
  end)

  it("has_parser is true for an installed parser and false for a missing one", function()
    assert.is_true(helpers.has_parser("markdown"))
    assert.is_false(helpers.has_parser(MISSING))
  end)

  it("in_ci follows the CI environment variable", function()
    assert.is_true(with_ci("true", helpers.in_ci))
    assert.is_true(with_ci("1", helpers.in_ci))
    assert.is_false(with_ci(nil, helpers.in_ci))
    assert.is_false(with_ci("false", helpers.in_ci))
    assert.is_false(with_ci("0", helpers.in_ci))
  end)

  it("require_parser returns true for an installed parser, CI or not", function()
    assert.is_true(with_ci("true", function()
      return helpers.require_parser("markdown")
    end))
    assert.is_true(with_ci(nil, function()
      return helpers.require_parser("markdown")
    end))
  end)

  it("require_parser fails the test under CI when the parser is missing", function()
    local ok, err = with_ci("true", function()
      return pcall(helpers.require_parser, MISSING)
    end)
    assert.is_false(ok)
    assert.matches(MISSING .. " parser not installed", err)
  end)

  describe("on Neovim 0.11, without nvim-treesitter", function()
    it("neovim_parser finds the parsers Neovim ships, not those in a site directory", function()
      -- Neovim at /usr/bin/nvim, parsers of others in /usr/local/share/nvim/site
      -- (XDG_DATA_DIRS), which is on 'runtimepath', --clean or not, before Neovim's
      local root = vim.fn.tempname()
      local nvim = neovim_at(root .. "/usr")
      if not nvim then
        return
      end
      local site = root .. "/usr/local/share/nvim/site"
      touch(site .. "/parser/python.so")
      touch(site .. "/parser/markdown.so")
      local probe = [[
        local markdown = helpers.neovim_parser("markdown")
        return {
          markdown = markdown or "none",
          python = helpers.neovim_parser("python") or "none",
          mismatches = helpers.shipped_mismatches("markdown", markdown or "none"),
        }
      ]]
      local env = {
        XDG_DATA_DIRS = root .. "/usr/local/share",
        XDG_DATA_HOME = root .. "/data",
        VIMRUNTIME = root .. "/usr/share/nvim/runtime",
      }
      local result = in_clean_neovim(probe, env, nvim)
      vim.fn.delete(root, "rf")
      assert.equals(root .. "/usr/lib/nvim/parser/markdown.so", result.markdown)
      assert.equals("none", result.python)
      -- The site directory's markdown parser is found first, so it would replace Neovim's
      assert.equals(1, #result.mismatches, vim.inspect(result.mismatches))
      local replaces = site .. "/parser/markdown.so would replace the markdown parser"
      assert.is_truthy(result.mismatches[1]:find(replaces, 1, true), result.mismatches[1])
    end)

    it("shipped_mismatches finds parsers and queries in the data directory", function()
      -- As `make install-parsers` leaves them for Neovim 0.12. --clean leaves the
      -- data directory off 'runtimepath', and the tests don't.
      local root = vim.fn.tempname()
      local site = root .. "/data/nvim/site"
      touch(site .. "/parser/markdown.so")
      touch(site .. "/queries/markdown_inline/highlights.scm")
      local probe = [[
        local out = {}
        for _, lang in ipairs({ "markdown", "markdown_inline", "c" }) do
          out[lang] = helpers.shipped_mismatches(lang, helpers.neovim_parser(lang))
        end
        return out
      ]]
      local env = { XDG_DATA_DIRS = root .. "/sys", XDG_DATA_HOME = root .. "/data" }
      local result = in_clean_neovim(probe, env)
      vim.fn.delete(root, "rf")
      local parser = site .. "/parser/markdown.so would replace the markdown parser"
      assert.equals(1, #result.markdown, vim.inspect(result))
      assert.is_truthy(result.markdown[1]:find(parser, 1, true), result.markdown[1])
      local queries = site .. "/queries/markdown_inline would replace the markdown_inline queries"
      assert.equals(1, #result.markdown_inline, vim.inspect(result))
      assert.is_truthy(result.markdown_inline[1]:find(queries, 1, true), result.markdown_inline[1])
      assert.equals(0, #result.c, vim.inspect(result))
    end)

    it(
      "neovim_parser finds Neovim's parsers when the data directory's path begins theirs",
      function()
        -- Neovim unpacked at ~/.local/share/nvim-linux-x86_64, data in ~/.local/share/nvim
        local root = vim.fn.tempname()
        local nvim = neovim_at(root .. "/share/nvim-unpacked")
        if not nvim then
          return
        end
        local probe = [[
        return {
          data = vim.fn.stdpath("data"),
          markdown = helpers.neovim_parser("markdown") or "none",
        }
      ]]
        local env = {
          XDG_DATA_DIRS = root .. "/sys",
          XDG_DATA_HOME = root .. "/share",
          VIMRUNTIME = root .. "/share/nvim-unpacked/share/nvim/runtime",
        }
        local result = in_clean_neovim(probe, env, nvim)
        vim.fn.delete(root, "rf")
        assert.equals(root .. "/share/nvim", result.data)
        assert.equals(root .. "/share/nvim-unpacked/lib/nvim/parser/markdown.so", result.markdown)
      end
    )
  end)

  it("require_parser marks the test pending locally when the parser is missing", function()
    -- Stub plenary's pending() so this test does not itself report as pending.
    local saved_pending = _G.pending
    local reason
    _G.pending = function(msg)
      reason = msg
    end
    local ok, result = pcall(with_ci, nil, function()
      return helpers.require_parser(MISSING)
    end)
    _G.pending = saved_pending

    assert.is_true(ok, tostring(result))
    assert.is_false(result)
    assert.equals(MISSING .. " parser not installed", reason)
  end)
end)
