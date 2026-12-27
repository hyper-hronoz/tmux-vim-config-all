-- User configuration for AstroNvim.
-- All personal settings live in this file (`lua/plugins/user.lua`),
-- the official AstroNvim user configuration location.

-- Remove stale swap files left behind by crashed Neovim processes on this
-- machine. The default SwapExists handler only auto-continues when the owner
-- process is still running; otherwise `nvim_cmd` (used by neo-tree) raises
-- E325 and aborts opening the file with a Lua stack traceback. Only swaps
-- owned by the current user/host with no live process (pid == 0) are removed;
-- live sessions and other hosts/users keep the normal swap prompt.
vim.api.nvim_create_autocmd("SwapExists", {
  group = vim.api.nvim_create_augroup("user_stale_swap_cleanup", { clear = true }),
  desc = "Delete stale swap files from crashed Neovim processes",
  callback = function()
    local info = vim.fn.swapinfo(vim.v.swapname)
    if info.error or type(info.user) ~= "string" or type(info.host) ~= "string" then return end
    local passwd = vim.uv.os_get_passwd()
    local user = passwd and passwd.username
    local host = vim.uv.os_gethostname()
    if info.user ~= user or info.host ~= host or info.pid > 0 then return end
    vim.v.swapchoice = "d"
    vim.notify(("Removed stale swap file %s (no running process)"):format(vim.v.swapname), vim.log.levels.WARN)
  end,
})

local opencode_manual_size = { width = false, height = false }

local function is_opencode_split(win)
  win = win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_config(win).relative ~= "" then return false end
  local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
  return ft == "opencode" or ft == "opencode_output"
end

-- Use the same Alt+h/j/k/l resize keys as tmux. smart-splits handles Neovim
-- splits and falls back to the tmux backend at the edge of the layout.
-- After a manual resize of an OpenCode panel, remember it so its input
-- auto-height / panel width logic does not immediately restore the old size.
local function resize_split(direction, amount)
  local opencode_panel = is_opencode_split()
  require("smart-splits")["resize_" .. direction](amount and { amount = amount } or nil)
  if opencode_panel then
    if direction == "left" or direction == "right" then
      opencode_manual_size.width = true
    else
      opencode_manual_size.height = true
    end
  end
end

local function patch_opencode_resize()
  local ok_input, input_window = pcall(require, "opencode.ui.input_window")
  local ok_output, output_window = pcall(require, "opencode.ui.output_window")
  if not (ok_input and ok_output) or input_window.__user_resize_patched then return end
  input_window.__user_resize_patched = true

  local input_setup, input_update, input_schedule =
    input_window.setup, input_window.update_dimensions, input_window.schedule_resize
  input_window.setup = function(windows)
    opencode_manual_size.height = false
    return input_setup(windows)
  end
  input_window.update_dimensions = function(windows)
    if opencode_manual_size.height then return end
    return input_update(windows)
  end
  input_window.schedule_resize = function(windows)
    if opencode_manual_size.height then return end
    return input_schedule(windows)
  end

  local output_setup, output_update = output_window.setup, output_window.update_dimensions
  output_window.setup = function(windows)
    opencode_manual_size.width = false
    return output_setup(windows)
  end
  output_window.update_dimensions = function(windows)
    if opencode_manual_size.width then return end
    return output_update(windows)
  end
end

-- opencode.nvim pins its split windows with winfixwidth/winfixheight, which
-- blocks :resize, :vertical resize and smart-splits. Clear those flags on its
-- input/output windows (including after OpenCode re-applies them on focus).
local opencode_resize_group = vim.api.nvim_create_augroup("user_opencode_resizable", { clear = true })
local function allow_opencode_resize()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == "" then
      local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
      if ft == "opencode" or ft == "opencode_output" then
        if vim.wo[win].winfixwidth then vim.wo[win].winfixwidth = false end
        if vim.wo[win].winfixheight then vim.wo[win].winfixheight = false end
      end
    end
  end
