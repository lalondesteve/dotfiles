-- nvim-lite: Fast, zero-bloat TokyoDusk Neovim for Raspberry Pi & lite machines.
-- Uses Neovim built-ins + a single pure-Lua repo (mini.nvim).

require("lite.options")

vim.cmd.colorscheme("tokyodusk")

require("lite.keymaps")
require("lite.statusline").setup()
require("lite.mini").setup()
require("lite.lsp").setup()
