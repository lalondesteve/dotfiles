return {
  {
    "nvim-mini/mini.nvim",
    version = "*",
    {
      "nvim-mini/mini.snippets",
      version = false,
      opts = function(_, opts)
        local gen_loader = require("mini.snippets").gen_loader
        local go_loader = gen_loader.from_file(vim.fn.stdpath("config") .. "/lua/snippets/go.json")
        opts.snippets = opts.snippets or {}
        table.insert(opts.snippets, function(context)
          if context.lang == "go" then
            return go_loader(context)
          end
        end)
      end,
    },
    {

      "nvim-mini/mini.files",
      lazy = false,
      opts = {
        windows = {
          width_preview = 60,
          width_focus = 60,
        },

        options = {
          use_as_default_explorer = true,
        },
        mappings = {
          go_in_plus = "<cr>",
        },
      },
      keys = {
        {
          "<leader>e",
          function()
            require("mini.files").open(vim.uv.cwd(), true)
          end,
          desc = "Explorer (mini.files)",
        },
        { "<leader>fm", false },
        { "<leader>fM", false },
      },
    },
  },
}
