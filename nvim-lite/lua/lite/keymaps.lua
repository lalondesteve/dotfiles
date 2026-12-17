-- Keymaps preserving dotfiles/nvim/lua/config/keymaps.lua + CSA langmap,
-- with SSH-safe scrolling (<C-d> over SSH so <CR> is never hijacked).

local map = vim.keymap.set
local is_ssh = vim.env.SSH_TTY ~= nil or vim.env.SSH_CONNECTION ~= nil

-- Canadian French / CSA keyboard langmap (from dotfiles/nvim/lua/config/csm.lua)
vim.o.langmap = '^[,ç],¨{,Ç},è`,È",à\\,À|,\'<,">'

-- Clear search highlight
map("n", "<Esc>", "<cmd>nohlsearch<cr><Esc>", { silent = true, desc = "Clear search highlight" })

-- Wrapped-line friendly vertical movement
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })

-- Page up/down centered (<C-d> everywhere; <C-m> only locally so SSH <CR> stays intact)
map("n", "<C-d>", "<C-d>zz", { desc = "Page Down" })
map("n", "<C-u>", "<C-u>zz", { desc = "Page Up" })
if not is_ssh then
  map("n", "<C-m>", "<C-d>zz", { desc = "Page Down (local)" })
end

-- Keep search results centered
map("n", "n", "nzzzv", { desc = "Next Search Match" })
map("n", "N", "Nzzzv", { desc = "Prev Search Match" })

-- Indent with Tab / Shift-Tab
map("n", "<Tab>", ">>", { desc = "Indent Line" })
map("n", "<S-Tab>", "<<", { desc = "Dedent Line" })
map("v", "<Tab>", ">gv", { desc = "Indent Selection" })
map("v", "<S-Tab>", "<gv", { desc = "Dedent Selection" })

-- Move lines / visual selection up & down
map("n", "<C-j>", "<cmd>m .+1<cr>==", { silent = true, desc = "Move Line Down" })
map("n", "<C-k>", "<cmd>m .-2<cr>==", { silent = true, desc = "Move Line Up" })
map("v", "<C-j>", ":m '>+1<cr>gv=gv", { silent = true, desc = "Move Selection Down" })
map("v", "<C-k>", ":m '<-2<cr>gv=gv", { silent = true, desc = "Move Selection Up" })

-- Buffers
map({ "n", "v" }, "<leader>bn", "<cmd>bnext<cr>", { desc = "Next Buffer" })
map({ "n", "v" }, "<leader>bp", "<cmd>bprev<cr>", { desc = "Prev Buffer" })
map({ "n", "v" }, "<leader>bls", "<cmd>buffers<cr>", { desc = "List Buffers" })
map("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Delete Buffer" })
map("n", "<leader>bb", "<cmd>e #<cr>", { desc = "Alternate Buffer" })

-- Windows (since <C-j>/<C-k> move lines)
map("n", "<leader>wh", "<C-w>h", { desc = "Window Left" })
map("n", "<leader>wj", "<C-w>j", { desc = "Window Down" })
map("n", "<leader>wk", "<C-w>k", { desc = "Window Up" })
map("n", "<leader>wl", "<C-w>l", { desc = "Window Right" })
map("n", "<leader>ws", "<C-w>s", { desc = "Split Horizontal" })
map("n", "<leader>wv", "<C-w>v", { desc = "Split Vertical" })
map("n", "<leader>wq", "<C-w>q", { desc = "Close Window" })
map("n", "<leader>w=", "<C-w>=", { desc = "Equalize Windows" })

-- Terminal
map({ "n", "v" }, "<leader>t", "<cmd>term<cr>i", { desc = "Open Terminal" })
map({ "n", "v" }, "<leader>te", "<cmd>term<cr>i", { desc = "Open Terminal" })
map("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit Terminal Mode" })

-- Lua eval (teej_dev style from main config)
map("n", "<leader><leader>r", "<cmd>source %<cr>", { desc = "Source Current Lua File" })
map("n", "<leader>r", ":.lua<cr>", { desc = "Run Current Lua Line" })
map("v", "<leader>r", ":lua<cr>", { desc = "Run Selected Lua" })

-- Save & Quit
map({ "n", "i", "v" }, "<C-s>", "<cmd>w<cr><Esc>", { desc = "Save File" })
map("n", "<leader>qq", "<cmd>qa<cr>", { desc = "Quit All" })

-- Diagnostics
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line Diagnostics" })
map("n", "<leader>q", vim.diagnostic.setloclist, { desc = "Diagnostics Loclist" })

-- Quick toggles
map("n", "<leader>uw", "<cmd>setlocal wrap!<cr>", { desc = "Toggle Wrap" })
map("n", "<leader>un", "<cmd>setlocal relativenumber!<cr>", { desc = "Toggle Relative Numbers" })
map("n", "<leader>us", "<cmd>setlocal spell!<cr>", { desc = "Toggle Spell" })

-- Fallback explorer (overridden by mini.files once loaded)
map("n", "<leader>e", vim.cmd.Ex, { desc = "Explorer (netrw fallback)" })
