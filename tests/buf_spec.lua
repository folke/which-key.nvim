local Buf = require("which-key.buf")

before_each(function()
  require("helpers").reset()
end)

describe("triggers", function()
  it("does not create hooks for default mappings", function()
    vim.keymap.set("n", "aa", "<nop>")
    Buf.get({ mode = "n" })
    local m = vim.fn.maparg("a", "n", false, true)
    assert.same(vim.empty_dict(), m)
  end)

  it("restores LSP-cleared triggers after an unfocused floating window changes buffers", function()
    local target = vim.api.nvim_get_current_buf()
    vim.keymap.set("n", "]x", "<cmd>echo 'test'<cr>", { buffer = target, desc = "test mapping" })
    Buf.clear({ buf = target })
    Buf.get({ buf = target, mode = "n" })

    local function has_trigger()
      local mapping = vim.fn.maparg("]", "n", false, true)
      return mapping.desc and mapping.desc:find("which-key-trigger", 1, true) ~= nil
    end

    assert.is_true(vim.wait(1000, has_trigger, 10))

    local first = vim.api.nvim_create_buf(false, true)
    local float = vim.api.nvim_open_win(first, false, {
      relative = "editor",
      row = 1,
      col = 1,
      width = 10,
      height = 3,
    })
    local second = vim.api.nvim_create_buf(false, true)
    local entered
    local autocmd = vim.api.nvim_create_autocmd("BufEnter", {
      callback = function(ev)
        entered = ev.buf
      end,
    })
    vim.api.nvim_win_set_buf(float, second)
    -- Older Neovim versions may not emit BufEnter for an unfocused float.
    -- Simulate the same event so the race stays covered on those versions.
    if entered ~= second then
      vim.api.nvim_exec_autocmds("BufEnter", { buffer = second })
    end
    vim.api.nvim_del_autocmd(autocmd)
    assert.same(second, entered)
    assert.same(target, vim.api.nvim_get_current_buf())

    vim.api.nvim_exec_autocmds("LspAttach", { buffer = target, data = { client_id = -1 } })
    assert.is_falsy(has_trigger())
    assert.is_true(vim.wait(1000, has_trigger, 10))

    vim.api.nvim_win_close(float, true)
  end)
end)
