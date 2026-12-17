-- Core options, SSH/OSC 52 clipboard, bigfile guard, and lightweight autocmds.

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Netrw fallback (kept tidy if mini.files isn't loaded)
vim.g.netrw_browse_split = 0
vim.g.netrw_banner = 0
vim.g.netrw_winsize = 25

local o = vim.opt

-- Appearance
o.termguicolors = true
o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.cursorline = true
o.laststatus = 3
o.showmode = false
o.pumheight = 10
o.list = true
o.listchars = { tab = "» ", trail = "·", nbsp = "␣" }
o.fillchars = { eob = " " }

if vim.fn.exists("+winborder") == 1 then
  o.winborder = "rounded"
end

-- Editing
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.smartindent = true
o.shiftround = true
o.wrap = false
o.linebreak = true
o.scrolloff = 6
o.sidescrolloff = 8
o.confirm = true
o.mouse = "a"

-- Search
o.ignorecase = true
o.smartcase = true
o.hlsearch = true
o.incsearch = true
o.inccommand = "nosplit"

-- Splits
o.splitbelow = true
o.splitright = true

-- Persistence & responsiveness
o.undofile = true
o.undolevels = 10000
o.swapfile = false
o.backup = false
o.updatetime = 250
o.timeoutlen = 350
o.completeopt = { "menu", "menuone", "noselect" }

if vim.fn.executable("rg") == 1 then
  o.grepprg = "rg --vimgrep --smart-case"
  o.grepformat = "%f:%l:%c:%m"
end

-- Clipboard: native unnamedplus locally, OSC 52 copy over SSH (no blocking paste query)
o.clipboard = "unnamedplus"

local function b64_encode(data)
  if vim.base64 and vim.base64.encode then
    return vim.base64.encode(data)
  end
  local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  local out = {}
  local len = #data
  for i = 1, len, 3 do
    local a = data:byte(i)
    local b = data:byte(i + 1) or 0
    local c = data:byte(i + 2) or 0
    local n = a * 65536 + b * 256 + c
    local c1 = math.floor(n / 262144) % 64 + 1
    local c2 = math.floor(n / 4096) % 64 + 1
    local c3 = math.floor(n / 64) % 64 + 1
    local c4 = n % 64 + 1
    out[#out + 1] = alphabet:sub(c1, c1)
    out[#out + 1] = alphabet:sub(c2, c2)
    out[#out + 1] = (i + 1 <= len) and alphabet:sub(c3, c3) or "="
    out[#out + 1] = (i + 2 <= len) and alphabet:sub(c4, c4) or "="
  end
  return table.concat(out)
end

local is_ssh = vim.env.SSH_TTY ~= nil or vim.env.SSH_CONNECTION ~= nil
if is_ssh then
  local cache = {
    ["+"] = { { "" }, "v" },
    ["*"] = { { "" }, "v" },
  }

  local ok, osc52 = pcall(require, "vim.ui.clipboard.osc52")
  local function make_copy(reg)
    local raw_copy
    if ok then
      raw_copy = osc52.copy(reg)
    else
      -- Pure-Lua OSC 52 fallback for Neovim 0.9 (Ubuntu 24.04 apt)
      local target = reg == "*" and "p" or "c"
      raw_copy = function(lines)
        local payload = b64_encode(table.concat(lines, "\n"))
        if vim.api.nvim_ui_send then
          vim.api.nvim_ui_send(string.format("\27]52;%s;%s\7", target, payload))
        else
          pcall(vim.fn.chansend, vim.v.stderr, string.format("\27]52;%s;%s\7", target, payload))
        end
      end
    end

    return function(lines, regtype)
      cache[reg] = { vim.deepcopy(lines), regtype }
      raw_copy(lines, regtype)
    end
  end

  local function make_paste(reg)
    return function()
      return { vim.deepcopy(cache[reg][1]), cache[reg][2] }
    end
  end

  vim.g.clipboard = {
    name = "OSC 52",
    copy = {
      ["+"] = make_copy("+"),
      ["*"] = make_copy("*"),
    },
    paste = {
      ["+"] = make_paste("+"),
      ["*"] = make_paste("*"),
    },
  }
end

-- Autocmds
local group = vim.api.nvim_create_augroup("LiteCore", { clear = true })

-- Highlight yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
  group = group,
  callback = function()
    local hl_yank = vim.hl and vim.hl.on_yank or vim.highlight.on_yank
    hl_yank({ timeout = 150 })
  end,
})

-- Restore cursor to last position when reopening a file
vim.api.nvim_create_autocmd("BufReadPost", {
  group = group,
  callback = function(args)
    local exclude = { gitcommit = true, gitrebase = true }
    if exclude[vim.bo[args.buf].filetype] then
      return
    end
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    local lines = vim.api.nvim_buf_line_count(args.buf)
    if mark[1] > 0 and mark[1] <= lines then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Auto-equalize splits on terminal resize
vim.api.nvim_create_autocmd("VimResized", {
  group = group,
  callback = function()
    local cur = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. cur)
  end,
})

-- Close utility buffers quickly with `q`
vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = { "help", "qf", "man", "checkhealth", "lspinfo", "notify" },
  callback = function(args)
    vim.bo[args.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = args.buf, silent = true, desc = "Close window" })
  end,
})

-- Clean terminal buffers
vim.api.nvim_create_autocmd("TermOpen", {
  group = group,
  callback = function()
    vim.opt_local.number = false
    vim.opt_local.relativenumber = false
    vim.opt_local.signcolumn = "no"
  end,
})

-- Bigfile guard (> 1.5 MB): stay snappy on large logs on a Pi
local BIGFILE_BYTES = 1.5 * 1024 * 1024
vim.api.nvim_create_autocmd("BufReadPre", {
  group = group,
  callback = function(args)
    local stat = (vim.uv or vim.loop).fs_stat(args.match)
    if not stat or stat.size <= BIGFILE_BYTES then
      return
    end
    vim.b[args.buf].lite_bigfile = true
    vim.b[args.buf].miniindentscope_disable = true
    vim.b[args.buf].minidiff_disable = true
    vim.bo[args.buf].swapfile = false
    vim.bo[args.buf].undofile = false
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(args.buf) then
        vim.bo[args.buf].syntax = ""
      end
    end)
  end,
})
