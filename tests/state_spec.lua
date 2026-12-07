local Config = require("which-key.config")
local State = require("which-key.state")
local wk = require("which-key")

describe("state ModeChanged", function()
  before_each(function()
    if not Config.loaded then
      wk.setup({})
      if vim.v.vim_did_enter == 0 then
        vim.api.nvim_exec_autocmds("VimEnter", {})
      end
      vim.wait(200, function()
        return Config.loaded == true
      end)
    end
    assert.is_true(Config.loaded)
  end)

  it("lets subsequent ModeChanged autocmds run before blocking in getcharstr", function()
    local seen_at_getchar = nil
    local latest_match = "unset"
    local orig_getchar = State.getchar
    State.getchar = function()
      seen_at_getchar = latest_match
      return true, vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    end

    local au = vim.api.nvim_create_autocmd("ModeChanged", {
      callback = function(ev)
        latest_match = ev.match
      end,
    })

    local ok, err = pcall(function()
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "hello world" })
      vim.cmd("normal! v")
      -- Wait out cooldown from normal!'s trailing <Esc> in typeahead
      vim.wait(20)
      latest_match = "unset"
      vim.api.nvim_exec_autocmds("ModeChanged", { pattern = "n:v" })
      assert.are.equal("n:v", latest_match)
      vim.wait(200, function()
        return seen_at_getchar ~= nil
      end)
      assert.are.equal("n:v", seen_at_getchar)
    end)

    vim.api.nvim_del_autocmd(au)
    State.getchar = orig_getchar
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
    assert.is_true(ok, err)
  end)

  it("cancels scheduled start if mode changes before scheduled callback runs", function()
    local getchar_called = false
    local orig_getchar = State.getchar
    State.getchar = function()
      getchar_called = true
      return true, vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    end

    local ok, err = pcall(function()
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "hello world" })
      vim.cmd("normal! v")
      vim.wait(20)
      vim.api.nvim_exec_autocmds("ModeChanged", { pattern = "n:v" })
      -- Leave visual mode before vim.schedule runs
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
      vim.wait(100)
      assert.is_false(getchar_called)
    end)

    State.getchar = orig_getchar
    assert.is_true(ok, err)
  end)
end)
