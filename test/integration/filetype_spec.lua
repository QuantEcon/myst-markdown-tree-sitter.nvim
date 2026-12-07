-- Test for filetype detection integration
-- Run with: nvim --headless -c "PlenaryBustedDirectory test/integration/ {minimal_init = 'test/minimal_init.lua'}"

describe("filetype detection", function()
  local fixtures_dir = vim.g.myst_test_dir .. "/fixtures"

  before_each(function()
    -- Clear any existing buffers
    vim.cmd("bufdo bwipeout!")
  end)

  after_each(function()
    -- Clean up
    vim.cmd("bufdo bwipeout!")
  end)

  describe("basic MyST file", function()
    it("should detect basic_myst.md as myst filetype", function()
      local filepath = fixtures_dir .. "/basic_myst.md"
      vim.cmd("edit " .. filepath)

      -- Wait for filetype detection to complete
      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)

      assert.equals("myst", vim.bo.filetype)
    end)
  end)

  describe("edge cases file", function()
    it("should detect edge_cases.md as myst filetype", function()
      local filepath = fixtures_dir .. "/edge_cases.md"
      vim.cmd("edit " .. filepath)

      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)

      assert.equals("myst", vim.bo.filetype)
    end)
  end)

  describe("regular markdown file", function()
    it("should detect regular_markdown.md as markdown filetype", function()
      local filepath = fixtures_dir .. "/regular_markdown.md"
      vim.cmd("edit " .. filepath)

      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)

      -- Should stay as markdown since there are no MyST directives
      assert.equals("markdown", vim.bo.filetype)
    end)
  end)

  describe("vim.filetype.match", function()
    local myst_lines = { "```{code-cell} python", "x = 1", "```" }

    it("returns markdown for a .md filename alone", function()
      assert.equals("markdown", vim.filetype.match({ filename = "x.md" }))
    end)

    it("returns markdown for a .md filename with contents", function()
      -- Neovim passes the detection function no buffer and no contents
      assert.equals("markdown", vim.filetype.match({ filename = "x.md", contents = myst_lines }))
    end)

    it("still detects MyST from a buffer", function()
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_name(buf, vim.fn.tempname() .. ".md")
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, myst_lines)
      assert.equals("myst", vim.filetype.match({ buf = buf }))
      vim.api.nvim_buf_delete(buf, { force = true })
    end)
  end)

  describe("tree-sitter integration", function()
    it("should load markdown parser for myst files", function()
      local filepath = fixtures_dir .. "/basic_myst.md"
      vim.cmd("edit " .. filepath)
      vim.wait(100, function()
        return vim.bo.filetype ~= ""
      end)

      -- Verify Tree-sitter resolves the correct parser for the myst buffer
      local buf = vim.api.nvim_get_current_buf()
      local ok, parser = pcall(vim.treesitter.get_parser, buf)
      assert.is_true(ok, "Should be able to get parser for myst buffer")
      assert.is_not_nil(parser)
      assert.equals("markdown", parser:lang())
    end)
  end)

  describe("buffer content", function()
    it("should load file content correctly", function()
      local filepath = fixtures_dir .. "/basic_myst.md"
      vim.cmd("edit " .. filepath)

      local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
      assert.is_true(#lines > 0)

      -- Check that we have the expected content
      local has_code_cell = false
      for _, line in ipairs(lines) do
        if line:match("```{code%-cell}") then
          has_code_cell = true
          break
        end
      end
      assert.is_true(has_code_cell)
    end)
  end)
end)
