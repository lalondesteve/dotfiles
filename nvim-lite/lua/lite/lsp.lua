-- Passive native LSP (Neovim 0.11+): zero Mason, zero nvim-lspconfig.
-- Only activates servers whose binaries already exist on $PATH.

local M = {}

local servers = {
  bashls = {
    cmd = { "bash-language-server", "start" },
    filetypes = { "sh", "bash", "zsh" },
    root_markers = { ".git" },
  },
  basedpyright = {
    cmd = { "basedpyright-langserver", "--stdio" },
    filetypes = { "python" },
    root_markers = { "pyproject.toml", "setup.py", "requirements.txt", ".git" },
  },
  pyright = {
    cmd = { "pyright-langserver", "--stdio" },
    filetypes = { "python" },
    root_markers = { "pyproject.toml", "setup.py", "requirements.txt", ".git" },
  },
  ruff = {
    cmd = { "ruff", "server" },
    filetypes = { "python" },
    root_markers = { "pyproject.toml", "ruff.toml", ".ruff.toml", ".git" },
  },
  gopls = {
    cmd = { "gopls" },
    filetypes = { "go", "gomod", "gowork", "gotmpl" },
    root_markers = { "go.work", "go.mod", ".git" },
  },
  lua_ls = {
    cmd = { "lua-language-server" },
    filetypes = { "lua" },
    root_markers = { ".luarc.json", ".luarc.jsonc", "stylua.toml", ".git" },
    settings = {
      Lua = {
        runtime = { version = "LuaJIT" },
        diagnostics = { globals = { "vim" } },
        telemetry = { enable = false },
      },
    },
  },
  clangd = {
    cmd = { "clangd" },
    filetypes = { "c", "cpp", "objc", "objcpp" },
    root_markers = { "compile_commands.json", ".clangd", ".git" },
  },
  rust_analyzer = {
    cmd = { "rust-analyzer" },
    filetypes = { "rust" },
    root_markers = { "Cargo.toml", ".git" },
  },
  yamlls = {
    cmd = { "yaml-language-server", "--stdio" },
    filetypes = { "yaml", "yaml.docker-compose" },
    root_markers = { ".git" },
  },
}

function M.setup()
  local diag_cfg = {
    severity_sort = true,
    float = { border = "rounded", source = "if_many" },
    virtual_text = { prefix = "●", spacing = 2 },
  }
  if vim.fn.has("nvim-0.10") == 1 then
    diag_cfg.signs = {
      text = {
        [vim.diagnostic.severity.ERROR] = "E",
        [vim.diagnostic.severity.WARN] = "W",
        [vim.diagnostic.severity.INFO] = "I",
        [vim.diagnostic.severity.HINT] = "H",
      },
    }
  end
  vim.diagnostic.config(diag_cfg)

  if not (vim.lsp and vim.lsp.config and vim.lsp.enable) then
    return
  end

  local group = vim.api.nvim_create_augroup("LiteLsp", { clear = true })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(args)
      local client = vim.lsp.get_client_by_id(args.data.client_id)
      local buf = args.buf

      if client and vim.lsp.completion and client:supports_method("textDocument/completion") then
        vim.lsp.completion.enable(true, client.id, buf, { autotrigger = true })
      end

      local map = function(lhs, rhs, desc)
        vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
      end
      map("gd", vim.lsp.buf.definition, "Goto Definition")
      map("gD", vim.lsp.buf.declaration, "Goto Declaration")
      map("gI", vim.lsp.buf.implementation, "Goto Implementation")
      map("gy", vim.lsp.buf.type_definition, "Goto Type Definition")
      map("gr", vim.lsp.buf.references, "References")
      map("K", vim.lsp.buf.hover, "Hover Docs")
      map("<leader>ca", vim.lsp.buf.code_action, "Code Action")
      map("<leader>cr", vim.lsp.buf.rename, "Rename Symbol")
      map("<leader>cf", function()
        vim.lsp.buf.format({ async = true })
      end, "Format Buffer")
    end,
  })

  local enabled = {}
  for name, cfg in pairs(servers) do
    local bin = cfg.cmd[1]
    if vim.fn.executable(bin) == 1 then
      -- Avoid attaching both basedpyright and pyright at once
      if not (name == "pyright" and vim.fn.executable("basedpyright-langserver") == 1) then
        vim.lsp.config(name, cfg)
        enabled[#enabled + 1] = name
      end
    end
  end

  if #enabled > 0 then
    vim.lsp.enable(enabled)
  end
end

return M