end
vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter", "WinEnter" }, {
  group = opencode_resize_group,
  desc = "Allow resizing OpenCode panel windows",
  callback = function()
    allow_opencode_resize()
    vim.schedule(allow_opencode_resize)
  end,
})
vim.api.nvim_create_autocmd("OptionSet", {
  group = opencode_resize_group,
  pattern = { "winfixwidth", "winfixheight" },
  desc = "Keep OpenCode panel windows resizable",
  callback = allow_opencode_resize,
})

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
          -- Free the <Leader>o prefix for opencode.nvim (<leader>oi, <leader>og,
          -- <leader>od, <leader>os, ...). AstroNvim maps <Leader>o to Neo-tree focus;
          -- file tree is still available via <Leader>e and :Neotree.
          ["<Leader>o"] = false,
          -- Same Alt+h/j/k/l resize keys as tmux; smart-splits handles Neovim
          -- windows and delegates to tmux at the edge.
          ["<M-h>"] = { function() resize_split("left") end, desc = "Resize split left" },
          ["<M-j>"] = { function() resize_split("down") end, desc = "Resize split down" },
          ["<M-k>"] = { function() resize_split("up") end, desc = "Resize split up" },
          ["<M-l>"] = { function() resize_split("right") end, desc = "Resize split right" },
          -- Accelerated resize (same big steps as the tmux M-H/J/K/L binds).
          ["<M-H>"] = { function() resize_split("left", 35) end, desc = "Resize split left (large)" },
          ["<M-J>"] = { function() resize_split("down", 10) end, desc = "Resize split down (large)" },
          ["<M-K>"] = { function() resize_split("up", 10) end, desc = "Resize split up (large)" },
          ["<M-L>"] = { function() resize_split("right", 35) end, desc = "Resize split right (large)" },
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

  -- Autocomplete: AstroNvim v7 already ships blink.cmp, so override its
  -- defaults instead of installing nvim-cmp. Restore the old cmdline behavior:
  -- `/` and `?` complete from the buffer, `:` completes paths and Ex commands.
  {
    "saghen/blink.cmp",
    opts = {
      cmdline = {
        enabled = true,
        sources = function()
          local cmdtype = vim.fn.getcmdtype()
          if cmdtype == "/" or cmdtype == "?" then return { "buffer" } end
          return { "path", "cmdline" }
        end,
        -- Preselect the first match and let <CR> run the highlighted command
        -- (e.g. :Lsp -> pick LspInfo/LspInstall/... instead of E464).
        -- <Up>/<Down> move the selection while the menu is open and fall back
        -- to command history when it is closed.
        keymap = {
          ["<CR>"] = { "select_accept_and_enter", "fallback" },
          ["<Up>"] = { "select_prev", "fallback" },
          ["<Down>"] = { "select_next", "fallback" },
        },
        completion = {
          menu = { auto_show = true },
          ghost_text = { enabled = false },
          list = {
            selection = { preselect = true, auto_insert = true },
          },
        },
      },
    },
  },

  -- Tight OpenCode integration: chat panel inside Neovim, current file/selection/
  -- diagnostics as context, session diff review. Uses the snacks picker and
  -- blink.cmp already provided by AstroNvim, plus render-markdown for output.
  -- Default mappings: <leader>oi (input), <leader>og (toggle), <leader>ot (focus),
  -- <leader>od (diff), <leader>os (sessions), <leader>oy (visual selection).
  {
    "sudo-tee/opencode.nvim",
    dependencies = {
      {
        "MeanderingProgrammer/render-markdown.nvim",
        opts = {
          anti_conceal = { enabled = false },
          file_types = { "markdown", "opencode_output" },
        },
        ft = { "markdown", "opencode_output" },
      },
    },
    opts = {
      preferred_picker = "snacks",
    },
    config = function(_, opts)
      require("opencode").setup(opts)
      patch_opencode_resize()
    end,
  },
}
