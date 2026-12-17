-- Single-repo plugin layer powered exclusively by mini.nvim.
-- Uses Neovim 0.12's built-in vim.pack, with a native pack fallback for <0.12
-- (auto-pinning v0.17.0 on Neovim 0.9, e.g. Ubuntu 24.04 apt).

local M = {}

local MINI_REPO = "https://github.com/nvim-mini/mini.nvim"
local MINI_NVIM09_TAG = "v0.17.0"

local function bootstrap_mini()
  if vim.pack and vim.pack.add then
    local ok, err = pcall(vim.pack.add, { MINI_REPO }, { confirm = false })
    if not ok then
      vim.notify("nvim-lite: vim.pack failed to load mini.nvim: " .. tostring(err), vim.log.levels.WARN)
      return false
    end
    vim.api.nvim_create_user_command("LiteUpdate", function()
      vim.pack.update()
    end, { desc = "Update mini.nvim via vim.pack" })
    vim.keymap.set("n", "<leader>lu", "<cmd>LiteUpdate<cr>", { desc = "Update Plugins" })
    return true
  end

  -- Fallback for Neovim < 0.12 (Ubuntu 24.04 apt = 0.9.5, Ubuntu 26.04 apt = 0.11.6)
  local is_nvim09 = vim.fn.has("nvim-0.10") == 0
  local pack_dir = vim.fn.stdpath("data") .. "/site/pack/lite/start"
  local mini_path = pack_dir .. "/mini.nvim"
  if not (vim.uv or vim.loop).fs_stat(mini_path) then
    vim.fn.mkdir(pack_dir, "p")
    local cmd = { "git", "clone", "--filter=blob:none", "--depth=1" }
    if is_nvim09 then
      vim.list_extend(cmd, { "--branch", MINI_NVIM09_TAG })
    end
    vim.list_extend(cmd, { MINI_REPO, mini_path })
    local out = vim.fn.system(cmd)
    if vim.v.shell_error ~= 0 then
      vim.notify("nvim-lite: failed to clone mini.nvim:\n" .. out, vim.log.levels.WARN)
      return false
    end
  end
  vim.cmd.packadd("mini.nvim")

  vim.api.nvim_create_user_command("LiteUpdate", function()
    if is_nvim09 then
      vim.notify(
        "mini.nvim is pinned to " .. MINI_NVIM09_TAG .. " on Neovim 0.9 (upgrade Neovim to 0.10+ for newer releases)",
        vim.log.levels.INFO
      )
      return
    end
    -- Handle upgrading a clone that was previously pinned to a detached tag on Neovim 0.9
    vim.fn.system({ "git", "-C", mini_path, "symbolic-ref", "-q", "HEAD" })
    local out
    if vim.v.shell_error ~= 0 then
      out = vim.fn.system({ "git", "-C", mini_path, "fetch", "--depth=1", "origin", "main" })
      if vim.v.shell_error == 0 then
        out = vim.fn.system({ "git", "-C", mini_path, "checkout", "-B", "main", "FETCH_HEAD" })
      end
    else
      out = vim.fn.system({ "git", "-C", mini_path, "pull", "--ff-only", "origin", "main" })
    end
    vim.notify(vim.trim(out), vim.log.levels.INFO)
  end, { desc = "Update mini.nvim via git" })
  vim.keymap.set("n", "<leader>lu", "<cmd>LiteUpdate<cr>", { desc = "Update Plugins" })
  return true
end

