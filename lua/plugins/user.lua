-- User configuration for AstroNvim.
-- All personal settings live in this file (`lua/plugins/user.lua`),
-- the official AstroNvim user configuration location.

---@type LazySpec
return {
  {
    "AstroNvim/astrocore",
    ---@type AstroCoreOpts
    opts = {
      options = {
        opt = {
          clipboard = "", -- do not connect to the system clipboard
        },
      },
      mappings = {
        n = {
          -- navigate buffer tabs
          ["<S-l>"] = { function() require("astrocore.buffer").nav(vim.v.count1) end, desc = "Next buffer" },
          ["<S-h>"] = { function() require("astrocore.buffer").nav(-vim.v.count1) end, desc = "Previous buffer" },
        },
      },
    },
  },

  -- Since smart-splits.nvim v3, terminal multiplexer support lives in separate
  -- backend plugins. Without the tmux backend Neovim cannot move to tmux panes.
  {
    "smart-splits-nvim/smart-splits.nvim",
    lazy = false, -- tmux must receive the @pane-is-vim marker as soon as Neovim starts
    dependencies = {
      { "smart-splits-nvim/backend-tmux", lazy = true, opts = {} },
    },
    opts = {
      mux = {
        backend = "smart-splits-backend-tmux",
        warn_if_unusable = false, -- do not warn when Neovim runs outside tmux
      },
    },
  },
}
