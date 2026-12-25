return {
  "folke/tokyonight.nvim",
  priority = 1000,
  lazy = false,
  opts = {
    style = "night",
    on_colors = function(colors)
      colors.bg = "#1e1c2b"
      colors.bg_dark1 = "#1b1e2d"
      colors.bg_highlight = "#292e42"
      colors.bg_visual = "#343a55"
      colors.border_highlight = "#0080ff"
      colors.green = "#40d69b"
      colors.green1 = "#40d69b"
      colors.yellow = "#efef7f"
      colors.warning = "#efef7f"
      colors.orange = "#ffb723"
      colors.magenta = "#eb75ce"
      colors.cyan = "#00afff"
      colors.blue = "#0080ff"
      colors.todo = "#0080ff"
      colors.rainbow = { "#0080ff", "#efef7f", "#40d69b", "#00afff", "#eb75ce", "#9d7cd8", "#ffb723", "#db4b4b" }
      colors.terminal = {
        black = "#16161e",
        black_bright = "#464966",
        red = "#db4b4b",
        red_bright = "#db4b4b",
        green = "#40d69b",
        green_bright = "#40d69b",
        yellow = "#efef7f",
        yellow_bright = "#ffb723",
        blue = "#0080ff",
        blue_bright = "#7aa2f7",
        magenta = "#eb75ce",
        magenta_bright = "#cb62db",
        cyan = "#00afff",
        cyan_bright = "#00afff",
        white = "#a9b1d6",
        white_bright = "#c0caf5",
      }
    end,
  },
  init = function()
    vim.cmd.colorscheme("tokyonight")
  end,
}