function M.setup()
  if not bootstrap_mini() then
    return
  end

  local map = vim.keymap.set

  -- 1. Notifications (quiet fidget-like replacement)
  local ok_notify, notify = pcall(require, "mini.notify")
  if ok_notify then
    notify.setup({
      lsp_progress = { enable = true },
      window = {
        config = function()
          local has_statusline = vim.o.laststatus > 0
          local pad = vim.o.cmdheight + (has_statusline and 1 or 0)
          return { anchor = "SE", col = vim.o.columns, row = vim.o.lines - pad, border = "rounded" }
        end,
      },
    })
    vim.notify = notify.make_notify()
    map("n", "<leader>n", function()
      notify.show_history()
    end, { desc = "Notification History" })
    map("n", "<leader>nd", function()
      notify.clear()
    end, { desc = "Dismiss Notifications" })
  end

  -- 2. File explorer (mirrors dotfiles/nvim/lua/plugins/mini.lua)
  local ok_files, files = pcall(require, "mini.files")
  if ok_files then
    files.setup({
      windows = {
        preview = true,
        width_preview = 60,
        width_focus = 60,
      },
      options = {
        use_as_default_explorer = true,
      },
      mappings = {
        go_in_plus = "<cr>",
      },
    })
    map("n", "<leader>e", function()
      files.open((vim.uv or vim.loop).cwd(), true)
    end, { desc = "Explorer (cwd)" })
    map("n", "<leader>E", function()
      local buf_name = vim.api.nvim_buf_get_name(0)
      local path = buf_name ~= "" and buf_name or (vim.uv or vim.loop).cwd()
      files.open(path, true)
    end, { desc = "Explorer (current file)" })
  end

  -- 3. Fuzzy picker (pure Lua, uses rg/git/fd/find automatically)
  local ok_pick, pick = pcall(require, "mini.pick")
  if ok_pick then
    pick.setup({
      options = {
        use_cache = true,
      },
      window = {
        config = function()
          local height = math.floor(0.65 * vim.o.lines)
          local width = math.floor(0.75 * vim.o.columns)
          return {
            anchor = "NW",
            height = height,
            width = width,
            row = math.floor(0.5 * (vim.o.lines - height)),
            col = math.floor(0.5 * (vim.o.columns - width)),
            border = "rounded",
          }
        end,
      },
    })
    vim.ui.select = pick.ui_select

    map("n", "<leader><space>", function()
      pick.builtin.files()
    end, { desc = "Find Files" })
    map("n", "<leader>ff", function()
      pick.builtin.files()
    end, { desc = "Find Files" })
    map("n", "<leader>fg", function()
      pick.builtin.grep_live()
    end, { desc = "Live Grep" })
    map("n", "<leader>/", function()
      pick.builtin.grep_live()
    end, { desc = "Live Grep" })
    map("n", "<leader>fb", function()
      pick.builtin.buffers()
    end, { desc = "Find Buffers" })
    map("n", "<leader>fh", function()
      pick.builtin.help()
    end, { desc = "Help Tags" })
    map("n", "<leader>fR", function()
      pick.builtin.resume()
    end, { desc = "Resume Picker" })

    local ok_extra, extra = pcall(require, "mini.extra")
    if ok_extra then
      extra.setup()
      map("n", "<leader>fr", function()
        extra.pickers.oldfiles()
      end, { desc = "Recent Files" })
      map("n", "<leader>fd", function()
        extra.pickers.diagnostic()
      end, { desc = "Diagnostics" })
      map("n", "<leader>fs", function()
        extra.pickers.buf_lines({ scope = "current" })
      end, { desc = "Buffer Lines" })
      map("n", "<leader>fk", function()
        extra.pickers.keymaps()
      end, { desc = "Keymaps" })
    end
  end

  -- 4. Lightweight Git signs + diff overlay (feeds native statusline)
  local ok_diff, diff = pcall(require, "mini.diff")
  if ok_diff then
    diff.setup({
      view = {
        style = "sign",
        signs = { add = "▎", change = "▎", delete = "▁" },
      },
    })
    map("n", "<leader>go", function()
      diff.toggle_overlay(0)
    end, { desc = "Toggle Git Diff Overlay" })
  end

  -- 5. Editing muscle memory (LazyVim-compatible gs* surround, ai, pairs)
  local ok_surround, surround = pcall(require, "mini.surround")
  if ok_surround then
    surround.setup({
      mappings = {
        add = "gsa",
        delete = "gsd",
        find = "gsf",
        find_left = "gsF",
        highlight = "gsh",
        replace = "gsr",
        update_n_lines = "gsn",
      },
    })
  end

  local ok_ai, ai = pcall(require, "mini.ai")
  if ok_ai then
    ai.setup({ n_lines = 200 })
  end

  local ok_pairs, pairs_mod = pcall(require, "mini.pairs")
  if ok_pairs then
    pairs_mod.setup()
  end

  -- 6. Built-in commenting fallback for Neovim < 0.10 (0.10+ has native gc)
  if vim.fn.has("nvim-0.10") == 0 then
    local ok_comment, comment = pcall(require, "mini.comment")
    if ok_comment then
      comment.setup()
    end
  end

  -- 7. Subtle indent scope (no animation for crisp SSH rendering)
  local ok_indent, indentscope = pcall(require, "mini.indentscope")
  if ok_indent then
    indentscope.setup({
      symbol = "│",
      draw = {
        delay = 50,
        animation = indentscope.gen_animation.none(),
      },
      options = { try_as_border = true },
    })
    vim.api.nvim_create_autocmd("FileType", {
      pattern = { "help", "minifiles", "minipick", "netrw", "qf", "terminal" },
      callback = function()
        vim.b.miniindentscope_disable = true
      end,
    })
  end

  -- 8. Hex color & TODO/FIXME highlights
  local ok_hi, hipatterns = pcall(require, "mini.hipatterns")
  if ok_hi then
    hipatterns.setup({
      highlighters = {
        fixme = { pattern = "%f[%w]()FIXME()%f[%W]", group = "DiagnosticError" },
        hack = { pattern = "%f[%w]()HACK()%f[%W]", group = "DiagnosticWarn" },
        todo = { pattern = "%f[%w]()TODO()%f[%W]", group = "DiagnosticInfo" },
        note = { pattern = "%f[%w]()NOTE()%f[%W]", group = "DiagnosticHint" },
        hex_color = hipatterns.gen_highlighter.hex_color(),
      },
    })
  end

  -- 9. Lightweight key hints (which-key alternative)
  local ok_clue, clue = pcall(require, "mini.clue")
  if ok_clue then
    clue.setup({
      triggers = {
        { mode = "n", keys = "<leader>" },
        { mode = "x", keys = "<leader>" },
        { mode = "n", keys = "g" },
        { mode = "x", keys = "g" },
        { mode = "n", keys = "[" },
        { mode = "n", keys = "]" },
        { mode = "n", keys = "<C-w>" },
      },
      clues = {
        clue.gen_clues.builtin_completion(),
        clue.gen_clues.g(),
        clue.gen_clues.windows(),
        { mode = "n", keys = "<leader>b", desc = "+buffers" },
        { mode = "n", keys = "<leader>c", desc = "+code" },
        { mode = "n", keys = "<leader>f", desc = "+find" },
        { mode = "n", keys = "<leader>g", desc = "+git" },
        { mode = "n", keys = "<leader>l", desc = "+lite" },
        { mode = "n", keys = "<leader>n", desc = "+notifications" },
        { mode = "n", keys = "<leader>u", desc = "+toggles" },
        { mode = "n", keys = "<leader>w", desc = "+windows" },
      },
      window = {
        delay = 400,
        config = { width = "auto", border = "rounded" },
      },
    })
  end
end

return M
