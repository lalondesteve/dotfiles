-- Native flat statusline replicating dotfiles/nvim/lua/plugins/lualine.lua
-- Layout:
--   Left:  [branch] [mode] [diff]
--   Right: [diagnostics] [*filename] [filetype] [ENCODING fileformat line:col]

local M = {}

-- Running as root (e.g. `sudo nvim`): tint the statusline red and show a ROOT badge.
local is_root = (vim.uv or vim.loop).getuid() == 0
local ROOT_BG = "#3b1219"
local ROOT_BG_ALT = "#561a24"
local ROOT_BADGE = { fg = "#16161e", bg = "#db4b4b", bold = true }

local function apply_root_tint()
  if not is_root then
    return
  end
  local alt = { LiteStlBranch = true, LiteStlEnc = true, LiteStlRight = true }
  local names = vim.fn.getcompletion("LiteStl", "highlight")
  names[#names + 1] = "StatusLine"
  names[#names + 1] = "StatusLineNC"
  for _, name in ipairs(names) do
    local ok, cur = pcall(vim.api.nvim_get_hl, 0, { name = name, link = false })
    if ok and cur then
      cur.bg = alt[name] and ROOT_BG_ALT or ROOT_BG
      vim.api.nvim_set_hl(0, name, cur)
    end
  end
  vim.api.nvim_set_hl(0, "LiteStlRoot", ROOT_BADGE)
end

local disabled_ft = {
  minifiles = true,
  netrw = true,
  qf = true,
}

local mode_map = {
  n = { "NORMAL", "LiteStlModeN" },
  no = { "O-PEND", "LiteStlModeN" },
  nov = { "O-PEND", "LiteStlModeN" },
  noV = { "O-PEND", "LiteStlModeN" },
  i = { "INSERT", "LiteStlModeI" },
  ic = { "INSERT", "LiteStlModeI" },
  ix = { "INSERT", "LiteStlModeI" },
  v = { "VISUAL", "LiteStlModeV" },
  V = { "V-LINE", "LiteStlModeV" },
  ["\22"] = { "V-BLOCK", "LiteStlModeV" },
  s = { "SELECT", "LiteStlModeV" },
  S = { "S-LINE", "LiteStlModeV" },
  ["\19"] = { "S-BLOCK", "LiteStlModeV" },
  R = { "REPLACE", "LiteStlModeR" },
  Rc = { "REPLACE", "LiteStlModeR" },
  Rv = { "V-REPL", "LiteStlModeR" },
  c = { "COMMAND", "LiteStlModeC" },
  cv = { "EX", "LiteStlModeC" },
  t = { "TERM", "LiteStlModeT" },
  nt = { "N-TERM", "LiteStlModeT" },
}

-- Async git branch cache keyed by directory
local branch_cache = {}
local branch_pending = {}

local function refresh_branch(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local name = vim.api.nvim_buf_get_name(buf)
  local dir = (name ~= "" and vim.fs.dirname(name)) or (vim.uv or vim.loop).cwd()
  if not dir or dir == "" or vim.fn.isdirectory(dir) == 0 then
    return
  end
  if branch_pending[dir] then
    return
  end
  branch_pending[dir] = true

  local function finish(code, stdout)
    branch_pending[dir] = nil
    local b = (code == 0 and stdout) and vim.trim(stdout) or ""
    branch_cache[dir] = b
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(buf) then
        vim.b[buf].lite_git_branch = b
        vim.cmd.redrawstatus()
      end
    end)
  end

  local cmd = { "git", "-C", dir, "branch", "--show-current" }
  if vim.system then
    vim.system(cmd, { text = true }, function(res)
      finish(res.code, res.stdout)
    end)
  else
    -- Async fallback for Neovim 0.9 (Ubuntu 24.04 apt)
    local chunks = {}
    local job = vim.fn.jobstart(cmd, {
      stdout_buffered = true,
      on_stdout = function(_, data)
        if data then
          chunks[#chunks + 1] = table.concat(data, "\n")
        end
      end,
      on_exit = function(_, code)
        finish(code, table.concat(chunks, ""))
      end,
    })
    if job <= 0 then
      branch_pending[dir] = nil
    end
  end
end

local function escape_stl(s)
  return (s:gsub("%%", "%%%%"))
end

local function get_branch()
  local b = vim.b.lite_git_branch
  if not b or b == "" then
    local name = vim.api.nvim_buf_get_name(0)
    local dir = (name ~= "" and vim.fs.dirname(name)) or (vim.uv or vim.loop).cwd()
    b = dir and branch_cache[dir] or ""
  end
  if b == "" then
    return ""
  end
  return "%#LiteStlBranch# " .. escape_stl(b) .. " %#LiteStlNormal#"
end

local function get_mode()
  local m = vim.api.nvim_get_mode().mode
  local info = mode_map[m] or { m:upper(), "LiteStlModeN" }
  return "%#" .. info[2] .. "# " .. info[1] .. " %#LiteStlNormal#"
end

local function get_diff()
  local summary = vim.b.minidiff_summary
  if not summary then
    return ""
  end
  local parts = {}
  if (summary.add or 0) > 0 then
    parts[#parts + 1] = "%#LiteStlDiffAdd#+" .. summary.add
  end
  if (summary.change or 0) > 0 then
    parts[#parts + 1] = "%#LiteStlDiffChange#~" .. summary.change
  end
  if (summary.delete or 0) > 0 then
    parts[#parts + 1] = "%#LiteStlDiffDelete#-" .. summary.delete
  end
  if #parts == 0 then
    return ""
  end
  return table.concat(parts, " ") .. " %#LiteStlNormal#"
end

local function get_diagnostics()
  local counts = vim.diagnostic.count and vim.diagnostic.count(0) or nil
  local err, warn, info, hint = 0, 0, 0, 0
  if counts then
    err = counts[vim.diagnostic.severity.ERROR] or 0
    warn = counts[vim.diagnostic.severity.WARN] or 0
    info = counts[vim.diagnostic.severity.INFO] or 0
    hint = counts[vim.diagnostic.severity.HINT] or 0
  else
    for _, d in ipairs(vim.diagnostic.get(0)) do
      if d.severity == vim.diagnostic.severity.ERROR then
        err = err + 1
      elseif d.severity == vim.diagnostic.severity.WARN then
        warn = warn + 1
      elseif d.severity == vim.diagnostic.severity.INFO then
        info = info + 1
      elseif d.severity == vim.diagnostic.severity.HINT then
        hint = hint + 1
      end
    end
  end

  local parts = {}
  if err > 0 then
    parts[#parts + 1] = "%#LiteStlDiagErr#E:" .. err
  end
  if warn > 0 then
    parts[#parts + 1] = "%#LiteStlDiagWarn#W:" .. warn
  end
  if info > 0 then
    parts[#parts + 1] = "%#LiteStlDiagInfo#I:" .. info
  end
  if hint > 0 then
    parts[#parts + 1] = "%#LiteStlDiagHint#H:" .. hint
  end
  if #parts == 0 then
    return ""
  end
  return table.concat(parts, " ") .. " %#LiteStlNormal#"
end

local function get_filename()
  local name = vim.fn.expand("%:t")
  if name == "" then
    name = "[No Name]"
  end
  local mod = vim.bo.modified
  local star = mod and "%#LiteStlModStar#*" or ""
  local hl = mod and "%#LiteStlFileMod#" or "%#LiteStlFile#"
  return star .. hl .. escape_stl(name) .. " %#LiteStlNormal#"
end

local function get_filetype()
  local ft = vim.bo.filetype
  if ft == "" then
    return ""
  end
  return "%#LiteStlMeta#" .. ft .. " %#LiteStlNormal#"
end

local function get_right_meta()
  local enc = (vim.bo.fileencoding ~= "" and vim.bo.fileencoding or vim.o.encoding):upper()
  local ff = vim.bo.fileformat
  return table.concat({
    "%#LiteStlEnc# ",
    enc,
    " %#LiteStlRight#",
    ff,
    " %l:%c ",
    "%#LiteStlNormal#",
  })
end

function M.render()
  if disabled_ft[vim.bo.filetype] then
    return "%#LiteStlNormal#"
  end

  return table.concat({
    is_root and "%#LiteStlRoot# ROOT %#LiteStlNormal# " or "",
    get_branch(),
    get_mode(),
    get_diff(),
    "%=",
    get_diagnostics(),
    get_filename(),
    get_filetype(),
    get_right_meta(),
  })
end

function M.setup()
  _G.LiteStatusline = M.render
  vim.o.statusline = "%!v:lua.LiteStatusline()"

  local group = vim.api.nvim_create_augroup("LiteStatusline", { clear = true })
  if is_root then
    apply_root_tint()
    vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = apply_root_tint })
  end
  vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "FocusGained", "DirChanged" }, {
    group = group,
    callback = function(args)
      refresh_branch(args.buf)
    end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "MiniDiffUpdated",
    callback = function()
      vim.cmd.redrawstatus()
    end,
  })
end

return M
